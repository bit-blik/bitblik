import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:bitblik_core/core.dart';
import 'package:ndk/entities.dart' show NwcWallet, Wallet;
import 'package:ndk_core/shared/logger/logger.dart';

import '../providers/providers.dart';
import '../utils/bitcoin_display.dart';

/// Copy used by [ReceivingInvoiceForm].
///
/// Keeping this separate from the widget lets payout flows reuse the wallet
/// and invoice behavior without inheriting taker-payment-failure wording.
class ReceivingInvoiceFormLabels {
  final String walletSectionTitle;
  final String defaultWalletLabel;
  final String Function(String amount) tapToGenerate;
  final String invoiceLabel;
  final String invoiceHint;
  final String submitLabel;
  final String emptyInvoiceError;
  final String Function(Object error) generationError;
  final String addWalletLabel;
  final String noReceivingWalletMessage;
  final String walletUnavailableError;
  final String missingBolt11Error;

  const ReceivingInvoiceFormLabels({
    required this.walletSectionTitle,
    required this.defaultWalletLabel,
    required this.tapToGenerate,
    required this.invoiceLabel,
    required this.invoiceHint,
    required this.submitLabel,
    required this.emptyInvoiceError,
    required this.generationError,
    required this.addWalletLabel,
    required this.noReceivingWalletMessage,
    required this.walletUnavailableError,
    required this.missingBolt11Error,
  });
}

/// Selects a compatible receiving wallet or accepts a pasted payout instruction.
///
/// The caller owns the payout-specific action. This widget creates a compatible
/// instruction for the requested amount; reusable offers are paid by the caller.
class ReceivingInvoiceForm extends ConsumerStatefulWidget {
  final int amountSats;
  final ReceivingInvoiceFormLabels labels;
  final Future<void> Function(String instruction) onSubmit;
  final bool coordinatorSupportsBolt12;
  final String? invoiceDescription;
  final bool enabled;

  const ReceivingInvoiceForm({
    super.key,
    required this.amountSats,
    required this.labels,
    required this.onSubmit,
    this.invoiceDescription,
    this.coordinatorSupportsBolt12 = false,
    this.enabled = true,
  });

  @override
  ConsumerState<ReceivingInvoiceForm> createState() =>
      _ReceivingInvoiceFormState();
}

class _ReceivingInvoiceFormState extends ConsumerState<ReceivingInvoiceForm> {
  final _invoiceController = TextEditingController();
  Wallet? _defaultReceivingWallet;
  List<Wallet> _otherReceivingWallets = const [];
  String? _selectedWalletId;
  String? _generatingWalletId;
  bool _submitting = false;

