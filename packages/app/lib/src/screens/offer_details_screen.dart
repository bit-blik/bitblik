import 'package:bitblik/src/utils/code_label_ext.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/gen/strings.g.dart';
import 'package:bitblik_core/core.dart';
import '../providers/providers.dart';
import '../services/nostr_service.dart' show reservedOfferFromResult;
import '../flow/flow_provider.dart';
import '../utils/offer_status_label.dart';
import '../services/api_service_nostr.dart';
import '../utils/bitcoin_display.dart';
import 'coordinator_details_screen.dart';
import '../widgets/lightning_address_widget.dart';
import '../widgets/offer_bank_badge.dart';
import '../widgets/progress_indicators.dart';
import '../widgets/premium_info.dart';
import '../widgets/taker_bank_picker.dart';

class OfferDetailsScreen extends ConsumerStatefulWidget {
  final String offerId;

  const OfferDetailsScreen({super.key, required this.offerId});

  @override
  ConsumerState<OfferDetailsScreen> createState() => _OfferDetailsScreenState();
}

class _OfferDetailsScreenState extends ConsumerState<OfferDetailsScreen> {
  /// Payment-system code term for the viewed offer (BLIK / MB WAY).
  String get _code {
    final o = ref.read(offerDetailsProvider(widget.offerId)).valueOrNull;
    return o != null
        ? offerCodeLabel(o)
        : ref.read(selectedPaymentSystemProvider).localizedCodeLabel;
  }

  bool _termsAccepted = false;
  bool _isLoadingTerms = true;
  bool _atmConsentAccepted = false;
  bool _ecommerceConsentAccepted = false;
  bool _autoTakeTriggered = false;
  bool _isTaking = false;

  @override
  void initState() {
    super.initState();
    _loadConsentAcceptance();
    if (kIsWeb) {
      ref.listenManual<AsyncValue<Offer?>>(
        offerDetailsProvider(widget.offerId),
        (previous, next) {
          final offer = next.valueOrNull;
          if (offer == null) return;

          final linkedPaymentSystem = paymentSystemForOffer(offer);
          if (ref.read(selectedPaymentSystemProvider).id ==
              linkedPaymentSystem.id) {
            return;
          }
          ref
              .read(selectedPaymentSystemProvider.notifier)
              .setTemporarily(linkedPaymentSystem);
        },
        fireImmediately: true,
      );
    }
  }

