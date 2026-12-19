import 'dart:async'; // Import async for Timer

import 'package:bitblik_core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ndk_core/shared/logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/gen/strings.g.dart'; // Import Slang
import '../providers/providers.dart';
import '../services/nostr_service.dart' show reservedOfferFromResult;
import '../flow/flow_provider.dart';
import '../utils/bitcoin_display.dart';
import '../utils/category_icons.dart';
import '../widgets/lightning_address_widget.dart';
import '../widgets/offer_bank_badge.dart';
import '../widgets/taker_bank_picker.dart';
import '../widgets/premium_info.dart';
import '../widgets/progress_indicators.dart'; // Import the progress indicators
import 'taker_flow/taker_submit_blik_screen.dart'; // Import new screen
import 'taker_flow/taker_wait_confirmation_screen.dart'; // Import new screen

// --- OfferListScreen ---

class OfferListScreen extends ConsumerStatefulWidget {
  const OfferListScreen({super.key});

  @override
  ConsumerState<OfferListScreen> createState() => _OfferListScreenState();
}

class _OfferListScreenState extends ConsumerState<OfferListScreen> {
  CoordinatorInfo? _coordinatorInfo;
  Duration? _reservationDuration;
  bool _isLoadingCoordinatorConfig = true;
  String? _coordinatorConfigError;
  String? _selectedFinishedCoordinatorPubkey;
  String? _selectedStatsCoordinatorPubkey;

  @override
  void initState() {
    super.initState();
    // _loadCoordinatorConfig();
  }

  Future<bool> _checkTermsAcceptance(
    String coordinatorPubkey,
    String? termsOfUsageNaddr,
  ) async {
    if (termsOfUsageNaddr == null) {
      return true; // No terms, so accepted by default
    }

    final prefs = await SharedPreferences.getInstance();
    final key = 'terms_accepted_$coordinatorPubkey';
    return prefs.getBool(key) ?? false;
  }

