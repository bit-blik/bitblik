import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:bitblik_core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ndk_core/shared/logger/logger.dart';
import 'package:ndk_flutter/ndk_flutter.dart' show QrCodeView;
import 'package:url_launcher/url_launcher.dart';

import '../../../i18n/gen/strings.g.dart';
import '../../providers/providers.dart';
import '../../services/api_service_nostr.dart';
import '../../services/funding_payment.dart';
import '../../services/nostr_service.dart';
import '../../services/taker_bond.dart';
import '../../utils/bitcoin_display.dart';
import '../taker_bond_settings_screen.dart';
import '../maker_flow/webln_stub.dart'
    if (dart.library.js) '../maker_flow/webln_web.dart';

/// Reserves [offer], first locking a deposit when the coordinator asks this
/// taker for one. Null when the taker leaves without a reservation.
Future<ReserveOfferResult?> reserveOfferWithBond(
  BuildContext context,
  WidgetRef ref,
  Offer offer,
  String takerId, {
  ReceivingPayment? payout,
  String? bank,
}) async {
  // The offer's row may leave the screen during the request; the router and
  // container stay.
  final router = GoRouter.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  final api = ref.read(apiServiceProvider);
  final result = await api.reserveOffer(
    offer.id,
    takerId,
    offer.coordinatorPubkey,
    takerInvoice: payout?.bolt11,
    takerOffer: payout?.bolt12,
    bank: bank,
  );
  final bond = result.bond;
  if (bond == null) return result;

  double advertised() =>
      api
          .getCoordinatorInfoByPubkey(offer.coordinatorPubkey)
          ?.takerBondPercent ??
      0;
  if (bond.amountSats > maxTakerBondSats(offer, advertised())) {
    // The operator may have raised it since this app last heard.
    await api.checkCoordinatorHealth(offer.coordinatorPubkey);
  }
  final percent = advertised();
  final invoice = validateTakerBond(
    offer: offer,
    bond: bond,
    advertisedPercent: percent,
    network: container.read(fundingNetworkProvider),
  );
  await container
      .read(takerBondsProvider.notifier)
      .remember(offer, takerId, bond);
  await container.read(takerBondPreferencesProvider.notifier).loaded;
  final request = TakerBondRequest(
    api: api,
    offer: offer,
    takerPubkey: takerId,
    bank: bank,
    bond: bond,
    invoice: invoice,
    allowAutoPay: percent <= kMaxAutomaticBondPercent,
  );
  unawaited(router.push(TakerBondScreen.routeName, extra: request));
  return request.result;
}

/// What [TakerBondScreen] needs, and where it leaves its result. Not the result
/// of the route: that never comes when the whole page stack is replaced.
class TakerBondRequest {
  TakerBondRequest({
    required this.api,
    required this.offer,
    required this.takerPubkey,
    this.bank,
    required this.bond,
    required this.invoice,
    required this.allowAutoPay,
  });

  final ApiServiceNostr api;
  final Offer offer;
  final String takerPubkey;
  final String? bank;
  final TakerBondInfo bond;
  final FundingInvoice invoice;
  final bool allowAutoPay;

  final _result = Completer<ReserveOfferResult?>();

  /// The reservation; null when the taker left without one.
  Future<ReserveOfferResult?> get result => _result.future;
}

/// Shows a deposit invoice until it is paid, expires or is given up.
class TakerBondScreen extends ConsumerStatefulWidget {
  const TakerBondScreen(this.request, {super.key});

  static const routeName = '/taker-bond';

  final TakerBondRequest request;

  ApiServiceNostr get api => request.api;
  Offer get offer => request.offer;
  TakerBondInfo get bond => request.bond;
  FundingInvoice get invoice => request.invoice;
  bool get allowAutoPay => request.allowAutoPay;

  @override
  ConsumerState<TakerBondScreen> createState() => _TakerBondScreenState();
}