  bool get _busy => _generatingWalletId != null || _submitting;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  @override
  void didUpdateWidget(covariant ReceivingInvoiceForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinatorSupportsBolt12 !=
        widget.coordinatorSupportsBolt12) {
      _loadWallets();
    }
  }

  @override
  void dispose() {
    _invoiceController.dispose();
    super.dispose();
  }

  void _loadWallets() {
    final ndk = ref.read(ndkProvider);
    if (ndk == null) {
      if (mounted) {
        setState(() {
          _defaultReceivingWallet = null;
          _otherReceivingWallets = const [];
        });
      }
      return;
    }

    // ignore: experimental_member_use
    final all = ndk.wallets.getWalletsForUnit('sat');
    // ignore: experimental_member_use
    final defaultWallet = ndk.wallets.defaultWalletForReceiving;
    final compatible = all.where(
      (wallet) => walletCanReceiveForCoordinator(
        wallet,
        coordinatorSupportsBolt12: widget.coordinatorSupportsBolt12,
      ),
    );
    final usableDefault =
        defaultWallet != null &&
            compatible.any((wallet) => wallet.id == defaultWallet.id)
        ? defaultWallet
        : null;
    final others = compatible
        .where((wallet) => wallet.id != usableDefault?.id)
        .toList(growable: false);

    if (!mounted) return;
    setState(() {
      _defaultReceivingWallet = usableDefault;
      _otherReceivingWallets = others;
    });
  }

  Future<void> _openWalletSettings() async {
    await context.push('/wallet');
    if (mounted) _loadWallets();
  }

  Future<void> _generateInvoice(Wallet wallet) async {
    if (_busy || !widget.enabled) return;
    setState(() {
      _selectedWalletId = wallet.id;
      _generatingWalletId = wallet.id;
    });
    try {
      final ndk = ref.read(ndkProvider);
      if (ndk == null) throw StateError(widget.labels.walletUnavailableError);
      final description = widget.invoiceDescription?.trim();
      late final String result;
      if (widget.coordinatorSupportsBolt12) {
        final payment = await createReceivingPayment(
          ndk,
          widget.amountSats,
          coordinatorSupportsBolt12: true,
          walletId: wallet.id,
          description: description,
        );
        result = payment.encoded;
      } else if (wallet is NwcWallet &&
          description != null &&
          description.isNotEmpty) {
        var connection = wallet.connection;
        if (connection == null) {
          // ignore: experimental_member_use
          connection = await ndk.nwc.connect(wallet.nwcUrl);
          wallet.connection = connection;
        }
        // ignore: experimental_member_use
        final response = await ndk.nwc.makeInvoice(
          connection,
          amountSats: widget.amountSats,
          description: description,
        );
        result = response.invoice;
      } else {
        // Cashu and LNURL providers control the description of the invoice
        // they return. The combined wallet API currently exposes no custom
        // description for those providers.
        // ignore: experimental_member_use
        result = await ndk.wallets.receive(
          walletId: wallet.id,
          amountSats: widget.amountSats,
        );
      }
      final invoice =
          extractBolt11Invoice(result) ??
          (widget.coordinatorSupportsBolt12
              ? extractBolt12Offer(result)
              : null);
      if (invoice == null) {
        throw FormatException(widget.labels.missingBolt11Error);
      }
      if (mounted) _invoiceController.text = invoice;
    } catch (error) {
      Logger.log.e(
        () => '[ReceivingInvoiceForm] Invoice generation failed: $error',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.labels.generationError(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _generatingWalletId = null);
    }
  }

  Future<void> _submit() async {
    if (_busy || !widget.enabled) return;
    final invoice = _invoiceController.text.trim();
    if (invoice.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(widget.labels.emptyInvoiceError)));
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.onSubmit(invoice);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallets = <({Wallet wallet, bool isDefault})>[
      if (_defaultReceivingWallet != null)
        (wallet: _defaultReceivingWallet!, isDefault: true),
      for (final wallet in _otherReceivingWallets)
        (wallet: wallet, isDefault: false),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wallets.isNotEmpty) ...[
          const Divider(height: 1),
          const SizedBox(height: 12),
          Text(
            widget.labels.walletSectionTitle,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          RadioGroup<String>(
            groupValue: _selectedWalletId,
            onChanged: (walletId) {
              if (walletId == null) return;
              final wallet = wallets
                  .where((entry) => entry.wallet.id == walletId)
                  .firstOrNull
                  ?.wallet;
              if (wallet != null) _generateInvoice(wallet);
            },
            child: Column(
              children: [
                for (final entry in wallets)
                  _walletTile(entry.wallet, isDefault: entry.isDefault),
              ],
            ),
          ),
        ] else ...[
          Text(
            widget.labels.noReceivingWalletMessage,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _busy || !widget.enabled ? null : _openWalletSettings,
            icon: const Icon(Icons.add),
            label: Text(widget.labels.addWalletLabel),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _invoiceController,
          enabled: widget.enabled && !_submitting,
          decoration: InputDecoration(
            labelText: widget.labels.invoiceLabel,
            hintText: widget.labels.invoiceHint,
            border: const OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _busy || !widget.enabled ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.labels.submitLabel),
        ),
      ],
    );
  }

  Widget _walletTile(Wallet wallet, {required bool isDefault}) {
    final isGenerating = _generatingWalletId == wallet.id;
    final isSelected = _selectedWalletId == wallet.id;
    final enabled = !_busy && widget.enabled;
    final amount = formatBitcoinAmount(
      context,
      ref.watch(bitcoinDisplayUnitProvider),
      widget.amountSats,
    );
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      elevation: 0,
      color: isSelected
          ? colorScheme.primaryContainer.withValues(alpha: 0.5)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected ? colorScheme.primary : colorScheme.outlineVariant,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? () => _generateInvoice(wallet) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              Radio<String>(
                value: wallet.id,
                enabled: enabled,
                visualDensity: VisualDensity.compact,
              ),
              Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: Colors.grey[600],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            wallet.name,
                            style: const TextStyle(fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isDefault) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              widget.labels.defaultWalletLabel,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey[600],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      widget.labels.tapToGenerate(amount),
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
              if (isGenerating)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.bolt, size: 16, color: Colors.orange[600]),
            ],
          ),
        ),
      ),
    );
  }
}