  Future<void> _openTermsOfUsage(String naddr) async {
    final url = 'https://njump.to/$naddr';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _openNostrProfile(String npub) async {
    final url = 'https://njump.to/$npub';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _showTermsAcceptanceDialog(
    BuildContext context,
    Offer offer,
    CoordinatorInfo? coordInfo,
    String publicKey,
    WidgetRef ref,
  ) async {
    final t = Translations.of(context);
    final router = GoRouter.of(context);
    // Prefer the kind-0 profile picture over the kind-15125 info icon.
    final coordIcon =
        ref
            .read(coordinatorRecordByPubkeyProvider(offer.coordinatorPubkey))
            ?.icon;
    bool termsAccepted = false;
    bool isLoadingTerms = true;

    // Load current acceptance state
    if (coordInfo?.termsOfUsageNaddr != null) {
      final accepted = await _checkTermsAcceptance(
        offer.coordinatorPubkey,
        coordInfo!.termsOfUsageNaddr,
      );
      termsAccepted = accepted;
      isLoadingTerms = false;
    } else {
      termsAccepted = true; // No terms, so accepted by default
      isLoadingTerms = false;
    }

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            Future<void> saveTermsAcceptance(bool accepted) async {
              if (coordInfo?.termsOfUsageNaddr == null) return;

              final prefs = await SharedPreferences.getInstance();
              final key = 'terms_accepted_${offer.coordinatorPubkey}';
              await prefs.setBool(key, accepted);

              setState(() {
                termsAccepted = accepted;
              });
            }

            return AlertDialog(
              title: Text(t.coordinator.selector.termsOfUsage),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (coordInfo != null && coordInfo.name.isNotEmpty) ...[
                    Row(
                      children: [
                        if (coordIcon != null && coordIcon.isNotEmpty)
                          (coordIcon.startsWith('http')
                              ? Image.network(
                                coordIcon,
                                width: 32,
                                height: 32,
                                errorBuilder:
                                    (context, error, stackTrace) => const Icon(
                                      Icons.account_circle,
                                      size: 32,
                                    ),
                              )
                              : Image.asset(
                                coordIcon,
                                width: 32,
                                height: 32,
                                errorBuilder:
                                    (context, error, stackTrace) => const Icon(
                                      Icons.account_circle,
                                      size: 32,
                                    ),
                              ))
                        else
                          const Icon(Icons.account_circle, size: 32),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            coordInfo.name,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[700],
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (coordInfo.nostrNpub != null) ...[
                          const SizedBox(width: 16),
                          IconButton(
                            icon: Image.asset(
                              'assets/nostr.png',
                              width: 32,
                              height: 32,
                            ),
                            tooltip: t.coordinator.selector.viewNostrProfile,
                            onPressed:
                                () => _openNostrProfile(coordInfo.nostrNpub!),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (isLoadingTerms)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Checkbox(
                          value: termsAccepted,
                          onChanged: (bool? value) {
                            saveTermsAcceptance(value ?? false);
                          },
                        ),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: GestureDetector(
                                  onTap: () {
                                    saveTermsAcceptance(!termsAccepted);
                                  },
                                  child: Text(
                                    t.coordinator.selector.termsAccept,
                                    style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.onSurface,
                                      fontSize: 14,
                                    ),
                                    softWrap: true,
                                  ),
                                ),
                              ),
                              Flexible(
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap:
                                        () => _openTermsOfUsage(
                                          coordInfo!.termsOfUsageNaddr!,
                                        ),
                                    child: Text(
                                      t.coordinator.selector.termsOfUsage,
                                      style: const TextStyle(
                                        color: Colors.blue,
                                        fontSize: 14,
                                        decoration: TextDecoration.underline,
                                      ),
                                      softWrap: true,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  child: Text(t.common.buttons.cancel),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                ),
                ElevatedButton(
                  child: Text(t.offers.actions.takeOffer),
                  onPressed:
                      termsAccepted
                          ? () async {
                            // Pop the terms dialog first
                            Navigator.of(dialogContext).pop();

                            // Terms are already saved via checkbox, proceed with taking offer

                            // Proceed with taking the offer
                            final takerId = publicKey;
                            final apiService = ref.read(apiServiceProvider);
                            final scaffoldMessenger = ScaffoldMessenger.of(
                              context,
                            );

                            try {
                              // Multi-bank offer: which bank's app the
                              // code comes from (the maker's ATM).
                              final bankChoice = await chooseTakerBank(
                                context,
                                offer,
                              );
                              if (!bankChoice.proceed) return;
                              final takerPayment =
                                  await reserveTakerInvoiceIfNeeded(ref, offer);
                              final reservation = await apiService.reserveOffer(
                                offer.id,
                                takerId,
                                offer.coordinatorPubkey,
                                takerInvoice: takerPayment?.bolt11,
                                takerOffer: takerPayment?.bolt12,
                                bank: bankChoice.bank,
                              );

                              if (reservation.reservedAt != null ||
                                  reservation.offer != null) {
                                final Offer updatedOffer =
                                    reservedOfferFromResult(
                                      offer,
                                      takerId,
                                      reservation,
                                      bank: bankChoice.bank,
                                    );

                                await ref
                                    .read(activeOfferProvider.notifier)
                                    .setActiveOffer(updatedOffer);

                                // Navigate to submit BLIK screen
                                router.go(flowRoute, extra: updatedOffer);
                              } else {
                                ref.read(errorProvider.notifier).state =
                                    t.reservations.errors.failedNoTimestamp;
                                if (scaffoldMessenger.mounted) {
                                  scaffoldMessenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        t.reservations.errors.failedNoTimestamp,
                                      ),
                                    ),
                                  );
                                }
                                ref.invalidate(availableOffersProvider);
                              }
                            } catch (e) {
                              final errorMsg =
                                  e is CannotTakeOwnOfferException
                                      ? t.offers.errors.cannotTakeOwnOffer
                                      : t.reservations.errors.failedToReserve(
                                        details: e.toString(),
                                      );
                              ref.read(errorProvider.notifier).state = errorMsg;
                              if (scaffoldMessenger.mounted) {
                                scaffoldMessenger.showSnackBar(
                                  SnackBar(content: Text(errorMsg)),
                                );
                              }
                              ref.invalidate(availableOffersProvider);
                            }
                          }
                          : null,
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _loadCoordinatorConfig() async {
    if (!mounted) return;
    setState(() {
      _isLoadingCoordinatorConfig = true;
      _coordinatorConfigError = null;
    });
    try {
      final apiService = ref.read(apiServiceProvider);
      final offer = ref.read(activeOfferProvider);
      final coordinatorPubkey = offer?.coordinatorPubkey;
      if (coordinatorPubkey == null)
        throw Exception('No coordinator pubkey for active offer');
      final coordinatorInfo = apiService.getCoordinatorInfoByPubkey(
        coordinatorPubkey,
      );
      if (coordinatorInfo == null)
        throw Exception('No coordinator info found for pubkey');
      if (!mounted) return;
      setState(() {
        _coordinatorInfo = coordinatorInfo;
        _reservationDuration = Duration(
          seconds: coordinatorInfo.reservationSeconds,
        );
        _isLoadingCoordinatorConfig = false;
      });
    } catch (e) {
      if (!mounted) return;
      Logger.log.e(
        () =>
            "[OfferListScreen] Error loading coordinator info: ${e.toString()}",
      );
      setState(() {
        _isLoadingCoordinatorConfig = false;
        _coordinatorConfigError = t.system.errors.loadingCoordinatorConfig;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final noOffersTipBackground = isDark
        ? Color.alphaBlend(
            colorScheme.primary.withValues(alpha: 0.12),
            colorScheme.surfaceContainerHigh,
          )
        : const Color(0xFFEFF6FF);
    final noOffersTipBorder = isDark
        ? colorScheme.primary.withValues(alpha: 0.4)
        : const Color(0xFFBFDBFE);
    final noOffersTipForeground = isDark
        ? colorScheme.onSurface
        : const Color(0xFF1D4ED8);
    final noOffersTipIcon = isDark
        ? colorScheme.primary
        : const Color(0xFF2563EB);
    final hasReceivingWalletAsync = ref.watch(hasReceivingWalletProvider);
    final t = Translations.of(context);
    final bitcoinDisplayUnit = ref.watch(bitcoinDisplayUnitProvider);

    final offersAsyncValue = ref.watch(availableOffersProvider);
    final successfulOffersAsync = ref.watch(successfulOffersStatsProvider);
    final publicKeyAsyncValue = ref.watch(publicKeyProvider);
    final myActiveOffer = ref.watch(activeOfferProvider);
    final selectedSystem = ref.watch(selectedPaymentSystemProvider);
    // Only coordinators serving the payment system selected in settings.
    final sortedAllCoordinators = ref
        .watch(discoveredCoordinatorsProvider)
        .maybeWhen(data: (r) => r, orElse: () => <CoordinatorRecord>[])
        .where((r) => r.paymentSystem == selectedSystem.id)
        .toList(growable: false);

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasReceivingWalletAsync.maybeWhen(
            data: (value) => !value,
            orElse: () => false,
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: LightningAddressWidget.buildMissingReceivingWalletWarning(
                context,
                ref,
                t,
              ),
            ),
          Column(
            children: [
              Text(
                t.home.notifications.title,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 24),
              _buildNotificationMessengers(context, t, sortedAllCoordinators),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: offersAsyncValue.when(
              data: (publicOffers) {
                const disputeStates = {
                  'conflict',
                  'securingDispute',
                  'dispute',
                  'refundingMaker',
                  'payingMaker',
                };
                // Private status updates can precede the public relay event.
                // Hide a tracked dispute even while its listing says reserved.
                final offers = publicOffers.where((offer) {
                  if (disputeStates.contains(offer.statusRaw)) return false;
                  final tracked = myActiveOffer;
                  return tracked == null ||
                      tracked.id != offer.id ||
                      tracked.coordinatorPubkey != offer.coordinatorPubkey ||
                      !disputeStates.contains(tracked.statusRaw);
                }).toList();
                if (offers.isEmpty) {
                  return Column(
                    children: [
                      SizedBox(height: 30),
                      Center(child: Text(t.offers.details.noAvailable)),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: noOffersTipBackground,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: noOffersTipBorder),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: noOffersTipIcon,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t.offers.details.noAvailableTip(
                                    app: selectedSystem.brandName,
                                  ),
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    color: noOffersTipForeground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 30),
                      const Divider(height: 32, thickness: 1),
                      Expanded(
                        child: _buildStatsSection(
                          context,
                          successfulOffersAsync,
                          t,
                          sortedCoordinators: sortedAllCoordinators,
                          selectedCoordinatorPubkey:
                              _selectedStatsCoordinatorPubkey,
                          onCoordinatorChanged:
                              (pk) => setState(
                                () => _selectedStatsCoordinatorPubkey = pk,
                              ),
                          currency: selectedSystem.currency,
                        ),
                      ),
                    ],
                  );
                }
                // Keep terminal and payout-tail offers out of the active list,
                // but only count a trade as finished once the taker was paid.
                final nonActiveStatuses = [
                  OfferStatus.settled,
                  OfferStatus.takerPaid,
                  OfferStatus.refundedMaker,
                  OfferStatus.expired,
                  OfferStatus.cancelled,
                ];
                final conflictStatuses = [
                  OfferStatus.conflict,
                  OfferStatus.invalidBlik,
                  OfferStatus.dispute,
                  OfferStatus.refundingMaker,
                ];
                // The available-offers provider emits only funded/reserved
                // offers. Finished trades come from the success-event query.
                final finishedOffers =
                    (successfulOffersAsync.valueOrNull?['offers']
                                as List<Offer>? ??
                            const <Offer>[])
                        .where(
                          (offer) =>
                              offer.status == OfferStatus.takerPaid &&
                              offer.fiatCurrency == selectedSystem.currency,
                        )
                        .toList();
                final activeOffers =
                    offers
                        .where(
                          (offer) =>
                              !nonActiveStatuses.contains(offer.status) &&
                              !conflictStatuses.contains(offer.status),
                        )
                        .toList();

                final bool showActiveOffersList = activeOffers.isNotEmpty;

                return Column(
                  children: [
                    // Active offers
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () async {
                          Logger.log.d(
                            () => "[OfferListScreen] Manual refresh triggered.",
                          );
                          final apiService = await ref.read(
                            initializedApiServiceProvider.future,
                          );
                          await refreshAvailableOffersCache(
                            apiService,
                            ref.read(selectedPaymentSystemProvider),
                          );
                          ref.invalidate(availableOffersProvider);
                          ref.invalidate(activeOfferProvider);
                          await ref.read(availableOffersProvider.future);
                        },
                        child:
                            (!showActiveOffersList)
                                ? Container() // TODO empty no offers placeholder
                                : ListView.builder(
                                  itemCount: activeOffers.length,
                                  itemBuilder: (innerContext, index) {
                                    final offer = activeOffers[index];
                                    final bool isFunded =
                                        offer.status == OfferStatus.funded;
                                    final bool isReserved =
                                        offer.status == OfferStatus.reserved;
                                    final bool isBlikReceived =
                                        offer.status ==
                                        OfferStatus.blikReceived;
                                    // final bool isConflict = offer.status == OfferStatus.conflict;
                                    // final bool isInvalidBlik = offer.status == OfferStatus.invalidBlik;
                                    final publicKey = publicKeyAsyncValue.value;
                                    Widget? trailingWidget;

                                    if (isFunded) {
                                      trailingWidget = ElevatedButton(
                                        onPressed: publicKeyAsyncValue.maybeWhen(
                                          data:
                                              (publicKey) => () async {
                                                if (publicKey == null) {
                                                  return;
                                                }

                                                // Cannot take your own offer
                                                if (offer.makerPubkey ==
                                                    publicKey) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        t
                                                            .offers
                                                            .errors
                                                            .cannotTakeOwnOffer,
                                                      ),
                                                    ),
                                                  );
                                                  return;
                                                }

                                                // Check if there is any receiving-capable wallet
                                                final hasReceivingWallet =
                                                    await ref.read(
                                                      hasReceivingWalletProvider
                                                          .future,
                                                    );
                                                if (!hasReceivingWallet) {
                                                  LightningAddressWidget.showReceivingWalletRequiredDialog(
                                                    context,
                                                    ref,
                                                    t,
                                                  );
                                                  return;
                                                }

                                                final coordInfo = await ref.read(
                                                  coordinatorInfoByPubkeyProvider(
                                                    offer.coordinatorPubkey,
                                                  ).future,
                                                );
                                                if (!context.mounted) return;
                                                final coordinatorSupportsBolt12 =
                                                    coordInfo
                                                        ?.outgoingPaymentTypes
                                                        .contains('bolt12') ??
                                                    false;
                                                final ndk = ref.read(
                                                  ndkProvider,
                                                );
                                                final wallets = ndk?.wallets
                                                    .getWalletsForUnit('sat');
                                                final defaultReceivingWallet =
                                                    ndk
                                                        ?.wallets
                                                        .defaultWalletForReceiving;
                                                final compatibleWallet =
                                                    wallets == null
                                                        ? null
                                                        : selectReceivingWalletForCoordinator(
                                                          wallets,
                                                          coordinatorSupportsBolt12:
                                                              coordinatorSupportsBolt12,
                                                          defaultWallet:
                                                              defaultReceivingWallet,
                                                        );
                                                if (compatibleWallet == null) {
                                                  LightningAddressWidget.showReceivingWalletRequiredDialog(
                                                    context,
                                                    ref,
                                                    t,
                                                    requiresBolt11:
                                                        !coordinatorSupportsBolt12 &&
                                                        wallets != null &&
                                                        hasOnlyBolt12ReceivingWallets(
                                                          wallets,
                                                        ),
                                                  );
                                                  return;
                                                }

                                                // Check terms acceptance
                                                if (coordInfo
                                                        ?.termsOfUsageNaddr !=
                                                    null) {
                                                  final termsAccepted =
                                                      await _checkTermsAcceptance(
                                                        offer.coordinatorPubkey,
                                                        coordInfo!
                                                            .termsOfUsageNaddr,
                                                      );

                                                  if (!termsAccepted) {
                                                    await _showTermsAcceptanceDialog(
                                                      context,
                                                      offer,
                                                      coordInfo,
                                                      publicKey,
                                                      ref,
                                                    );
                                                    return;
                                                  }
                                                }

                                                final takerId = publicKey;
                                                final apiService = ref.read(
                                                  apiServiceProvider,
                                                );
                                                final scaffoldMessenger =
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    );

                                                try {
                                                  // Multi-bank offer: which
                                                  // bank's app the code
                                                  // comes from.
                                                  if (!context.mounted) return;
                                                  final bankChoice =
                                                      await chooseTakerBank(
                                                        context,
                                                        offer,
                                                      );
                                                  if (!bankChoice.proceed) {
                                                    return;
                                                  }
                                                  final takerPayment =
                                                      await reserveTakerInvoiceIfNeeded(
                                                        ref,
                                                        offer,
                                                      );
                                                  final reservation =
                                                      await apiService
                                                          .reserveOffer(
                                                            offer.id,
                                                            takerId,
                                                            offer
                                                                .coordinatorPubkey,
                                                            takerInvoice:
                                                                takerPayment
                                                                    ?.bolt11,
                                                            takerOffer:
                                                                takerPayment
                                                                    ?.bolt12,
                                                            bank:
                                                                bankChoice.bank,
                                                          );

                                                  if (reservation.reservedAt !=
                                                          null ||
                                                      reservation.offer !=
                                                          null) {
                                                    final Offer updatedOffer =
                                                        reservedOfferFromResult(
                                                          offer,
                                                          takerId,
                                                          reservation,
                                                          bank: bankChoice.bank,
                                                        );

                                                    ref
                                                        .read(
                                                          activeOfferProvider
                                                              .notifier,
                                                        )
                                                        .setActiveOffer(
                                                          updatedOffer,
                                                        );

                                                    router.go(
                                                      flowRoute,
                                                      extra: updatedOffer,
                                                    );
                                                  } else {
                                                    ref
                                                        .read(
                                                          errorProvider
                                                              .notifier,
                                                        )
                                                        .state = t
                                                            .reservations
                                                            .errors
                                                            .failedNoTimestamp;
                                                    if (scaffoldMessenger
                                                        .mounted) {
                                                      scaffoldMessenger.showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            t
                                                                .reservations
                                                                .errors
                                                                .failedNoTimestamp,
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                    ref.invalidate(
                                                      availableOffersProvider,
                                                    );
                                                  }
                                                } catch (e) {
                                                  final errorMsg =
                                                      e
                                                              is CannotTakeOwnOfferException
                                                          ? t
                                                              .offers
                                                              .errors
                                                              .cannotTakeOwnOffer
                                                          : t
                                                              .reservations
                                                              .errors
                                                              .failedToReserve(
                                                                details:
                                                                    e.toString(),
                                                              );
                                                  ref
                                                      .read(
                                                        errorProvider.notifier,
                                                      )
                                                      .state = errorMsg;
                                                  if (scaffoldMessenger
                                                      .mounted) {
                                                    scaffoldMessenger
                                                        .showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              errorMsg,
                                                            ),
                                                          ),
                                                        );
                                                  }
                                                  ref.invalidate(
                                                    availableOffersProvider,
                                                  );
                                                }
                                              },
                                          orElse: () => null,
                                        ),
                                        child: Text(t.offers.actions.take),
                                      );
                                    } else if (myActiveOffer != null &&
                                        offer.takerPubkey == publicKey &&
                                        offer.id == myActiveOffer.id &&
                                        (myActiveOffer.isInvalidBlik ||
                                            myActiveOffer.isConflict ||
                                            myActiveOffer.isDispute)) {
                                      // Show button for conflict, dispute, or invalidBlik if it's the active offer
                                      trailingWidget = ElevatedButton(
                                        child: Text(t.offers.actions.view),
                                        onPressed: () {
                                          ref
                                              .read(
                                                activeOfferProvider.notifier,
                                              )
                                              .setActiveOffer(myActiveOffer);
                                          router.go('/flow');
                                        },
                                      );
                                    } else if (isReserved || isBlikReceived) {
                                      if (myActiveOffer != null &&
                                          offer.id == myActiveOffer.id &&
                                          offer.takerPubkey == publicKey &&
                                          !myActiveOffer.isDispute) {
                                        trailingWidget = ElevatedButton(
                                          child: Text(t.offers.actions.view),
                                          onPressed: () {
                                            ref
                                                .read(
                                                  activeOfferProvider.notifier,
                                                )
                                                .setActiveOffer(myActiveOffer);

                                            // Determine which screen to navigate to based on status
                                            Widget destinationScreen;
                                            if (myActiveOffer.status ==
                                                OfferStatus.reserved) {
                                              destinationScreen =
                                                  TakerSubmitBlikScreen(
                                                    initialOffer: myActiveOffer,
                                                  );
                                            } else if (myActiveOffer.status ==
                                                    OfferStatus.blikReceived ||
                                                myActiveOffer.status ==
                                                    OfferStatus
                                                        .blikSentToMaker ||
                                                myActiveOffer.status ==
                                                    OfferStatus
                                                        .makerConfirmed) {
                                              destinationScreen =
                                                  TakerWaitConfirmationScreen(
                                                    offer: myActiveOffer,
                                                  );
                                            } else {
                                              Logger.log.e(
                                                () =>
                                                    "[OfferListScreen] Error: Resuming offer in unexpected state: ${myActiveOffer.status}",
                                              );
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    t
                                                        .offers
                                                        .errors
                                                        .unexpectedState,
                                                  ),
                                                ),
                                              );
                                              return;
                                            }

                                            Navigator.of(
                                              context,
                                              rootNavigator: true,
                                            ).push(
                                              MaterialPageRoute(
                                                builder:
                                                    (context) =>
                                                        destinationScreen,
                                              ),
                                            );
                                          },
                                        );
                                      } else {
                                        trailingWidget = Text(
                                          offer.status.name.toUpperCase(),
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                            fontWeight: FontWeight.bold,
                                          ),
                                        );
                                      }
                                    } else {
                                      trailingWidget = Text(
                                        offer.status.name.toUpperCase(),
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontWeight: FontWeight.bold,
                                        ),
                                      );
                                    }

                                    return Column(
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            if (kIsWeb) {
                                              context.go('/offers/${offer.id}');
                                            } else {
                                              context.push(
                                                '/offers/${offer.id}',
                                              );
                                            }
                                          },
                                          child: Card(
                                            margin: const EdgeInsets.symmetric(
                                              vertical: 5.0,
                                            ),
                                            child: Column(
                                              children: [
                                                if (isFunded)
                                                  FundedOfferProgressIndicator(
                                                    key: ValueKey(
                                                      'progress_funded_${offer.id}',
                                                    ),
                                                    createdAt: offer.createdAt,
                                                  ),
                                                if (isReserved &&
                                                    offer.reservedAt != null &&
                                                    _reservationDuration !=
                                                        null)
                                                  ReservationProgressIndicator(
                                                    key: ValueKey(
                                                      'progress_res_${offer.id}_${_reservationDuration!.inSeconds}',
                                                    ),
                                                    reservedAt:
                                                        offer.reservedAt!,
                                                    maxDuration:
                                                        _reservationDuration!,
                                                  ),
                                                if (isBlikReceived &&
                                                    offer.blikReceivedAt !=
                                                        null)
                                                  BlikConfirmationProgressIndicator(
                                                    key: ValueKey(
                                                      'progress_blik_${offer.id}',
                                                    ),
                                                    blikReceivedAt:
                                                        offer.blikReceivedAt!,
                                                    maxConfirmationTime:
                                                        validityForOffer(offer),
                                                  ),

                                                ListTile(
                                                  leading:
                                                      offer.category != null
                                                          ? SizedBox(
                                                            width: 40,
                                                            height: 40,
                                                            child: Center(
                                                              child:
                                                                  categoryIconWidget(
                                                                    offer
                                                                        .category,
                                                                    28,
                                                                  ),
                                                            ),
                                                          )
                                                          : null,
                                                  title: Text(
                                                    t.offers.details
                                                        .amountWithCurrency(
                                                          amount: formatDouble(
                                                            offer.fiatAmount,
                                                          ),
                                                          currency:
                                                              offer
                                                                  .fiatCurrency,
                                                        ),
                                                  ),
                                                  titleTextStyle: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w300,
                                                        fontSize: 24,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onSurface,
                                                      ),
                                                  subtitle: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        '${t.offers.details.takerFeeLabel}: ${formatBitcoinAmount(context, bitcoinDisplayUnit, offer.takerFees ?? 0)}',
                                                      ),
                                                      OfferBankBadge(
                                                        offer: offer,
                                                      ),
                                                      if (offer.premiumPercent !=
                                                          0) ...[
                                                        const SizedBox(
                                                          height: 6,
                                                        ),
                                                        PremiumChip(
                                                          premiumPercent:
                                                              offer
                                                                  .premiumPercent,
                                                          viewerRole:
                                                              PremiumViewerRole
                                                                  .taker,
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  subtitleTextStyle: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey[700],
                                                  ),
                                                  isThreeLine: true,
                                                  trailing: trailingWidget,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                      ),
                    ),
                    // Finished offers section
                    if (finishedOffers.isNotEmpty)
                      Builder(
                        builder: (context) {
                          // Coordinators present in finished offers, ordered by score
                          final finishedPubkeys =
                              finishedOffers
                                  .map((o) => o.coordinatorPubkey)
                                  .toSet();
                          final sortedFinishedCoordinators =
                              sortedAllCoordinators
                                  .where(
                                    (r) =>
                                        finishedPubkeys.contains(r.pubkeyHex),
                                  )
                                  .toList();
                          // Include any pubkeys not yet in registry
                          for (final pk in finishedPubkeys) {
                            if (!sortedFinishedCoordinators.any(
                              (r) => r.pubkeyHex == pk,
                            )) {
                              sortedFinishedCoordinators.add(
                                CoordinatorRecord(pubkeyHex: pk),
                              );
                            }
                          }

                          // Effective selection: keep if valid, else default to first
                          final effectivePubkey =
                              sortedFinishedCoordinators.isNotEmpty
                                  ? (sortedFinishedCoordinators.any(
                                        (r) =>
                                            r.pubkeyHex ==
                                            _selectedFinishedCoordinatorPubkey,
                                      )
                                      ? _selectedFinishedCoordinatorPubkey!
                                      : sortedFinishedCoordinators
                                          .first
                                          .pubkeyHex)
                                  : null;

                          final filteredFinishedOffers =
                              effectivePubkey != null
                                  ? finishedOffers
                                      .where(
                                        (o) =>
                                            o.coordinatorPubkey ==
                                            effectivePubkey,
                                      )
                                      .toList()
                                  : finishedOffers;

                          return Padding(
                            padding: EdgeInsets.only(
                              top: showActiveOffersList ? 16.0 : 0,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      t.offers.details.finishedOffers,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    if (sortedFinishedCoordinators.length >
                                        1) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: DropdownButton<String>(
                                          value: effectivePubkey,
                                          isExpanded: true,
                                          isDense: true,
                                          underline: const SizedBox.shrink(),
                                          items:
                                              sortedFinishedCoordinators
                                                  .map(
                                                    (c) => DropdownMenuItem<
                                                      String
                                                    >(
                                                      value: c.pubkeyHex,
                                                      child: Text(
                                                        c.name,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                        style: const TextStyle(
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),
                                          onChanged: (value) {
                                            if (value != null) {
                                              setState(() {
                                                _selectedFinishedCoordinatorPubkey =
                                                    value;
                                              });
                                            }
                                          },
                                        ),
                                      ),
                                    ] else if (sortedFinishedCoordinators
                                        .isNotEmpty) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        sortedFinishedCoordinators.first.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey[600],
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 72,
                                  child: Scrollbar(
                                    child: ListView.builder(
                                      shrinkWrap: !showActiveOffersList,
                                      physics:
                                          !showActiveOffersList
                                              ? const NeverScrollableScrollPhysics()
                                              : null,
                                      itemCount: filteredFinishedOffers.length,
                                      itemBuilder: (context, index) {
                                        final offer =
                                            filteredFinishedOffers[index];
                                        return Card(
                                          margin: const EdgeInsets.symmetric(
                                            vertical: 5.0,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16.0,
                                              vertical: 12.0,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  t.offers.details
                                                      .amountWithCurrency(
                                                        amount: formatDouble(
                                                          offer.fiatAmount,
                                                        ),
                                                        currency:
                                                            offer.fiatCurrency,
                                                      ),
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w500,
                                                    fontSize: 14,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${t.offers.details.amountLabel}: ${formatBitcoinAmount(context, bitcoinDisplayUnit, offer.amountSats)}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey[600],
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  '${t.offers.details.takerFeeLabel}: ${formatBitcoinAmount(context, bitcoinDisplayUnit, offer.takerFees ?? 0)}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey[600],
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  maxLines: 1,
                                                ),
                                                if (offer.premiumPercent !=
                                                    0) ...[
                                                  const SizedBox(height: 4),
                                                  PremiumChip(
                                                    premiumPercent:
                                                        offer.premiumPercent,
                                                    viewerRole:
                                                        PremiumViewerRole.taker,
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
              loading: () {
                return Column(
                  children: [
                    SizedBox(height: 30),
                    Center(child: Text(t.offers.details.noAvailable)),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: noOffersTipBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: noOffersTipBorder),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: noOffersTipIcon,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                t.offers.details.noAvailableTip(
                                  app: selectedSystem.brandName,
                                ),
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: noOffersTipForeground,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 30),
                    const Divider(height: 32, thickness: 1),
                    Expanded(
                      child: _buildStatsSection(
                        context,
                        successfulOffersAsync,
                        t,
                        currency: selectedSystem.currency,
                      ),
                    ),
                  ],
                );
              },
              error:
                  (error, stackTrace) => Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          t.offers.errors.loading(details: error.toString()),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed:
                              () => ref.invalidate(availableOffersProvider),
                          child: Text(t.common.buttons.retry),
                        ),
                      ],
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

String formatDouble(double value) {
  // Check if the value is effectively a whole number
  if (value == value.roundToDouble()) {
    return value.toInt().toString();
  } else {
    // Format with up to 2 decimal places, removing trailing zeros
    String asString = value.toStringAsFixed(2);
    // Remove trailing zeros after decimal point
    if (asString.contains('.')) {
      asString = asString.replaceAll(RegExp(r'0+$'), '');
      // Remove decimal point if it's the last character
      if (asString.endsWith('.')) {
        asString = asString.substring(0, asString.length - 1);
      }
    }
    return asString;
  }
}

String _formatDurationFromSeconds(int? totalSeconds) {
  if (totalSeconds == null || totalSeconds < 0) {
    return '-';
  }
  if (totalSeconds == 0) {
    return '0s';
  }
  final duration = Duration(seconds: totalSeconds);
  final minutes = duration.inMinutes;
  final seconds = totalSeconds % 60;

  String result = '';
  if (minutes > 0) {
    result += '${minutes}m ';
  }
  if (seconds > 0 || minutes == 0) {
    result += '${seconds}s';
  }
  return result.trim();
}

String _formatTimeAgo(DateTime dateTime) {
  final now = DateTime.now();
  final difference = now.difference(dateTime);
  if (difference.inSeconds < 60) {
    return '${difference.inSeconds}s ago';
  } else if (difference.inMinutes < 60) {
    return '${difference.inMinutes}m ago';
  } else if (difference.inHours < 24) {
    return '${difference.inHours}h ago';
  } else {
    return '${difference.inDays}d ago';
  }
}

/// Asset icon path for a messenger id used by the notification links.
String _messengerAsset(String id) => 'assets/$id.png';

/// Localized display label for a messenger id.
String _messengerLabel(Translations t, String id) {
  switch (id) {
    case 'telegram':
      return t.home.notifications.telegram;
    case 'matrix':
      return t.home.notifications.matrix;
    case 'simplex':
      return t.home.notifications.simplex;
    case 'signal':
      return t.home.notifications.signal;
    default:
      return id;
  }
}

/// Channel links advertised by a coordinator, falling back to the app's bundled
/// defaults for the payment system when the coordinator advertises none.
/// Notification messenger chips, driven by the enabled coordinators for the
/// selected payment system. Tapping a chip opens a sheet listing every
/// coordinator that supports that messenger with a link to its group.
Widget _buildNotificationMessengers(
  BuildContext context,
  Translations t,
  List<CoordinatorRecord> coordinators,
) {
  final byMessenger =
      <String, List<({CoordinatorRecord coord, String url, String? bank})>>{};
  for (final c in coordinators.where((c) => c.enabled)) {
    // Market-wide links.
    c.channelLinks.forEach((messenger, url) {
      if (url.isEmpty) return;
      (byMessenger[messenger] ??= []).add((coord: c, url: url, bank: null));
    });
    // Per-bank links (bank-scoped markets, e.g. SK): one entry per bank.
    if (c.bankChannelLinks.isNotEmpty) {
      final ps = paymentSystemById(c.paymentSystem);
      final inst =
          ps.instrumentFor(OfferCategory.atm) ?? ps.instrumentFor(null);
      c.bankChannelLinks.forEach((bankId, links) {
        final label = inst?.bankById(bankId)?.label ?? bankId;
        links.forEach((messenger, url) {
          if (url.isEmpty) return;
          (byMessenger[messenger] ??= []).add((
            coord: c,
            url: url,
            bank: label,
          ));
        });
      });
    }
  }
  if (byMessenger.isEmpty) return const SizedBox.shrink();

  return Wrap(
    alignment: WrapAlignment.center,
    spacing: 20,
    runSpacing: 4,
    children: [
      for (final id in CoordinatorInfo.messengerIds)
        if (byMessenger[id] != null)
          InkWell(
            onTap:
                () => _showMessengerCoordinators(
                  context,
                  t,
                  id,
                  byMessenger[id]!,
                ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 23,
                  height: 23,
                  decoration: const BoxDecoration(shape: BoxShape.circle),
                  child: ClipOval(
                    child: Image.asset(
                      _messengerAsset(id),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _messengerLabel(t, id),
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
    ],
  );
}

/// Bottom sheet listing each coordinator that supports [messengerId], each with
/// its logo/name and an external link to the coordinator's group.
Future<void> _showMessengerCoordinators(
  BuildContext context,
  Translations t,
  String messengerId,
  List<({CoordinatorRecord coord, String url, String? bank})> entries,
) {
  return showModalBottomSheet(
    context: context,
    builder:
        (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: ClipOval(
                        child: Image.asset(
                          _messengerAsset(messengerId),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _messengerLabel(t, messengerId),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              for (final e in entries)
                ListTile(
                  leading: _buildCoordinatorIcon(e.coord, size: 28),
                  title: Text(e.coord.name),
                  subtitle:
                      e.bank == null
                          ? paymentSystemById(
                                e.coord.paymentSystem,
                              ).instruments.values.any(
                                (instrument) => instrument.hasBanks,
                              )
                              ? Text(
                                t.home.notifications.channelAllBanks,
                                style: TextStyle(color: Colors.grey[600]),
                              )
                              : null
                          : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  t.home.notifications.channelForBankPrefix,
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                              ),
                              Icon(
                                Icons.account_balance,
                                size: 14,
                                color: Colors.grey[600],
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  e.bank!,
                                  style: TextStyle(
                                    color: Colors.grey[700],
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                t.home.notifications.channelForBankSuffix,
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          ),
                  trailing: const Icon(Icons.open_in_new, size: 20),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    await launchUrl(
                      Uri.parse(e.url),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
  );
}

Widget _buildCoordinatorIcon(CoordinatorRecord c, {double size = 20}) {
  final icon = c.icon;
  if (icon != null && icon.isNotEmpty) {
    if (icon.startsWith('http')) {
      return Image.network(
        icon,
        width: size,
        height: size,
        errorBuilder: (ctx, err, st) => Icon(Icons.account_circle, size: size),
      );
    } else {
      return Image.asset(
        icon,
        width: size,
        height: size,
        errorBuilder: (ctx, err, st) => Icon(Icons.account_circle, size: size),
      );
    }
  }
  return Icon(Icons.account_circle, size: size);
}

Widget _buildStatsSection(
  BuildContext context,
  AsyncValue<Map<String, dynamic>> statsAsyncValue,
  Translations t, {
  List<CoordinatorRecord> sortedCoordinators = const [],
  String? selectedCoordinatorPubkey,
  ValueChanged<String>? onCoordinatorChanged,
  String? currency,
}) {
  return statsAsyncValue.when(
    data: (data) {
      final statsMap = data['stats'] as Map<String, dynamic>? ?? {};
      final last7Days = statsMap['last_7_days'] as Map<String, dynamic>? ?? {};

      final recentOffersData = data['offers'] as List<dynamic>? ?? [];
      // Restrict to the selected payment system so the coordinator dropdown
      // only lists coordinators that actually have finished offers for it.
      final allRecentOffers =
          recentOffersData
              .cast<Offer>()
              .where((o) => currency == null || o.fiatCurrency == currency)
              .toList();

      final localeTag = Localizations.localeOf(context).toLanguageTag();
      final numberFormat = NumberFormat.decimalPattern(localeTag);

      final last7DaysReservationTime =
          last7Days['avg_time_reserved_to_created_seconds'] as num?;
      final last7DaysPaidTime =
          last7Days['avg_time_taker_paid_to_created_seconds'] as num?;

      // Build sorted coordinator list from offers present in the data
      final offerPubkeys =
          allRecentOffers.map((o) => o.coordinatorPubkey).toSet();
      final filteredSortedCoords =
          sortedCoordinators
              .where((r) => offerPubkeys.contains(r.pubkeyHex))
              .toList();
      for (final pk in offerPubkeys) {
        if (!filteredSortedCoords.any((r) => r.pubkeyHex == pk)) {
          filteredSortedCoords.add(CoordinatorRecord(pubkeyHex: pk));
        }
      }

      // Effective selection — always non-null when offers exist
      final effectivePubkey =
          filteredSortedCoords.isNotEmpty
              ? (filteredSortedCoords.any(
                    (r) => r.pubkeyHex == selectedCoordinatorPubkey,
                  )
                  ? selectedCoordinatorPubkey!
                  : filteredSortedCoords.first.pubkeyHex)
              : null;

      final recentOffers =
          effectivePubkey != null
              ? allRecentOffers
                  .where((o) => o.coordinatorPubkey == effectivePubkey)
                  .toList()
              : allRecentOffers;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.home.statistics.title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Combine last 7d and avg stats into one line
                  Text(
                    t.home.statistics.last7DaysSingleLine(
                      count: numberFormat.format(last7Days['count'] ?? 0),
                      avgReservationTime: _formatDurationFromSeconds(
                        last7DaysReservationTime?.round(),
                      ),
                      avgPaidTime: _formatDurationFromSeconds(
                        last7DaysPaidTime?.round(),
                      ),
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),

                  const SizedBox(height: 8),

                  // Coordinator filter — after stats, before list
                  if (filteredSortedCoords.isNotEmpty)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            filteredSortedCoords.map((c) {
                              final selected = c.pubkeyHex == effectivePubkey;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  avatar: _buildCoordinatorIcon(c, size: 16),
                                  label: Text(
                                    c.name,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  selected: selected,
                                  showCheckmark: false,
                                  onSelected:
                                      onCoordinatorChanged != null
                                          ? (_) =>
                                              onCoordinatorChanged(c.pubkeyHex)
                                          : null,
                                ),
                              );
                            }).toList(),
                      ),
                    ),

                  const SizedBox(height: 8),
                  if (recentOffers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(t.offers.details.noSuccessfulTrades),
                    )
                  else
                    Expanded(
                      child: Scrollbar(
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: recentOffers.length,
                          itemBuilder: (context, index) {
                            final offer = recentOffers[index];
                            return InkWell(
                              onTap: () {
                                if (kIsWeb) {
                                  context.go('/offers/${offer.id}');
                                } else {
                                  context.push('/offers/${offer.id}');
                                }
                              },
                              child: Card(
                                margin: const EdgeInsets.symmetric(
                                  vertical: 1.0,
                                  horizontal: 0,
                                ), // less margin
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8.0,
                                    vertical: 8.0,
                                  ), // less padding
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      // Amount and currency
                                      Text(
                                        t.offers.details.amountWithCurrency(
                                          amount: formatDouble(
                                            offer.fiatAmount,
                                          ),
                                          currency: offer.fiatCurrency,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      // Date (now as time ago)
                                      Text(
                                        _formatTimeAgo(
                                          offer.createdAt.toLocal(),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      // Taken after and Paid after (flexible to prevent overflow)
                                      Expanded(
                                        child: Row(
                                          children: [
                                            // Taken after (if available)
                                            if (offer.timeToReserveSeconds !=
                                                null)
                                              Flexible(
                                                child: Text(
                                                  t.offers.details.takenAfter(
                                                    duration:
                                                        _formatDurationFromSeconds(
                                                          offer
                                                              .timeToReserveSeconds,
                                                        ),
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            if (offer.timeToReserveSeconds !=
                                                null)
                                              const SizedBox(width: 8),
                                            // Paid after (if available)
                                            if (offer
                                                    .totalCompletionTimeMakerSeconds !=
                                                null)
                                              Flexible(
                                                child: Text(
                                                  t.offers.details.paidAfter(
                                                    duration:
                                                        _formatDurationFromSeconds(
                                                          offer
                                                              .totalCompletionTimeMakerSeconds,
                                                        ),
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
    },
    loading: () => const Center(child: CircularProgressIndicator()),
    error:
        (error, stackTrace) => Center(
          child: Text(
            t.home.statistics.errors.loading(error: error.toString()),
          ),
        ),
  );
}