  Future<void> _loadConsentAcceptance() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _atmConsentAccepted = prefs.getBool('consent_atm') ?? false;
      _ecommerceConsentAccepted = prefs.getBool('consent_ecommerce') ?? false;
    });
  }

  Future<void> _saveConsentAcceptance({bool? atm, bool? ecommerce}) async {
    final prefs = await SharedPreferences.getInstance();
    if (atm != null) await prefs.setBool('consent_atm', atm);
    if (ecommerce != null) await prefs.setBool('consent_ecommerce', ecommerce);
  }

  Future<void> _loadTermsAcceptance(
    String coordinatorPubkey,
    String? termsOfUsageNaddr,
  ) async {
    if (termsOfUsageNaddr == null) {
      setState(() {
        _termsAccepted = false;
        _isLoadingTerms = false;
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final key = 'terms_accepted_$coordinatorPubkey';
    final accepted = prefs.getBool(key) ?? false;

    setState(() {
      _termsAccepted = accepted;
      _isLoadingTerms = false;
    });
  }

  Future<void> _saveTermsAcceptance(
    bool accepted,
    String coordinatorPubkey,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'terms_accepted_$coordinatorPubkey';
    await prefs.setBool(key, accepted);

    setState(() {
      _termsAccepted = accepted;
    });
  }

  Future<void> _openTermsOfUsage(String naddr) async {
    final url = 'https://njump.to/$naddr';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  void _showReceivingWalletRequired(
    WidgetRef ref,
    Translations t, {
    bool requiresBolt11 = false,
  }) {
    LightningAddressWidget.showReceivingWalletRequiredDialog(
      context,
      ref,
      t,
      requiresBolt11: requiresBolt11,
    );
  }

  Future<void> _executeTakeOffer({
    required Offer offer,
    required String publicKey,
    required GoRouter router,
  }) async {
    final t = Translations.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final apiService = ref.read(apiServiceProvider);

    // Cannot take your own offer (same maker pubkey).
    if (offer.makerPubkey == publicKey) {
      ref.read(errorProvider.notifier).state =
          t.offers.errors.cannotTakeOwnOffer;
      scaffoldMessenger.showSnackBar(
        SnackBar(content: Text(t.offers.errors.cannotTakeOwnOffer)),
      );
      return;
    }

    setState(() => _isTaking = true);

    final hasReceivingWalletNow = await ref.read(
      hasReceivingWalletProvider.future,
    );
    if (!mounted) return;
    if (!hasReceivingWalletNow) {
      setState(() => _isTaking = false);
      _showReceivingWalletRequired(ref, t);
      return;
    }

    final coordinator = apiService.getCoordinatorInfoByPubkey(
      offer.coordinatorPubkey,
    );
    final coordinatorSupportsBolt12 =
        coordinator?.outgoingPaymentTypes.contains('bolt12') ?? false;
    final ndk = ref.read(ndkProvider);
    final wallets = ndk?.wallets.getWalletsForUnit('sat');
    final defaultReceivingWallet = ndk?.wallets.defaultWalletForReceiving;
    final compatibleWallet =
        wallets == null
            ? null
            : selectReceivingWalletForCoordinator(
              wallets,
              coordinatorSupportsBolt12: coordinatorSupportsBolt12,
              defaultWallet: defaultReceivingWallet,
            );
    if (compatibleWallet == null) {
      setState(() => _isTaking = false);
      _showReceivingWalletRequired(
        ref,
        t,
        requiresBolt11:
            !coordinatorSupportsBolt12 &&
            wallets != null &&
            hasOnlyBolt12ReceivingWallets(wallets),
      );
      return;
    }

    try {
      // Multi-bank offer: the taker says which bank's app the code comes
      // from; the maker then withdraws at that bank's ATM.
      final bankChoice = await chooseTakerBank(context, offer);
      if (!bankChoice.proceed) {
        if (mounted) setState(() => _isTaking = false);
        return;
      }
      // Flow-driven markets that capture the payout invoice at reserve (TWINT)
      // generate it here and send it with reserve_offer.
      final takerPayment = await reserveTakerInvoiceIfNeeded(ref, offer);
      final reservation = await apiService.reserveOffer(
        offer.id,
        publicKey,
        offer.coordinatorPubkey,
        takerInvoice: takerPayment?.bolt11,
        takerOffer: takerPayment?.bolt12,
        bank: bankChoice.bank,
      );
      if (!mounted) return;
      if (reservation.reservedAt != null || reservation.offer != null) {
        final updatedOffer = reservedOfferFromResult(
          offer,
          publicKey,
          reservation,
          bank: bankChoice.bank,
        );
        ref.read(activeOfferProvider.notifier).setActiveOffer(updatedOffer);
        router.go(flowRoute, extra: updatedOffer);
      } else {
        setState(() => _isTaking = false);
        ref.read(errorProvider.notifier).state =
            t.reservations.errors.failedNoTimestamp;
        if (scaffoldMessenger.mounted) {
          scaffoldMessenger.showSnackBar(
            SnackBar(content: Text(t.reservations.errors.failedNoTimestamp)),
          );
        }
        ref.invalidate(availableOffersProvider);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isTaking = false);
      final errorMsg =
          e is CannotTakeOwnOfferException
              ? t.offers.errors.cannotTakeOwnOffer
              : t.reservations.errors.failedToReserve(details: e.toString());
      ref.read(errorProvider.notifier).state = errorMsg;
      if (scaffoldMessenger.mounted) {
        scaffoldMessenger.showSnackBar(SnackBar(content: Text(errorMsg)));
      }
      ref.invalidate(availableOffersProvider);
    }
  }

  ScaffoldMessengerState _scaffoldMessenger() => ScaffoldMessenger.of(context);

  String _categoryLabel(BuildContext context, OfferCategory? category) {
    final t = Translations.of(context);
    switch (category) {
      case OfferCategory.shop:
        return t.offers.details.categories.physicalShop;
      case OfferCategory.atm:
        return t.offers.details.categories.atmCashout;
      case OfferCategory.online:
        return t.offers.details.categories.onlineService;
      case null:
        return '-';
    }
  }

  IconData? _categoryIcon(OfferCategory? category) {
    switch (category) {
      case OfferCategory.shop:
        return Icons.storefront_outlined;
      case OfferCategory.atm:
        return Icons.local_atm_outlined;
      case OfferCategory.online:
        return Icons.shopping_bag_outlined;
      case null:
        return null;
    }
  }

  String? _categoryAsset(OfferCategory? category) {
    switch (category) {
      case OfferCategory.shop:
        return 'assets/category_shop.png';
      case OfferCategory.atm:
        return 'assets/category_atm.png';
      case OfferCategory.online:
        return 'assets/category_online.png';
      case null:
        return null;
    }
  }

  Widget _categoryIconWidget(
    OfferCategory? category,
    double size,
    Color color,
  ) {
    final asset = _categoryAsset(category);
    if (asset != null) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        color: color,
        colorBlendMode: BlendMode.srcIn,
      );
    }
    final icon = _categoryIcon(category);
    if (icon == null) return const SizedBox.shrink();
    return Icon(icon, size: size, color: color);
  }

  List<Color> _categoryGradientColors(OfferCategory? category) {
    switch (category) {
      case OfferCategory.shop:
        // vivid red
        return [const Color(0xFFE53935), const Color(0xA0FF5252)];
      case OfferCategory.atm:
        // vivid green
        return [const Color(0xFF2E9E4F), const Color(0xA04CD964)];
      case OfferCategory.online:
        // vivid blue
        return [const Color(0xFF1E6FE0), const Color(0xA0448AFF)];
      case null:
        return [Colors.grey.shade700, Colors.grey.shade500];
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch available offers for real-time updates
    final availableOffersAsync = ref.watch(availableOffersProvider);
    final offerAsyncValue = ref.watch(offerDetailsProvider(widget.offerId));
    final publicKeyAsyncValue = ref.watch(publicKeyProvider);
    final hasReceivingWalletAsync = ref.watch(hasReceivingWalletProvider);
    final myActiveOffer = ref.watch(activeOfferProvider);
    final bitcoinDisplayUnit = ref.watch(bitcoinDisplayUnitProvider);
    final t = Translations.of(context);
    final router = GoRouter.of(context);

    // When offer disappears from availableOffersProvider (e.g. maker cancels
    // a funded offer), re-fetch offerDetailsProvider to get the updated status.
    ref.listen<AsyncValue<List<Offer>>>(availableOffersProvider, (prev, next) {
      final wasInList =
          prev?.valueOrNull?.any((o) => o.id == widget.offerId) ?? false;
      final isInList =
          next.valueOrNull?.any((o) => o.id == widget.offerId) ?? false;
      if (wasInList && !isInList) {
        ref.invalidate(offerDetailsProvider(widget.offerId));
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text(t.offers.details.selectedOffer)),
      body: offerAsyncValue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (initialOffer) {
          final listedOffer = availableOffersAsync.valueOrNull
              ?.where((candidate) => candidate.id == widget.offerId)
              .firstOrNull;
          if (initialOffer == null && listedOffer == null) {
            return Center(child: Text(t.offers.errors.notFound));
          }

          // The live subscription can find an offer after a one-shot query
          // times out, including when this route was opened directly.
          var offer = initialOffer ?? listedOffer!;

          // Check if we have a real-time update from availableOffersProvider
          availableOffersAsync.whenData((availableOffers) {
            final updatedOffer = availableOffers.firstWhere(
              (o) => o.id == widget.offerId,
              orElse: () => offer,
            );
            // Use the updated offer if it's different
            if (updatedOffer.id == widget.offerId) {
              offer = updatedOffer;
            }
          });

          // Use the helper provider for reservation duration
          final reservationDuration = ref.watch(
            coordinatorReservationDurationProvider(offer.coordinatorPubkey),
          );

          final bool isFunded = offer.status == OfferStatus.funded;
          final bool isReserved = offer.status == OfferStatus.reserved;
          // BLIK confirmation countdown reflects the 2-min lifetime of the
          // BLIK code, anchored to blik_received_at. It must keep running once
          // the maker fetches the code (status -> blikSentToMaker) instead of
          // disappearing/restarting, matching the taker wait-confirmation screen.
          final bool isBlikReceived =
              offer.status == OfferStatus.blikReceived ||
              offer.status == OfferStatus.blikSentToMaker;
          final requiresAtmConsent = offer.category == OfferCategory.atm;
          final requiresEcommerceConsent =
              offer.category == OfferCategory.online;
          final amountTextColor = Theme.of(context).colorScheme.onSurface;

          // Get coordinator info for taker fee calculation
          final coordinatorInfoAsync = ref.watch(
            coordinatorInfoByPubkeyProvider(offer.coordinatorPubkey),
          );

          // Load terms acceptance when coordinator info is available
          coordinatorInfoAsync.whenData((coordInfo) {
            if (coordInfo != null && _isLoadingTerms) {
              _loadTermsAcceptance(
                offer.coordinatorPubkey,
                coordInfo.termsOfUsageNaddr,
              );
            }
          });

          // Calculate exchange rate and amounts (PLN per BTC)
          final exchangeRate =
              offer.amountSats > 0
                  ? ((offer.fiatAmount / offer.amountSats) * 100000000).round()
                  : 0;

          // Calculate taker fee from coordinator's percentage
          final takerFeeAmount = coordinatorInfoAsync.maybeWhen(
            data:
                (coordInfo) =>
                    coordInfo != null
                        ? OfferQuote.takerFeeSats(
                          offer.amountSats,
                          coordInfo.takerFee,
                        )
                        : 0,
            orElse: () => 0,
          );

          final youllReceive = offer.amountSats - takerFeeAmount;

          Widget? actionButton;

          if (_isTaking) {
            actionButton = const SizedBox(
              width: double.infinity,
              height: 56,
              child: Center(child: CircularProgressIndicator()),
            );
          } else if (isFunded) {
            actionButton = SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                onPressed: publicKeyAsyncValue.maybeWhen(
                  data:
                      (publicKey) => coordinatorInfoAsync.maybeWhen(
                        data: (coordInfo) {
                          final hasTerms = coordInfo?.termsOfUsageNaddr != null;
                          final isTermsAccepted = !hasTerms || _termsAccepted;
                          final hasReceivingWallet = hasReceivingWalletAsync
                              .maybeWhen(
                                data: (value) => value,
                                orElse: () => false,
                              );
                          final hasCategoryConsent =
                              (!requiresAtmConsent || _atmConsentAccepted) &&
                              (!requiresEcommerceConsent ||
                                  _ecommerceConsentAccepted);
                          final isOwnOffer =
                              publicKey != null &&
                              offer.makerPubkey == publicKey;
                          final isButtonEnabled =
                              publicKey != null &&
                              !isOwnOffer &&
                              hasReceivingWallet &&
                              isTermsAccepted &&
                              hasCategoryConsent &&
                              !_isLoadingTerms;

                          // Auto-take when notification action was tapped
                          if (isButtonEnabled && !_autoTakeTriggered) {
                            final pendingId = ref.read(
                              pendingAutoTakeOfferIdProvider,
                            );
                            if (pendingId == widget.offerId) {
                              _autoTakeTriggered = true;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!mounted) return;
                                ref
                                    .read(
                                      pendingAutoTakeOfferIdProvider.notifier,
                                    )
                                    .state = null;
                                _executeTakeOffer(
                                  offer: offer,
                                  publicKey: publicKey,
                                  router: router,
                                );
                              });
                            }
                          }

                          return isButtonEnabled
                              ? () => _executeTakeOffer(
                                offer: offer,
                                publicKey: publicKey,
                                router: router,
                              )
                              : null;
                        },
                        loading: () => null,
                        error: (_, _) => null,
                        orElse: () => null,
                      ),
                  orElse: () => null,
                ),
                child: Text(
                  t.offers.actions.takeOffer,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          } else if (myActiveOffer != null &&
              offer.id == myActiveOffer.id &&
              offer.takerPubkey == publicKeyAsyncValue.value! &&
              (myActiveOffer.isInvalidBlik || myActiveOffer.isConflict)) {
            // Show button for conflict or invalidBlik if it's the active offer
            actionButton = SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Theme.of(context).colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: Text(
                  t.offers.actions.view,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () {
                  ref
                      .read(activeOfferProvider.notifier)
                      .setActiveOffer(myActiveOffer);
                  router.go('/flow');
                },
              ),
            );
          } else if (isReserved || isBlikReceived) {
            if (myActiveOffer != null &&
                offer.id == myActiveOffer.id &&
                offer.takerPubkey == publicKeyAsyncValue.value!) {
              actionButton = SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  child: Text(
                    t.offers.actions.view,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () {
                    if (myActiveOffer.status == OfferStatus.reserved) {
                      router.go(flowRoute, extra: myActiveOffer);
                    } else {
                      router.go(flowRoute, extra: myActiveOffer);
                    }
                  },
                ),
              );
            }
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 16.0),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Main offer card with new design
                  Card(
                    elevation: 2,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Stack(
                      children: [
                        if (offer.category != null)
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    _categoryGradientColors(offer.category)[0],
                                    _categoryGradientColors(offer.category)[1],
                                    _categoryGradientColors(
                                      offer.category,
                                    )[1].withValues(alpha: 0.48),
                                    _categoryGradientColors(
                                      offer.category,
                                    )[1].withValues(alpha: 0.16),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.08, 0.22, 0.38, 0.55],
                                ),
                              ),
                            ),
                          ),
                        // Ghost icon anchored top-left
                        if (offer.category != null &&
                            _categoryIcon(offer.category) != null)
                          Positioned(
                            left: -28,
                            top: -28,
                            child: _categoryIconWidget(
                              offer.category,
                              150,
                              Colors.white.withValues(alpha: 0.12),
                            ),
                          ),
                        Column(
                          children: [
                            // Single content area — gradient fades naturally into rows
                            Padding(
                              padding: const EdgeInsets.all(20.0),
                              child: Column(
                                children: [
                                  RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: TextStyle(
                                        fontSize: 42,
                                        color: amountTextColor,
                                      ),
                                      children: [
                                        TextSpan(
                                          text:
                                              (offer.fiatAmount * 100).round() %
                                                          100 ==
                                                      0
                                                  ? offer.fiatAmount
                                                      .toStringAsFixed(0)
                                                  : offer.fiatAmount
                                                      .toStringAsFixed(2),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        TextSpan(
                                          text: ' ${offer.fiatCurrency}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  if (isFunded)
                                    FundedOfferProgressIndicator(
                                      key: ValueKey(
                                        'progress_funded_${offer.id}',
                                      ),
                                      createdAt: offer.createdAt,
                                    ),
                                  if (isReserved &&
                                      offer.reservedAt != null &&
                                      reservationDuration != null)
                                    ReservationProgressIndicator(
                                      key: ValueKey(
                                        'progress_res_${offer.id}_${reservationDuration.inSeconds}',
                                      ),
                                      reservedAt: offer.reservedAt!,
                                      maxDuration: reservationDuration,
                                    ),
                                  if (isBlikReceived &&
                                      offer.blikReceivedAt != null)
                                    BlikConfirmationProgressIndicator(
                                      key: ValueKey(
                                        'progress_blik_${offer.id}',
                                      ),
                                      blikReceivedAt: offer.blikReceivedAt!,
                                      maxConfirmationTime: validityForOffer(
                                        offer,
                                      ),
                                    ),
                                  Center(child: OfferBankBadge(offer: offer)),
                                  const SizedBox(height: 20),

                                  // Exchange Rate row (hide for takerPaid)
                                  if (offer.status != OfferStatus.takerPaid)
                                    _buildInfoRow(
                                      t.offers.details.exchangeRate,
                                      '${_formatNumber(exchangeRate)} ${offer.fiatCurrency}/BTC',
                                      hasInfoIcon: true,
                                      onInfoTap:
                                          () => _showExchangeRateSourcesDialog(
                                            context,
                                          ),
                                    ),

                                  if (offer.status != OfferStatus.takerPaid)
                                    const SizedBox(height: 10),

                                  // Taker fee row (hide for takerPaid and when fee is 0)
                                  if (offer.status != OfferStatus.takerPaid &&
                                      takerFeeAmount != 0)
                                    _buildInfoRow(
                                      t.offers.details.takerFeeLabel,
                                      formatBitcoinAmount(
                                        context,
                                        bitcoinDisplayUnit,
                                        takerFeeAmount,
                                      ),
                                      hasInfoIcon: true,
                                      onInfoTap: () {
                                        coordinatorInfoAsync.whenData((
                                          coordInfo,
                                        ) {
                                          if (coordInfo != null) {
                                            showDialog(
                                              context: context,
                                              builder:
                                                  (context) => AlertDialog(
                                                    title: Text(
                                                      t
                                                          .offers
                                                          .details
                                                          .takerFeeLabel,
                                                    ),
                                                    content: Text(
                                                      t.offers.tooltips
                                                          .takerFeeInfo(
                                                            feePercent:
                                                                coordInfo
                                                                    .takerFee
                                                                    .toString(),
                                                          ),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed:
                                                            () =>
                                                                Navigator.of(
                                                                  context,
                                                                ).pop(),
                                                        child: Text(
                                                          t
                                                              .common
                                                              .buttons
                                                              .close,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                            );
                                          }
                                        });
                                      },
                                    ),

                                  if (offer.status != OfferStatus.takerPaid)
                                    const SizedBox(height: 14),

                                  // You'll receive row (highlighted) (hide for takerPaid)
                                  if (offer.status != OfferStatus.takerPaid)
                                    _buildInfoRow(
                                      t.offers.details.youllReceive,
                                      formatBitcoinAmount(
                                        context,
                                        bitcoinDisplayUnit,
                                        youllReceive,
                                      ),
                                      isHighlighted: true,
                                    ),

                                  // Timing information for completed offers (takerPaid status)
                                  if (offer.status == OfferStatus.takerPaid &&
                                      offer.timeToReserveSeconds != null &&
                                      offer.totalCompletionTimeMakerSeconds !=
                                          null) ...[
                                    const SizedBox(height: 14),

                                    // Taken after
                                    Text(
                                      t.offers.details.takenAfter(
                                        duration: _formatDurationFromSeconds(
                                          offer.timeToReserveSeconds,
                                        ),
                                      ),
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w400,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),

                                    const SizedBox(height: 10),

                                    // Paid after (total time)
                                    Text(
                                      t.offers.details.paidAfter(
                                        duration: _formatDurationFromSeconds(
                                          offer.totalCompletionTimeMakerSeconds,
                                        ),
                                      ),
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w400,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],

                                  const SizedBox(height: 12),

                                  // Separator line
                                  Container(height: 1, color: Colors.grey[300]),

                                  const SizedBox(height: 12),

                                  if (offer.category != null) ...[
                                    _buildInfoRow(
                                      t.offers.details.categoryLabel,
                                      _categoryLabel(context, offer.category),
                                      valuePrefix:
                                          _categoryAsset(offer.category) != null
                                              ? Image.asset(
                                                _categoryAsset(offer.category)!,
                                                width: 22,
                                                height: 22,
                                              )
                                              : null,
                                    ),
                                    if (isFunded &&
                                        offer.category ==
                                            OfferCategory.atm) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.orange.withValues(
                                            alpha: 0.08,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Colors.orange.withValues(
                                              alpha: 0.25,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Checkbox(
                                              value: _atmConsentAccepted,
                                              activeColor: Colors.red,
                                              visualDensity:
                                                  const VisualDensity(
                                                    horizontal: -4,
                                                    vertical: -4,
                                                  ),
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                              onChanged: (value) {
                                                final v = value ?? false;
                                                setState(() {
                                                  _atmConsentAccepted = v;
                                                });
                                                _saveConsentAcceptance(atm: v);
                                              },
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: () {
                                                  showModalBottomSheet(
                                                    context: context,
                                                    builder:
                                                        (ctx) => Padding(
                                                          padding:
                                                              const EdgeInsets.all(
                                                                24,
                                                              ),
                                                          child: Text(
                                                            t
                                                                .offers
                                                                .details
                                                                .consents
                                                                .atm,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 14,
                                                                  height: 1.5,
                                                                ),
                                                          ),
                                                        ),
                                                  );
                                                },
                                                child: Text(
                                                  t.offers.details.consents.atm,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    height: 1.2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 28,
                                                minHeight: 28,
                                              ),
                                              visualDensity:
                                                  const VisualDensity(
                                                    horizontal: -4,
                                                    vertical: -4,
                                                  ),
                                              icon: const Icon(
                                                Icons.info_outline,
                                                color: Colors.orange,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                showModalBottomSheet(
                                                  context: context,
                                                  builder:
                                                      (ctx) => Padding(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              24,
                                                            ),
                                                        child: Text(
                                                          t
                                                              .offers
                                                              .details
                                                              .consents
                                                              .atm,
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 14,
                                                                height: 1.5,
                                                              ),
                                                        ),
                                                      ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (isFunded &&
                                        offer.category ==
                                            OfferCategory.online) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.amber.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: Colors.amber.withValues(
                                              alpha: 0.35,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Checkbox(
                                              value: _ecommerceConsentAccepted,
                                              activeColor: Colors.red,
                                              visualDensity:
                                                  const VisualDensity(
                                                    horizontal: -4,
                                                    vertical: -4,
                                                  ),
                                              materialTapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                              onChanged: (value) {
                                                final v = value ?? false;
                                                setState(() {
                                                  _ecommerceConsentAccepted = v;
                                                });
                                                _saveConsentAcceptance(
                                                  ecommerce: v,
                                                );
                                              },
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: () {
                                                  showModalBottomSheet(
                                                    context: context,
                                                    builder:
                                                        (ctx) => Padding(
                                                          padding:
                                                              const EdgeInsets.all(
                                                                24,
                                                              ),
                                                          child: Text(
                                                            t
                                                                .offers
                                                                .details
                                                                .consents
                                                                .ecommerce(
                                                                  code:
                                                                      offerCodeLabel(
                                                                        offer,
                                                                      ),
                                                                ),
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 14,
                                                                  height: 1.5,
                                                                ),
                                                          ),
                                                        ),
                                                  );
                                                },
                                                child: Text(
                                                  t.offers.details.consents
                                                      .ecommerce(
                                                        code: offerCodeLabel(
                                                          offer,
                                                        ),
                                                      ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    height: 1.2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 28,
                                                minHeight: 28,
                                              ),
                                              visualDensity:
                                                  const VisualDensity(
                                                    horizontal: -4,
                                                    vertical: -4,
                                                  ),
                                              icon: const Icon(
                                                Icons.info_outline,
                                                color: Colors.amber,
                                                size: 18,
                                              ),
                                              onPressed: () {
                                                showModalBottomSheet(
                                                  context: context,
                                                  builder:
                                                      (ctx) => Padding(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              24,
                                                            ),
                                                        child: Text(
                                                          t
                                                              .offers
                                                              .details
                                                              .consents
                                                              .ecommerce(
                                                                code:
                                                                    offerCodeLabel(
                                                                      offer,
                                                                    ),
                                                              ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 14,
                                                                height: 1.5,
                                                              ),
                                                        ),
                                                      ),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                  ],

                                  // Premium/discount row (only when offer
                                  // carries one)
                                  if (offer.premiumPercent != 0) ...[
                                    _buildInfoRow(
                                      premiumLabel(t, offer.premiumPercent),
                                      '${formatSignedPremium(offer.premiumPercent)}%',
                                      hasInfoIcon: true,
                                      onInfoTap:
                                          () => showPremiumInfoDialog(
                                            context,
                                            viewerRole: PremiumViewerRole.taker,
                                            premiumPercent:
                                                offer.premiumPercent,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                  ],

                                  // Coordinator row
                                  coordinatorInfoAsync.when(
                                    data:
                                        (coordInfo) =>
                                            coordInfo != null
                                                ? _buildCoordinatorRow(
                                                  t.offers.details.coordinator,
                                                  coordInfo,
                                                  offer.coordinatorPubkey,
                                                )
                                                : _buildInfoRow(
                                                  t.offers.details.coordinator,
                                                  'Unknown',
                                                ),
                                    loading:
                                        () => _buildInfoRow(
                                          t.offers.details.coordinator,
                                          '...',
                                        ),
                                    error:
                                        (_, _) => _buildInfoRow(
                                          t.offers.details.coordinator,
                                          'Unknown',
                                        ),
                                  ),

                                  // Terms of Usage checkbox (only for funded offers with terms)
                                  if (isFunded)
                                    coordinatorInfoAsync.maybeWhen(
                                      data: (coordInfo) {
                                        if (coordInfo?.termsOfUsageNaddr !=
                                            null) {
                                          return Column(
                                            children: [
                                              const SizedBox(height: 6),
                                              if (_isLoadingTerms)
                                                const Padding(
                                                  padding: EdgeInsets.symmetric(
                                                    vertical: 8.0,
                                                  ),
                                                  child: SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  ),
                                                )
                                              else
                                                Row(
                                                  children: [
                                                    Checkbox(
                                                      value: _termsAccepted,
                                                      onChanged: (bool? value) {
                                                        _saveTermsAcceptance(
                                                          value ?? false,
                                                          offer
                                                              .coordinatorPubkey,
                                                        );
                                                      },
                                                    ),
                                                    Expanded(
                                                      child: Row(
                                                        children: [
                                                          GestureDetector(
                                                            onTap: () {
                                                              _saveTermsAcceptance(
                                                                !_termsAccepted,
                                                                offer
                                                                    .coordinatorPubkey,
                                                              );
                                                            },
                                                            child: Text(
                                                              t
                                                                  .coordinator
                                                                  .selector
                                                                  .termsAccept,
                                                              style: const TextStyle(
                                                                color:
                                                                    Colors
                                                                        .black,
                                                                fontSize: 14,
                                                              ),
                                                            ),
                                                          ),
                                                          MouseRegion(
                                                            cursor:
                                                                SystemMouseCursors
                                                                    .click,
                                                            child: GestureDetector(
                                                              onTap:
                                                                  () => _openTermsOfUsage(
                                                                    coordInfo!
                                                                        .termsOfUsageNaddr!,
                                                                  ),
                                                              child: Text(
                                                                t
                                                                    .coordinator
                                                                    .selector
                                                                    .termsOfUsage,
                                                                style: const TextStyle(
                                                                  color:
                                                                      Colors
                                                                          .blue,
                                                                  fontSize: 14,
                                                                  decoration:
                                                                      TextDecoration
                                                                          .underline,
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
                                          );
                                        }
                                        return const SizedBox.shrink();
                                      },
                                      orElse: () => const SizedBox.shrink(),
                                    ),

                                  const SizedBox(height: 4),

                                  // Receiving wallet hint for funded offers
                                  if (isFunded &&
                                      hasReceivingWalletAsync.maybeWhen(
                                        data: (value) => !value,
                                        orElse: () => false,
                                      )) ...[
                                    const SizedBox(height: 6),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child:
                                          LightningAddressWidget.buildMissingReceivingWalletWarning(
                                            context,
                                            ref,
                                            t,
                                          ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),

                                  // Cannot take your own offer message
                                  if (offer.makerPubkey ==
                                      publicKeyAsyncValue.value)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        t.offers.errors.cannotTakeOwnOffer,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.error,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),

                                  // Action button
                                  if (actionButton != null) actionButton,
                                ],
                              ),
                            ),
                          ],
                        ),

                        // Status ribbon in top-right corner (diagonal)
                        Positioned(
                          top: 20,
                          right: -32,
                          child: _buildStatusRibbon(offer.status.name),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Builds an information row with label and value, matching the design from the image
  Widget _buildInfoRow(
    String label,
    String value, {
    IconData? leadingIcon,
    bool hasInfoIcon = false,
    bool isHighlighted = false,
    VoidCallback? onInfoTap,
    Widget? valuePrefix,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: hasInfoIcon ? onInfoTap : null,
          child: Row(
            children: [
              if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 18, color: Colors.grey[700]),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 16,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w400,
                ),
              ),
              if (hasInfoIcon) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ],
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (valuePrefix != null) ...[valuePrefix, const SizedBox(width: 6)],
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Formats a number with spaces as thousand separators
  String _formatNumber(int number) {
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final formatter = NumberFormat.decimalPattern(localeTag);
    return formatter.format(number);
  }

  /// Formats a duration from seconds in a human-readable format
  String _formatDurationFromSeconds(int? totalSeconds) {
    if (totalSeconds == null || totalSeconds < 0) {
      return '-';
    }
    if (totalSeconds == 0) {
      return '0s';
    }

    if (totalSeconds < 60) {
      return '${totalSeconds}s';
    } else if (totalSeconds < 3600) {
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;
      return seconds > 0 ? '${minutes}m ${seconds}s' : '${minutes}m';
    } else {
      final hours = totalSeconds ~/ 3600;
      final minutes = (totalSeconds % 3600) ~/ 60;
      return minutes > 0 ? '${hours}h ${minutes}m' : '${hours}h';
    }
  }

  /// Shows a dialog with exchange rate sources
  void _showExchangeRateSourcesDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (context) => Dialog(
            backgroundColor: Colors.transparent,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                padding: const EdgeInsets.all(16.0),
                constraints: const BoxConstraints(maxWidth: 320),
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t.offers.tooltips.ratesSources,
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...ApiServiceNostr.exchangeRateSourceNames.map(
                      (name) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        child: Text(
                          name,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }

  /// Builds a coordinator row with icon and name. Tapping the name/logo (or the
  /// trailing arrow) opens the coordinator details screen.
  Widget _buildCoordinatorRow(
    String label,
    CoordinatorInfo coordInfo,
    String pubkey,
  ) {
    // Prefer the kind-0 profile picture over the kind-15125 info icon.
    final icon = ref.watch(coordinatorRecordByPubkeyProvider(pubkey))?.icon;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 16,
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w400,
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => openCoordinatorDetails(context, pubkey),
            child: Row(
              children: [
                if (icon != null) ...[
                  Image.network(
                    icon,
                    width: 20,
                    height: 20,
                    errorBuilder:
                        (context, error, stackTrace) => Icon(
                          Icons.account_balance,
                          size: 20,
                          color: Colors.grey[600],
                        ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  coordInfo.name,
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: Colors.grey[600],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Builds a status ribbon for the card
  Widget _buildStatusRibbon(String status) {
    final t = Translations.of(context);
    Color ribbonColor;
    String ribbonText;

    switch (status.toLowerCase()) {
      case 'created':
        ribbonColor = Colors.grey;
        ribbonText = t.offers.status.created.toUpperCase();
        break;
      case 'funded':
        ribbonColor = Colors.green;
        ribbonText = t.offers.status.funded.toUpperCase();
        break;
      case 'expired':
        ribbonColor = Colors.grey[600]!;
        ribbonText = t.offers.status.expired.toUpperCase();
        break;
      case 'cancelled':
        ribbonColor = Colors.grey[600]!;
        ribbonText = t.offers.status.cancelled.toUpperCase();
        break;
      case 'refundedmaker':
        ribbonColor = Colors.green[700]!;
        ribbonText = t.offers.status.refundedMaker.toUpperCase();
        break;
      case 'reserved':
        ribbonColor = Colors.orange;
        ribbonText = t.offers.status.reserved.toUpperCase();
        break;
      case 'blikreceived':
        ribbonColor = Colors.blue;
        ribbonText = t.offers.status.blikReceived(code: _code).toUpperCase();
        break;
      case 'bliksenttomaker':
        ribbonColor = Colors.lightBlue;
        ribbonText = t.offers.status.blikSentToMaker(code: _code).toUpperCase();
        break;
      case 'invalidblik':
        ribbonColor = Colors.deepOrange;
        ribbonText = t.offers.status.invalidBlik(code: _code).toUpperCase();
        break;
      case 'conflict':
        ribbonColor = Colors.red[700]!;
        ribbonText = t.offers.status.conflict.toUpperCase();
        break;
      case 'dispute':
        ribbonColor = Colors.red[900]!;
        ribbonText = t.offers.status.dispute.toUpperCase();
        break;
      case 'makerconfirmed':
        ribbonColor = Colors.purple;
        ribbonText = t.offers.status.makerConfirmed.toUpperCase();
        break;
      case 'settled':
        ribbonColor = Colors.indigo;
        ribbonText = t.offers.status.settled.toUpperCase();
        break;
      case 'payingtaker':
        ribbonColor = Colors.teal;
        ribbonText = t.offers.status.payingTaker.toUpperCase();
        break;
      case 'takerpaymentfailed':
        ribbonColor = Colors.deepOrange[700]!;
        ribbonText = t.offers.status.takerPaymentFailed.toUpperCase();
        break;
      case 'takerpaid':
        ribbonColor = Colors.green[700]!;
        ribbonText = t.offers.status.takerPaid.toUpperCase();
        break;
      default:
        ribbonColor = Colors.blueGrey;
        ribbonText = status.toUpperCase();
    }

    return Transform.rotate(
      angle: 0.785398, // 45 degrees in radians
      child: Container(
        width: 140,
        height: 30,
        decoration: BoxDecoration(
          color: ribbonColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            ribbonText,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ),
    );
  }
}

extension OfferCopyWith on Offer {
  Offer copyWith({
    String? id,
    int? amountSats,
    int? takerFees,
    int? makerFees,
    String? fiatCurrency,
    double? fiatAmount,
    OfferStatus? status,
    String? coordinatorPubkey,
    DateTime? createdAt,
    String? makerPubkey,
    String? takerPubkey,
    DateTime? reservedAt,
    DateTime? blikReceivedAt,
    String? blikCode,
    String? holdInvoicePaymentHash,
  }) {
    return Offer(
      id: id ?? this.id,
      amountSats: amountSats ?? this.amountSats,
      takerFees: takerFees ?? this.takerFees,
      makerFees: makerFees ?? this.makerFees,
      fiatCurrency: fiatCurrency ?? this.fiatCurrency,
      fiatAmount: fiatAmount ?? this.fiatAmount,
      status: status ?? this.status,
      coordinatorPubkey: coordinatorPubkey ?? this.coordinatorPubkey,
      createdAt: createdAt ?? this.createdAt,
      makerPubkey: makerPubkey ?? this.makerPubkey,
      takerPubkey: takerPubkey ?? this.takerPubkey,
      reservedAt: reservedAt ?? this.reservedAt,
      blikReceivedAt: blikReceivedAt ?? this.blikReceivedAt,
      blikCode: blikCode ?? this.blikCode,
      holdInvoicePaymentHash:
          holdInvoicePaymentHash ?? this.holdInvoicePaymentHash,
    );
  }
}