class _TakerBondScreenState extends ConsumerState<TakerBondScreen> {
  static const _pollInterval = Duration(seconds: 2);

  late final ProviderContainer _container;
  late final GoRouter _router;
  late final Timer _clock;
  Timer? _poll;
  bool _paying = false;
  bool _closing = false;
  bool _done = false;
  bool _reserved = false;
  bool _ended = false;

  /// Why it ended, if the coordinator says so.
  String? _reason;
  String? _error;

  DateTime get _expiresAt => widget.bond.expiresAt ?? widget.invoice.expiresAt;
  Duration get _timeLeft {
    final left = _expiresAt.difference(DateTime.now().toUtc());
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void initState() {
    super.initState();
    _container = ProviderScope.containerOf(context, listen: false);
    _router = GoRouter.of(context);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _schedulePoll();
    if (widget.allowAutoPay && ref.read(takerBondPreferencesProvider).autoPay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_payFromWallet());
      });
    }
  }

  @override
  void dispose() {
    _clock.cancel();
    _poll?.cancel();
    if (!_done) {
      // Left by the app's own navigation, e.g. its logo or menu.
      widget.request._result.complete(null);
      if (!_ended) unawaited(_abandon(widget.request, _container, _router));
    }
    super.dispose();
  }

  /// Like [_close], without a screen: no payment may reserve the offer later.
  /// If it did already, the clock is running, so open the trade.
  static Future<void> _abandon(
    TakerBondRequest request,
    ProviderContainer container,
    GoRouter router,
  ) async {
    try {
      final status = await request.api.cancelTakerBond(
        request.offer.id,
        request.offer.coordinatorPubkey,
        paymentHash: request.bond.paymentHash,
      );
      final reserved = status.offer;
      if (reserved == null) return;
      await container
          .read(activeOfferProvider.notifier)
          .setActiveOffer(
            reservedOfferFromResult(request.offer, request.takerPubkey, (
              reservedAt: reserved.reservedAt,
              offer: reserved,
              bond: null,
            ), bank: request.bank),
          );
      router.go('/flow');
    } catch (e) {
      Logger.log.w(() => '[TakerBond] cancel after leaving failed: $e');
    }
  }

  void _schedulePoll() {
    _poll = Timer(_pollInterval, () async {
      try {
        _apply(
          await widget.api.getTakerBond(
            widget.offer.id,
            widget.offer.coordinatorPubkey,
            paymentHash: widget.bond.paymentHash,
          ),
        );
      } catch (e) {
        Logger.log.w(() => '[TakerBond] status request failed: $e');
      }
      if (mounted && !_done && !_ended) _schedulePoll();
    });
  }

  void _apply(TakerBondStatus status) {
    if (!mounted || _done) return;
    if (status.offer != null) {
      _leave((
        reservedAt: status.offer!.reservedAt,
        offer: status.offer,
        bond: null,
      ));
    } else if (status.bond != null &&
        !status.bond!.isPending &&
        status.bond!.state != 'held') {
      setState(() {
        _ended = true;
        _reason = status.bond!.reason;
      });
    }
  }

  void _leave(ReserveOfferResult? result) {
    if (!mounted || _done) return;
    _done = true;
    _reserved = result != null;
    // With another page on top, whoever asked replaces them all with the trade.
    if (ModalRoute.of(context)?.isCurrent ?? true) Navigator.of(context).pop();
    widget.request._result.complete(result);
  }

  /// Makes the invoice unpayable before leaving, so that a late payment cannot
  /// reserve an offer the taker walked away from.
  Future<void> _close() async {
    if (_closing || _done) return;
    if (_ended) return _leave(null);
    setState(() => _closing = true);
    try {
      _apply(
        await widget.api.cancelTakerBond(
          widget.offer.id,
          widget.offer.coordinatorPubkey,
          paymentHash: widget.bond.paymentHash,
        ),
      );
    } catch (e) {
      Logger.log.w(() => '[TakerBond] cancel failed: $e');
    }
    _leave(null);
  }

  /// Gives up this deposit first: there is not enough time to connect a wallet
  /// while its invoice runs, and settings open below this screen.
  Future<void> _setUpAutoPay() async {
    final router = GoRouter.of(context);
    await _close();
    if (!_reserved) unawaited(router.push(TakerBondSettingsScreen.routeName));
  }

  Future<void> _payFromWallet() async {
    if (_paying || _done || _ended || _timeLeft == Duration.zero) return;
    final t = Translations.of(context);
    final ndk = ref.read(ndkProvider);
    final wallet = bondWallet(ndk, ref.read(takerBondPreferencesProvider));
    if (ndk == null || wallet == null) {
      setState(() => _error = t.takerBond.noWallet);
      return;
    }
    setState(() {
      _paying = true;
      _error = null;
    });
    try {
      await ndk.wallets.send(
        walletId: wallet.id,
        invoice: widget.invoice.invoice,
        timeout: const Duration(seconds: 30),
      );
    } on TimeoutException {
      // Expected: the wallet waits while the coordinator holds the payment.
    } catch (e) {
      // Some wallets report a held payment as failed. Only the coordinator
      // knows, so ask before showing an error.
      try {
        _apply(
          await widget.api.getTakerBond(
            widget.offer.id,
            widget.offer.coordinatorPubkey,
            paymentHash: widget.bond.paymentHash,
          ),
        );
      } catch (_) {}
      if (mounted && !_done) {
        setState(
          () => _error = t.takerBond.paymentFailed(details: e.toString()),
        );
      }
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _openWallet() async {
    final invoice = widget.invoice.invoice;
    try {
      if (kIsWeb) {
        try {
          await sendWeblnPayment(invoice);
          return;
        } catch (_) {
          // No browser wallet: fall back to the lightning link.
        }
      }
      final link = 'lightning:$invoice';
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await AndroidIntent(
          action: 'action_view',
          data: link,
          flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
        ).launch();
      } else {
        await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = Translations.of(
          context,
        ).maker.payInvoice.errors.openingApp(details: e.toString()),
      );
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.invoice.invoice));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          Translations.of(context).maker.payInvoice.feedback.copied,
        ),
      ),
    );
  }

  List<Widget> _endedView(
    Translations t,
    ThemeData theme, {
    required bool offerSetUp,
  }) {
    // The clock can run out here before the coordinator says anything.
    final reason = _ended ? _reason : kBondNotPaidInTime;
    final (icon, title, body) = switch (reason) {
      kOfferTaken => (
        Icons.directions_run,
        t.takerBond.takenTitle,
        t.takerBond.takenBody,
      ),
      kBondNotPaidInTime => (
        Icons.timer_off_outlined,
        t.takerBond.timeUpTitle,
        t.takerBond.timeUpBody,
      ),
      kOfferClosed => (
        Icons.block,
        t.takerBond.closedTitle,
        t.takerBond.closedBody,
      ),
      // Older coordinators do not tell these apart.
      _ => (Icons.info_outline, null, t.takerBond.ended),
    };
    return [
      Icon(icon, size: 48, color: theme.colorScheme.primary),
      const SizedBox(height: 16),
      if (title != null) ...[
        Text(
          title,
          key: const Key('taker_bond_ended_title'),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
      ],
      Text(
        body,
        key: const Key('taker_bond_ended'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge,
      ),
      if (title != null) ...[
        const SizedBox(height: 16),
        _Rule(Icons.undo, t.takerBond.ifPaid),
      ],
      const SizedBox(height: 24),
      FilledButton(
        key: const Key('taker_bond_back'),
        onPressed: _closing ? null : () => unawaited(_close()),
        child: Text(t.takerBond.back),
      ),
      if (offerSetUp && reason == kOfferTaken) ...[
        const SizedBox(height: 16),
        Text(t.takerBond.fasterHint, textAlign: TextAlign.center),
        TextButton(
          key: const Key('taker_bond_faster'),
          onPressed: _closing ? null : () => unawaited(_setUpAutoPay()),
          child: Text(t.takerBond.fasterSetUp),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final theme = Theme.of(context);
    final preferences = ref.watch(takerBondPreferencesProvider);
    final wallet = bondWallet(ref.watch(ndkProvider), preferences);
    final amount = formatBitcoinAmount(
      context,
      ref.watch(bitcoinDisplayUnitProvider),
      widget.bond.amountSats,
    );
    final left = _timeLeft;
    final expired = _ended || left == Duration.zero;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: _closing ? null : () => unawaited(_close()),
          ),
          title: Text(t.takerBond.title),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ListView(
                padding: const EdgeInsets.all(16),
                shrinkWrap: true,
                children: expired
                    ? _endedView(
                        t,
                        theme,
                        offerSetUp:
                            widget.allowAutoPay &&
                            !(preferences.autoPay && wallet != null),
                      )
                    : [
                        Text(
                          amount,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 12),
                        Text(t.takerBond.why, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        _Rule(Icons.check_circle_outline, t.takerBond.returned),
                        _Rule(
                          Icons.warning_amber_rounded,
                          t.takerBond.lost,
                          color: theme.colorScheme.error,
                        ),
                        _Rule(Icons.timer_outlined, t.takerBond.ready),
                        const SizedBox(height: 16),
                        if (_error != null) ...[
                          Text(
                            _error!,
                            key: const Key('taker_bond_error'),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: theme.colorScheme.error),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (wallet != null) ...[
                          FilledButton.icon(
                            key: const Key('taker_bond_pay'),
                            onPressed: _paying || _closing
                                ? null
                                : () => unawaited(_payFromWallet()),
                            icon: _paying
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.bolt),
                            label: Text(
                              _paying
                                  ? t.takerBond.paying
                                  : t.takerBond.payWith(wallet: wallet.name),
                            ),
                          ),
                          if (widget.allowAutoPay)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(t.takerBond.autoPay),
                              subtitle: Text(t.takerBond.autoPayHint),
                              value: preferences.autoPay,
                              onChanged: (value) => ref
                                  .read(takerBondPreferencesProvider.notifier)
                                  .setAutoPay(value),
                            ),
                          const SizedBox(height: 8),
                        ],
                        Center(
                          child: SizedBox.square(
                            dimension: 260,
                            child: QrCodeView(
                              data: widget.invoice.invoice.toUpperCase(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => unawaited(_copy()),
                              icon: const Icon(Icons.copy),
                              label: Text(t.maker.payInvoice.actions.copy),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => unawaited(_openWallet()),
                              icon: const Icon(Icons.open_in_new),
                              label: Text(
                                t.maker.payInvoice.actions.payInWallet,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          t.takerBond.waiting(
                            time:
                                '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (wallet == null && widget.allowAutoPay) ...[
                          const SizedBox(height: 16),
                          Card(
                            key: const Key('taker_bond_tip'),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.bolt, size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          t.takerBond.tipTitle,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(t.takerBond.tipConnect),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    key: const Key('taker_bond_set_up'),
                                    onPressed: _closing
                                        ? null
                                        : () => unawaited(_setUpAutoPay()),
                                    child: Text(
                                      t.takerBond.tipSetUp,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What to tell somebody whose reservation was refused.
String reservationErrorText(Translations t, Object error) => switch (error) {
  CannotTakeOwnOfferException() => t.offers.errors.cannotTakeOwnOffer,
  NostrException(code: kOfferTaken) =>
    '${t.takerBond.takenTitle}. ${t.takerBond.takenBody}',
  NostrException(code: kOfferClosed) => t.takerBond.closedBody,
  _ => t.reservations.errors.failedToReserve(details: error.toString()),
};

class _Rule extends StatelessWidget {
  const _Rule(this.icon, this.text, {this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
