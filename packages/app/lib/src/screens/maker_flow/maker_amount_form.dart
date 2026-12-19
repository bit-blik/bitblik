import 'package:bitblik/src/utils/code_label_ext.dart';
import 'dart:async';
import 'dart:ui' as ui show TextDirection;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../i18n/gen/strings.g.dart';
import 'package:bitblik_core/core.dart';
import '../../providers/providers.dart';
import '../../services/api_service_nostr.dart';
import '../../services/funding_payment.dart';
import '../../settings/app_preferences.dart';
import '../../widgets/bolt12_badge.dart';
import '../../widgets/premium_info.dart';
import '../coordinator_details_screen.dart';
import 'twint_code_scanner_screen.dart';

// CoordinatorRecord comes from bitblik_core

// Progress indicator widget for maker flow
class MakerProgressIndicator extends ConsumerWidget {
  final int activeStep; // 1, 2, or 3

  const MakerProgressIndicator({super.key, this.activeStep = 1});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final code = ref.watch(selectedPaymentSystemProvider).localizedCodeLabel;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8.0,
        runSpacing: 4.0,
        children: [
          // Step 1: Create Offer
          Text(
            t.maker.amountForm.progress.step1,
            style: TextStyle(
              fontSize: 13,
              fontWeight: activeStep >= 1 ? FontWeight.w500 : FontWeight.w400,
              color: activeStep == 1
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const Text('>', style: TextStyle(fontSize: 14, color: Colors.grey)),
          // Step 2: Wait for Taker
          Text(
            t.maker.amountForm.progress.step2,
            style: TextStyle(
              fontSize: 13,
              fontWeight: activeStep >= 2 ? FontWeight.w500 : FontWeight.w400,
              color: activeStep == 2
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const Text('>', style: TextStyle(fontSize: 14, color: Colors.grey)),
          // Step 3: Use BLIK
          Text(
            t.maker.amountForm.progress.step3(code: code),
            style: TextStyle(
              fontSize: 13,
              fontWeight: activeStep == 3 ? FontWeight.w500 : FontWeight.w400,
              color: activeStep >= 3
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingBeakPainter extends CustomPainter {
  const _OnboardingBeakPainter({
    required this.color,
    required this.shadowColor,
  });

  final Color color;
  final Color shadowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final shadowPath = Path()
      ..moveTo(size.width * 0.5, 0)
      ..lineTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawShadow(shadowPath, shadowColor, 2, false);

    final fillPath = Path()
      ..moveTo(size.width * 0.5, 0)
      ..lineTo(size.width * 0.15, size.height)
      ..lineTo(size.width * 0.85, size.height)
      ..close();
    final paint = Paint()..color = color;
    canvas.drawPath(fillPath, paint);
  }

  @override
  bool shouldRepaint(covariant _OnboardingBeakPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.shadowColor != shadowColor;
  }
}

class MakerAmountForm extends ConsumerStatefulWidget {
  const MakerAmountForm({super.key});

  @override
  ConsumerState<MakerAmountForm> createState() => _MakerAmountFormState();
}

class _MakerAmountFormState extends ConsumerState<MakerAmountForm> {
  /// Active payment method chosen by the user; drives the offer currency and
  /// the fiat exchange-rate lookup.
  PaymentSystem get _method => ref.read(selectedPaymentSystemProvider);

  /// The payment instrument for the current category (falls back to the
  /// market's sole instrument when no category is chosen). Drives code length,
  /// ATM presets/denominations and the bank picker.
  InstrumentSpec? get _instrument =>
      _method.instrumentFor(_selectedCategory) ?? _method.instrumentFor(null);

  /// Whether the maker must pick a bank for this offer (SK ATM). The chosen
  /// bank is fixed for the offer's lifetime — the maker withdraws at its ATM.
  bool get _needsBank => _instrument?.hasBanks ?? false;

  /// The maker's first-choice bank, resolved against the current instrument.
  /// Older apps see a multi-bank offer under this bank alone.
  BankSpec? get _selectedBank => _instrument?.bankById(_selectedBankId);

  /// First-choice bank id (the first of [_offerBankIds]).
  String? get _selectedBankId =>
      _offerBankIds.isEmpty ? null : _offerBankIds.first;

  /// Whether the selected coordinator takes several banks per offer
  /// (`multi_bank_v1`). Without it the picker stays single-choice: an older
  /// coordinator would silently keep only the first bank.
  bool get _canPickSeveralBanks =>
      _selectedCoordinatorInfo?.supportsMultiBankOffers == true;

  /// The banks this offer will accept: every ticked bank, or just the first
  /// when the coordinator can't take more than one.
  List<String> get _offerBankIds => _canPickSeveralBanks
      ? _selectedBankIds
      : _selectedBankIds.take(1).toList();

  /// [_offerBankIds] resolved to their specs (unknown ids dropped).
  List<BankSpec> get _offerBanks => banksIn(_instrument, _offerBankIds);

  /// The first of the offer's banks that [fails] an amount check, wrapped so
  /// "the instrument default failed" (no banks: tested once with a null
  /// bank) differs from "every bank passed" (null).
  ({BankSpec? bank})? _firstOfferBankFailing(bool Function(BankSpec?) fails) {
    final banks = _offerBanks;
    for (final bank in banks.isEmpty ? <BankSpec?>[null] : banks) {
      if (fails(bank)) return (bank: bank);
    }
    return null;
  }

  /// Pick the default banks: a remembered multi-bank selection if it is still
  /// valid, else the single default from [_resolveDefaultBank].
  List<String> _resolveDefaultBanks(
    String? remembered,
    List<String> rememberedList,
  ) {
    final inst =
        _method.instrumentFor(OfferCategory.atm) ?? _method.instrumentFor(null);
    if (inst == null || !inst.hasBanks) return const [];
    final valid = [for (final b in banksIn(inst, rememberedList)) b.id];
    if (valid.length > 1) return valid;
    final single = _resolveDefaultBank(remembered);
    return single == null ? const [] : [single];
  }

  /// Pick the default bank for a bank-scoped market: the remembered bank if it
  /// is still valid, else the first bank. Null for bank-agnostic markets.
  String? _resolveDefaultBank(String? remembered) {
    final inst =
        _method.instrumentFor(OfferCategory.atm) ?? _method.instrumentFor(null);
    if (inst == null || !inst.hasBanks) return null;
    if (remembered != null && inst.bankById(remembered) != null) {
      return remembered;
    }
    return inst.banks.first.id;
  }

  bool get _usesMakerProvidedCodeFlow =>
      _method.makerProvidesCodeAtOfferCreation;
  bool get _usesShopQr =>
      _method.id == 'twint' && _selectedCategory == OfferCategory.shop;
  String get _makerPayload => _usesShopQr
      ? _makerCodeController.text
      : _makerCodeController.text.trim();
  bool get _validMakerCode =>
      _instrument?.validate(_makerPayload, bank: _selectedBank) ?? false;
  bool get _makerProvidedFieldsVisible =>
      !_usesMakerProvidedCodeFlow ||
      _showMakerProvidedEntryForm ||
      _fiatController.text.trim().isNotEmpty ||
      _makerCodeController.text.trim().isNotEmpty;
  String get _makerCodePlaceholder =>
      List.filled(_method.codeLength, '0').join();

  static const _categoryOnboardingDismissedKey =
      'maker_category_onboarding_dismissed';
  static final _categoryOnboardingNewCutoff = DateTime(2026, 10, 1);

  final _fiatController = TextEditingController();
  final _makerCodeController = TextEditingController();
  final _amountFocusNode = FocusNode(); // Add FocusNode for amount input
  final _makerCodeFocusNode = FocusNode();
  double? _satsEquivalent;
  double? _rate;
  String? _amountErrorText;
  bool _showMakerProvidedEntryForm = false;

  bool _isLoadingInitialData = true;
  bool _isImportingTwint = false;
  String? _coordinatorInfoError;

  String? _selectedCoordinatorPubkey; // Remember selected coordinator pubkey
  CoordinatorInfo? _selectedCoordinatorInfo;
  bool _coordinatorPickerOpen = false; // Drives the dropdown arrow direction
  bool _termsAccepted = false; // Track if terms of usage are accepted
  bool _hasTriedAutoSelect = false; // Track if we've tried to auto-select
  // True once the user manually picks a coordinator from the chooser. While
  // set, amount-driven auto re-selection won't override their choice (unless
  // the chosen coordinator no longer fits the entered amount).
  bool _userPickedCoordinator = false;
  OfferCategory? _selectedCategory = OfferCategory.shop;
  OfferCategory _defaultCategoryPreference = OfferCategory.shop;
  // Banks ticked by the maker for bank-scoped markets (SK ATM), first choice
  // first. Empty for bank-agnostic markets. Defaulted to the last-used
  // selection / first bank. Read through [_offerBankIds].
  List<String> _selectedBankIds = const [];
  double _premiumPercent = 0; // Maker premium % (negative = discount)
  double _defaultPremiumPreference = 0;
  bool _premiumEnabled = false;
  bool _userAdjustedPremium = false;
  String? _preferredCoordinatorPubkey;
  BitcoinDisplayUnit _bitcoinDisplayUnit = BitcoinDisplayUnit.sats;
  bool _ecommerceRiskAccepted = false;
  bool _showCategoryOnboarding = false;
  bool _categoryOnboardingExpanded = false;

  /// For the ATM category the amount is picked from preset buttons by default;
  /// the "Custom" button flips this to the free-form text input.
  bool _customAmountMode = false;

  @override
  void initState() {
    super.initState();
    _fiatController.addListener(_validateAndRecalculate);
    _makerCodeController.addListener(() {
      if (mounted) setState(() {});
    });
    _amountFocusNode.addListener(_onAmountFocusChange);
    _loadInitialData();
    _loadEcommerceRiskAccepted();
    _loadCategoryOnboardingState();

    // Auto-focus the amount input when the screen is created. The real focus
    // usually lands after _loadInitialData finishes (see _focusAmountIfManual),
    // since the form is replaced by a loader until then.
    _focusAmountIfManual();
  }

  @override
  void dispose() {
    _fiatController.removeListener(_validateAndRecalculate);
    _amountFocusNode.removeListener(_onAmountFocusChange);
    _fiatController.dispose();
    _makerCodeController.dispose();
    _amountFocusNode.dispose();
    _makerCodeFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadEcommerceRiskAccepted() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _ecommerceRiskAccepted =
          prefs.getBool('maker_ecommerce_risk_accepted') ?? false;
    });
  }

  Future<void> _saveEcommerceRiskAccepted(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('maker_ecommerce_risk_accepted', value);
  }

  Future<void> _loadCategoryOnboardingState() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _showCategoryOnboarding =
          !(prefs.getBool(_categoryOnboardingDismissedKey) ?? false);
    });
  }

  Future<void> _dismissCategoryOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_categoryOnboardingDismissedKey, true);
    if (!mounted) return;
    setState(() {
      _showCategoryOnboarding = false;
      _categoryOnboardingExpanded = false;
    });
  }

  String _categoryOnboardingTitle(Translations t) {
    final now = DateTime.now();
    if (now.isBefore(_categoryOnboardingNewCutoff)) {
      return '${t.maker.amountForm.onboarding.titlePrefix}: ${t.maker.amountForm.onboarding.title}';
    }
    return t.maker.amountForm.onboarding.title;
  }

  Future<void> _loadInitialData() async {
    if (!mounted) return;
    setState(() {
      _isLoadingInitialData = true;
      _coordinatorInfoError = null;
      _rate = null;
    });

    final apiService = ref.read(apiServiceProvider);

    try {
      final preferences = await AppPreferencesStore.load();
      // Explicit default (offer-creation settings) wins over the last-used
      // bank, and over a last-used multi-bank selection.
      final defaultBank = await AppPreferencesStore.loadDefaultBank(_method.id);
      final rememberedBanks = defaultBank == null
          ? await AppPreferencesStore.loadLastBanks(_method.id)
          : const <String>[];
      final rememberedBank =
          defaultBank ?? await AppPreferencesStore.loadLastBank(_method.id);
      if (!mounted) return;
      setState(() {
        _defaultCategoryPreference = preferences.offerCreation.defaultCategory;
        _selectedCategory = preferences.offerCreation.defaultCategory;
        _premiumEnabled = preferences.offerCreation.premiumEnabled;
        _defaultPremiumPreference =
            preferences.offerCreation.defaultPremiumPercent;
        _premiumPercent = preferences.offerCreation.premiumEnabled
            ? preferences.offerCreation.defaultPremiumPercent
            : 0;
        _preferredCoordinatorPubkey =
            preferences.offerCreation.preferredCoordinatorPubkey;
        _bitcoinDisplayUnit = preferences.display.bitcoinDisplayUnit;
        _selectedBankIds = _resolveDefaultBanks(
          rememberedBank,
          rememberedBanks,
        );
      });

      final rate = await apiService.getBtcRate(_method.currency);
      if (!mounted) return;
      setState(() {
        _rate = rate;
      });

      // Auto-select first responsive coordinator if available
      _autoSelectCoordinator();

      // min/max will be set when coordinator is selected
      _validateAndRecalculate();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _coordinatorInfoError = t.system.errors.loadingCoordinatorConfig;
      });
    } finally {
      if (!mounted) return;
      setState(() {
        _isLoadingInitialData = false;
      });
      // Form is now built (was a loader until here); focus the amount input.
      _focusAmountIfManual();
    }
  }

  /// Focus the amount input when the user will type the amount directly: always
  /// for the standard flow, and for the maker-provided-code flow (TWINT) only
  /// when the fields are shown for manual entry (e.g. on web, no camera scan)
  /// and the amount is still empty.
  void _focusAmountIfManual() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _usesShopQr) return;
      if (!_usesMakerProvidedCodeFlow ||
          (_makerProvidedFieldsVisible &&
              _fiatController.text.trim().isEmpty)) {
        _amountFocusNode.requestFocus();
      }
    });
  }

  void _autoSelectCoordinator() {
    if (_selectedCoordinatorPubkey != null) return; // Already selected

    final coordinatorsAsync = ref.read(enabledCoordinatorsProvider);
    if (coordinatorsAsync is AsyncData<List<CoordinatorRecord>>) {
      final coordinators = _filterByAmount(coordinatorsAsync.value);
      final responsiveCoordinators = coordinators
          .where((c) => c.responsive == true)
          .toList();
      if (responsiveCoordinators.isNotEmpty) {
        _selectCoordinator(_choosePreferredCoordinator(responsiveCoordinators));
      }
    }
  }

  void _onAmountFocusChange() {
    if (mounted) setState(() {});
    if (!_amountFocusNode.hasFocus) {
      _reSelectCoordinatorForAmount();
    }
  }

  void _reSelectCoordinatorForAmount() {
    final coordinatorsAsync = ref.read(enabledCoordinatorsProvider);
    if (coordinatorsAsync is! AsyncData<List<CoordinatorRecord>>) return;

    final filtered = _filterByAmount(coordinatorsAsync.value);
    final responsive = filtered.where((c) => c.responsive == true).toList();

    if (responsive.isEmpty) {
      if (_satsEquivalent != null) {
        setState(() {
          _selectedCoordinatorPubkey = null;
          _selectedCoordinatorInfo = null;
          _hasTriedAutoSelect = false;
        });
      }
      return;
    }

    // Respect a manual choice as long as it still fits the entered amount.
    if (_userPickedCoordinator) {
      final stillFits = responsive.any(
        (c) => c.pubkey == _selectedCoordinatorPubkey,
      );
      if (stillFits) return;
    }

    // Otherwise settle on the first (highest-priority) coordinator that fits.
    final best = _choosePreferredCoordinator(responsive);
    if (best.pubkey != _selectedCoordinatorPubkey) {
      _selectCoordinator(best);
    }
  }

  CoordinatorRecord _choosePreferredCoordinator(
    List<CoordinatorRecord> candidates,
  ) {
    final preferredPubkey = _preferredCoordinatorPubkey;
    if (preferredPubkey ==
        OfferCreationPreferences.cheapestCoordinatorSentinel) {
      return candidates.reduce((a, b) => b.makerFee < a.makerFee ? b : a);
    }
    if (preferredPubkey != null) {
      for (final coordinator in candidates) {
        if (coordinator.pubkey == preferredPubkey) return coordinator;
      }
    }
    return candidates.first;
  }

  /// Keep the selected coordinator's info in step with the live registry so
  /// fees/limits refreshed after a coordinator restart show up without the
  /// user re-picking it. Runs during build, so it assigns without setState.
  void _syncSelectedCoordinatorInfo(
    AsyncValue<List<CoordinatorRecord>> coordinatorsAsync,
  ) {
    final pubkey = _selectedCoordinatorPubkey;
    if (pubkey == null) return;
    final records = coordinatorsAsync.valueOrNull;
    if (records == null) return;
    for (final r in records) {
      if (r.pubkey != pubkey) continue;
      final live = r.toCoordinatorInfo();
      if (live != null && live != _selectedCoordinatorInfo) {
        _selectedCoordinatorInfo = live;
      }
      return;
    }
  }

  Future<void> _selectCoordinator(
    CoordinatorRecord coordinator, {
    bool userInitiated = false,
  }) async {
    final supportsCategory = _supportsOfferCategory(coordinator.version);
    setState(() {
      // Sticky for the current screen session: once the user has manually
      // touched the coordinator picker, blur-time auto-selection should stop
      // overriding their in-range choice.
      if (userInitiated) {
        _userPickedCoordinator = true;
      }
      _selectedCoordinatorPubkey = coordinator.pubkey;
      _selectedCoordinatorInfo = coordinator.toCoordinatorInfo();
      if (!supportsCategory) {
        _selectedCategory = null;
        _ecommerceRiskAccepted = false;
      } else {
        // Clamp to categories the active payment method allows (MB WAY = ATM
        // only). Falls back to the method's first supported category.
        final supported = _method.supportedCategories;
        if (_selectedCategory == null ||
            !supported.contains(_selectedCategory)) {
          _selectedCategory = supported.contains(_defaultCategoryPreference)
              ? _defaultCategoryPreference
              : supported.first;
        }
      }
      // Clamp premium (or discount) to the newly selected coordinator's
      // advertised range.
      _premiumPercent = resolvePremiumForCoordinator(
        premiumEnabled: _premiumEnabled,
        range: coordinator.premiumRange,
        userAdjusted: _userAdjustedPremium,
        current: _premiumPercent,
        defaultPreference: _defaultPremiumPreference,
      );
    });

    // Load terms acceptance from SharedPreferences
    if (coordinator.termsOfUsageNaddr != null) {
      final prefs = await SharedPreferences.getInstance();
      final key = 'terms_accepted_${coordinator.pubkey}';
      final accepted = prefs.getBool(key) ?? false;
      setState(() {
        _termsAccepted = accepted;
      });
    } else {
      setState(() {
        _termsAccepted = true; // No terms to accept
      });
    }

    // min/max values are used for validation only
    _validateAndRecalculate();
  }

  void _validateAndRecalculate() {
    final text = _fiatController.text;
    String? currentError;
    double? parsedFiat;
    double? sats;

    // Parse first; compute sats independently from coordinator selection
    // so we can match against any enabled coordinator's range.
    if (text.isEmpty) {
      parsedFiat = null;
    } else {
      final fiatString = text.replaceAll(',', '.');
      parsedFiat = double.tryParse(fiatString);
      if (parsedFiat == null) {
        currentError = t.exchange.errors.invalidFormat;
      } else if (parsedFiat <= 0) {
        currentError = t.exchange.errors.mustBePositive;
      } else if (_rate != null) {
        sats = parsedFiat * (1 / _rate!) * 100000000;
      }
    }

    // Validate against the union of all enabled coordinators' ranges.
    // "Too low/high" only when no coordinator fits at all.
    final enabledAsync = ref.read(enabledCoordinatorsProvider);
    final enabled = enabledAsync is AsyncData<List<CoordinatorRecord>>
        ? enabledAsync.value
        : const <CoordinatorRecord>[];

    if (currentError == null && sats != null && enabled.isNotEmpty) {
      final satsInt = sats.round();
      // Find any match (responsive or not) for range error messaging.
      CoordinatorRecord? anyMatch;
      for (final c in enabled) {
        if (satsInt >= c.minAmountSats && satsInt <= c.maxAmountSats) {
          anyMatch = c;
          break;
        }
      }
      if (anyMatch == null && _rate != null) {
        final globalMinSats = enabled
            .map((c) => c.minAmountSats)
            .reduce((a, b) => a < b ? a : b);
        final globalMaxSats = enabled
            .map((c) => c.maxAmountSats)
            .reduce((a, b) => a > b ? a : b);
        final minFiat =
            ((globalMinSats / 100000000.0) * _rate! * 100).ceil() / 100;
        final maxFiat = ((globalMaxSats / 100000000.0) * _rate!)
            .floor()
            .toDouble();
        if (parsedFiat! < minFiat) {
          currentError = t.exchange.errors.tooLowFiat(
            minAmount: minFiat.toStringAsFixed(2),
            currency: _method.currencySymbol,
          );
        } else if (parsedFiat > maxFiat) {
          currentError = t.exchange.errors.tooHighFiat(
            maxAmount: maxFiat.toStringAsFixed(0),
            currency: _method.currencySymbol,
          );
        }
      }
    }

    // ATM cash-out must be an amount the ATM can actually dispense (a
    // combination of the bank's banknote nominals). Resolved per chosen bank
    // for bank-scoped markets (SK), else the instrument default.
    final atmInstrument = _instrument;
    final isAtm = _selectedCategory == OfferCategory.atm;
    // A final copy, so the per-bank checks below can close over it.
    final atmFiat = isAtm ? parsedFiat : null;
    final notDispensing =
        currentError == null && atmFiat != null && atmInstrument != null
        ? _firstOfferBankFailing(
            (bank) => !atmInstrument.canDispenseAtmAmount(atmFiat, bank: bank),
          )
        : null;
    if (notDispensing != null) {
      currentError = t.exchange.errors.atmNotDispensable(
        notes:
            '${atmInstrument!.denominationsFor(notDispensing.bank).join(', ')} ${_method.currencySymbol}',
      );
    }

    // Some banks cap a single cardless withdrawal below the coordinator's own
    // maximum (Prima banka: 200 EUR per code), so the amount has to clear the
    // chosen bank's limit too — otherwise the offer funds and only fails at the
    // ATM.
    // Every ticked bank must pay the amount out: any of them may end up
    // running the offer.
    final capped =
        currentError == null && atmFiat != null && atmInstrument != null
        ? _firstOfferBankFailing(
            (bank) =>
                atmInstrument.maxAmountFor(bank) != null &&
                !atmInstrument.isWithinAtmLimit(atmFiat, bank: bank),
          )
        : null;
    if (capped != null) {
      currentError = t.exchange.errors.atmOverBankLimit(
        bank: capped.bank?.label ?? _method.label,
        limit: atmInstrument!.maxAmountFor(capped.bank).toString(),
        currency: _method.currencySymbol,
      );
    }

    setState(() {
      _amountErrorText = currentError;
      _satsEquivalent = (currentError == null) ? sats : null;
    });
  }

  Future<void> _initiateOffer() async {
    final coordinatorPubkey = _selectedCoordinatorPubkey;
    if (coordinatorPubkey == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a coordinator first'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    final supportsCategory = _supportsOfferCategory(
      _selectedCoordinatorInfo?.version,
    );
    if (supportsCategory && _selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.maker.amountForm.errors.categoryRequired)),
      );
      return;
    }
    if (_needsBank && _selectedBankId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.maker.amountForm.bank.required)));
      return;
    }
    if (supportsCategory &&
        _selectedCategory == OfferCategory.online &&
        !_ecommerceRiskAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t.maker.amountForm.errors.ecommerceConfirmationRequired,
          ),
        ),
      );
      return;
    }

    final publicKeyAsyncValue = ref.read(publicKeyProvider);
    final makerId = publicKeyAsyncValue.value;
    if (makerId == null) {
      ref.read(errorProvider.notifier).state =
          t.maker.amountForm.errors.publicKeyNotLoaded;
      return;
    }

    final fiatString = _fiatController.text.replaceAll(',', '.');
    final fiatAmount = double.parse(fiatString);
    final makerCode = _makerPayload;
    if (_usesShopQr && _selectedCoordinatorInfo?.supportsTwintShopQr != true) {
      ref.read(errorProvider.notifier).state =
          t.twint.shop.coordinatorUnsupported;
      return;
    }
    if (_usesShopQr &&
        TwintShopQr.tryParse(makerCode)?.matchesAmount(fiatAmount) != true) {
      ref.read(errorProvider.notifier).state = t.twint.shop.invalidQr;
      return;
    }
    if (_method.makerProvidesCodeAtOfferCreation && !_validMakerCode) {
      ref
          .read(errorProvider.notifier)
          .state = t.maker.amountForm.errors.initiating(
        details:
            'Invalid ${_method.codeLabel} code. Expected ${_method.codeLength} digits.',
      );
      return;
    }

    ref.read(isLoadingProvider.notifier).state = true;
    ref.read(errorProvider.notifier).state = null;

    try {
      final offerBank = _needsBank ? _selectedBankId : null;
      // Multi-bank offer: every ticked bank, first choice first.
      final offerBanks = _needsBank ? _offerBankIds : const <String>[];
      final offerCategory = supportsCategory ? _selectedCategory : null;
      final coordinatorInfo = _selectedCoordinatorInfo;
      if (_satsEquivalent == null || coordinatorInfo == null) {
        throw const FormatException('A funding estimate is required.');
      }
      final apiService = ref.read(apiServiceProvider);
      // Estimate from a rate fetched now, not the one cached when the form
      // opened: the coordinator prices the offer at this moment, and a few
      // minutes of normal price movement can exceed the estimate tolerance.
      final rate = await apiService.getBtcRate(_method.currency, refresh: true);
      final satsEstimate = fiatAmount / rate * 100000000;
      final estimate = FundingEstimate(
        coordinatorPubkey: coordinatorPubkey,
        makerPubkey: makerId,
        fiatAmount: fiatAmount,
        fiatCurrency: _method.currency,
        premiumPercent: _premiumPercent,
        totalSats:
            (satsEstimate * (1 - _premiumPercent / 100) +
                    satsEstimate * coordinatorInfo.makerFee / 100)
                .round(),
        makerFeesSats: (satsEstimate * coordinatorInfo.makerFee / 100).ceil(),
      );
      final result = await apiService.initiateOfferFiat(
        fiatAmount: fiatAmount,
        fiatCurrency: _method.currency,
        category: offerCategory,
        coordinatorPubkey: coordinatorPubkey,
        premiumPercent: _premiumPercent,
        blikCode: _method.makerProvidesCodeAtOfferCreation ? makerCode : null,
        bank: offerBank,
        banks: offerBanks.length > 1 ? offerBanks : null,
        fundingEstimate: estimate,
      );
      if (offerBank != null) {
        await AppPreferencesStore.saveLastBank(_method.id, offerBank);
        await AppPreferencesStore.saveLastBanks(_method.id, offerBanks);
      }
      if (!mounted) return;
      if (result.containsKey('_clientFundingEstimate') &&
          result['_clientFundingEstimate'] == null) {
        throw const FormatException(
          'The original client estimate is unavailable. Payment remains blocked; do not replace it with a new estimate.',
        );
      }
      final paymentHash = result['paymentHash'] as String;
      final createdOffer = Offer(
        id: paymentHash,
        // Keep Offer.amountSats as the trade principal. The hold invoice
        // itself is principal + makerFees; storing that gross amount
        // here made later refund code add the fee a second time.
        amountSats: result['amountSats'],
        makerFees: result['makerFees'],
        status: OfferStatus.created,
        fiatAmount: fiatAmount,
        fiatCurrency: _method.currency,
        createdAt: DateTime.now(),
        holdInvoicePaymentHash: paymentHash,
        holdInvoice: result['holdInvoice'],
        makerPubkey: makerId,
        coordinatorPubkey: coordinatorPubkey,
        paymentSystemId: _method.id,
        bankId: offerBank,
        bankIds: offerBanks.length > 1 ? offerBanks : const [],
        category: offerCategory,
        blikCode: _method.makerProvidesCodeAtOfferCreation ? makerCode : null,
        premiumPercent:
            (result['premiumPercent'] as num?)?.toDouble() ??
            estimate.premiumPercent,
      );
      // The payment gate validates the invoice before exposing payment controls.
      // Keep the original estimate even when validation fails, for diagnostics.
      ref.read(fundingEstimateProvider.notifier).state = (
        offerId: createdOffer.id,
        estimate: result['_clientFundingEstimate'] is Map
            ? FundingEstimate.fromJson(
                Map<String, dynamic>.from(
                  result['_clientFundingEstimate'] as Map,
                ),
              )
            : estimate,
      );
      ref.read(holdInvoiceProvider.notifier).state = createdOffer.holdInvoice;
      ref.read(paymentHashProvider.notifier).state = paymentHash;
      await ref.read(activeOfferProvider.notifier).setActiveOffer(createdOffer);
      await apiService.completeOfferInitiation(paymentHash);
      if (mounted) {
        context.push("/pay");
      }
    } catch (e) {
      ref.read(errorProvider.notifier).state = t.maker.amountForm.errors
          .initiating(details: e.toString());
    } finally {
      if (mounted) {
        ref.read(isLoadingProvider.notifier).state = false;
      }
    }
  }

  /// Logo for the selected coordinator. Prefers the kind-0 profile picture
  /// over the kind-15125 info icon.
  // Kind-0 profile name when published (matches the rest of the app),
  // falling back to the kind-15125 info name.
  String _selectedCoordinatorName() {
    final pk = _selectedCoordinatorPubkey;
    final record = pk == null
        ? null
        : ref.watch(coordinatorRecordByPubkeyProvider(pk));
    return record?.name ?? _selectedCoordinatorInfo?.name ?? '';
  }

  Widget _buildSelectedCoordinatorLogo() {
    final pk = _selectedCoordinatorPubkey;
    final icon = pk == null
        ? null
        : ref.watch(coordinatorRecordByPubkeyProvider(pk))?.icon;
    if (icon != null && icon.isNotEmpty) {
      return icon.startsWith('http')
          ? Image.network(
              icon,
              width: 22,
              height: 22,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.account_circle, size: 24),
            )
          : Image.asset(icon, width: 22, height: 22);
    }
    return const Icon(Icons.account_circle, size: 24);
  }

  Widget _buildDetailRow(
    String label,
    Widget value, {
    IconData? infoIcon,
    VoidCallback? onInfoTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          GestureDetector(
            onTap: infoIcon != null ? onInfoTap : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey,
                  ),
                ),
                if (infoIcon != null) ...[
                  const SizedBox(width: 4),
                  Icon(infoIcon, size: 16, color: Colors.grey),
                ],
              ],
            ),
          ),
          const Spacer(),
          value,
        ],
      ),
    );
  }

  void _showExchangeRateSourcesDialog(BuildContext context) {
    final apiService = ref.read(apiServiceProvider);
    final t = Translations.of(context);
    showDialog(
      context: context,
      builder: (context) => Dialog(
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
            child: FutureBuilder<({Map<String, double?> rates, DateTime fetchedAt})>(
              future: apiService.getSourceRates(_method.currency),
              builder: (context, snapshot) {
                final data = snapshot.data;
                final rates = data?.rates;
                return Column(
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
                    ...ApiServiceNostr.exchangeRateSourceNames.map((name) {
                      final rate = rates?[name];
                      final rateText = rates == null
                          ? '…'
                          : rate != null
                          ? '${_formatNumber(rate.round())} ${_method.currency}/BTC'
                          : '—';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              rateText,
                              style: TextStyle(
                                color: rate != null
                                    ? Colors.white
                                    : Colors.grey[500],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (data != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        '${t.offers.tooltips.ratesFetchedAt} ${data.fetchedAt.hour.toString().padLeft(2, '0')}:${data.fetchedAt.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(color: Colors.grey[500], fontSize: 11),
                        textAlign: TextAlign.right,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Restrict the coordinator list by the currently entered sats amount.
  /// When no amount is entered yet we show every coordinator so the user
  /// can still browse.
  List<CoordinatorRecord> _filterByAmount(List<CoordinatorRecord> source) {
    final sats = _satsEquivalent;
    if (sats == null) return source;
    final satsInt = sats.round();
    return source
        .where((c) => satsInt >= c.minAmountSats && satsInt <= c.maxAmountSats)
        .toList(growable: false);
  }

  Future<void> _showCoordinatorPicker(BuildContext context) async {
    final coordinatorsAsync = ref.read(enabledCoordinatorsProvider);
    if (coordinatorsAsync is AsyncData<List<CoordinatorRecord>>) {
      final coordinators = coordinatorsAsync.value;
      if (coordinators.isEmpty) return;
      setState(() => _coordinatorPickerOpen = true);
      await showModalBottomSheet(
        context: context,
        builder: (context) {
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: coordinators.map((coordinator) {
                final rate = _rate ?? 1.0;
                final minPln = (coordinator.minAmountSats / 100000000.0 * rate)
                    .toStringAsFixed(2);
                final maxPln = (coordinator.maxAmountSats / 100000000.0 * rate)
                    .floor()
                    .toString();
                final feePct = coordinator.makerFee.toStringAsFixed(2);
                final t = Translations.of(context);
                final sats = _satsEquivalent;
                final outOfRange =
                    sats != null &&
                    (sats.round() < coordinator.minAmountSats ||
                        sats.round() > coordinator.maxAmountSats);
                final notResponsive =
                    coordinator.responsive == false ||
                    coordinator.responsive == null;
                final disabled = notResponsive || outOfRange;
                return ListTile(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          (coordinator.icon != null &&
                                  coordinator.icon!.isNotEmpty)
                              ? (coordinator.icon!.startsWith('http')
                                    ? Image.network(
                                        coordinator.icon!,
                                        width: 32,
                                        height: 32,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.account_circle,
                                          size: 32,
                                        ),
                                      )
                                    : Image.asset(
                                        coordinator.icon!,
                                        width: 32,
                                        height: 32,
                                      ))
                              : const Icon(Icons.account_circle, size: 32),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              coordinator.name,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: disabled ? Colors.grey : null,
                                  ),
                            ),
                          ),
                          if (coordinator.responsive == true && !outOfRange)
                            const Padding(
                              padding: EdgeInsets.only(left: 4.0),
                              child: Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 18,
                              ),
                            ),
                          const Spacer(),
                          Radio<String>(
                            value: coordinator.pubkey,
                            groupValue: _selectedCoordinatorPubkey,
                            onChanged: disabled
                                ? null
                                : (_) {
                                    Navigator.of(context).pop();
                                    _selectCoordinator(
                                      coordinator,
                                      userInitiated: true,
                                    );
                                  },
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (coordinator.version.isNotEmpty ||
                          coordinator.supportsBolt12Payouts) ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (coordinator.version.isNotEmpty)
                              Text(
                                'v${coordinator.version}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: Colors.grey),
                              ),
                            if (coordinator.supportsBolt12Payouts)
                              const Bolt12Badge(compact: true),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            t.coordinator.info.rangeDisplay(
                              minAmount: minPln,
                              maxAmount: maxPln,
                              currency: _method.currencySymbol,
                            ),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: disabled ? Colors.grey : null,
                                ),
                          ),
                          Text(
                            t.coordinator.info.feeDisplay(fee: feePct),
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.blueGrey),
                          ),
                          Text(
                            '${t.coordinator.management.metricNetworkOffers}: ${coordinator.networkFinishedCount}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: Colors.green),
                          ),
                        ],
                      ),
                    ],
                  ),
                  onTap: disabled
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          _selectCoordinator(coordinator, userInitiated: true);
                        },
                  tileColor: disabled
                      ? Colors.grey.withValues(alpha: 0.15)
                      : null,
                );
              }).toList(),
            ),
          );
        },
      );
      if (mounted) setState(() => _coordinatorPickerOpen = false);
    }
  }

  Widget _buildGradientButton({
    required VoidCallback? onPressed,
    required Widget child,
    double height = 56,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isEnabled = onPressed != null;
    final foregroundColor = switch ((isEnabled, theme.brightness)) {
      (true, _) => Colors.white,
      (false, Brightness.dark) => colors.outline,
      (false, Brightness.light) => colors.onSurface.withValues(alpha: 0.38),
    };
    final disabledBackgroundColor = theme.brightness == Brightness.dark
        ? colors.surfaceContainerHighest
        : Colors.grey[300];

    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: isEnabled
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFF0000), // Bright red/pink
                  Color(0xFFFF007F), // Bright magenta/pink
                ],
              )
            : null,
        color: isEnabled ? null : disabledBackgroundColor,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(24),
          child: Center(
            child: IconTheme.merge(
              data: IconThemeData(color: foregroundColor),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: foregroundColor),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _scanTwintCodeAndAmount() async {
    if (ref.read(isLoadingProvider)) return;
    if (_usesShopQr) {
      final result = await Navigator.of(context).push<TwintScanResult>(
        MaterialPageRoute(
          builder: (_) => const TwintCodeScannerScreen(acceptShopQr: true),
        ),
      );
      if (!mounted || !_usesShopQr || result == null) return;
      final shopQr = TwintShopQr.tryParse(result.rawQr ?? '');
      if (shopQr == null) {
        if (!_applyOnlineTwintResult(result)) {
          _showInvalidShopQr();
        }
        return;
      }
      setState(() {
        _showMakerProvidedEntryForm = true;
        _makerCodeController.text = shopQr.payload;
        _fiatController.text = shopQr.amountText;
      });
      FocusScope.of(context).unfocus();
      return;
    }
    final result = await Navigator.of(context).push<TwintScanResult>(
      MaterialPageRoute(
        builder: (_) => const TwintCodeScannerScreen(acceptShopQr: true),
      ),
    );
    if (!mounted || result == null) return;

    if (_applyShopTwintResult(result)) return;

    setState(() {
      _showMakerProvidedEntryForm = true;
    });

    if (result.code != null && result.code!.isNotEmpty) {
      _makerCodeController.text = result.code!;
    }
    if (result.amount != null && result.amount! > 0) {
      final amountText = result.amount!
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'\.00$'), '');
      _fiatController.text = amountText;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_makerCodeController.text.trim().isEmpty) {
        _makerCodeFocusNode.requestFocus();
      } else if (_fiatController.text.trim().isEmpty) {
        _amountFocusNode.requestFocus();
      } else {
        FocusScope.of(context).unfocus();
      }
    });
  }

  Future<void> _importTwintCodeAndAmount() async {
    if (ref.read(isLoadingProvider) || _isImportingTwint) return;
    setState(() => _isImportingTwint = true);
    try {
      if (_usesShopQr) {
        final result = await importTwintScreenshot(
          scanAmount: true,
          allowOnlineOcrUpload: _confirmOnlineOcrUpload,
        );
        if (!mounted || !_usesShopQr) return;
        if (result == null) {
          _showImportFailure();
          return;
        }
        final shopQr = TwintShopQr.tryParse(result.rawQr ?? '');
        if (shopQr == null) {
          if (!_applyOnlineTwintResult(result)) {
            _showInvalidShopQr();
          }
          return;
        }
        setState(() {
          _showMakerProvidedEntryForm = true;
          _makerCodeController.text = shopQr.payload;
          _fiatController.text = shopQr.amountText;
        });
      } else {
        final result = await importTwintScreenshot(
          scanAmount: true,
          allowOnlineOcrUpload: _confirmOnlineOcrUpload,
        );
        if (!mounted) return;
        if (result == null) {
          _showImportFailure();
          return;
        }
        if (_applyShopTwintResult(result)) return;
        setState(() => _showMakerProvidedEntryForm = true);
        if (result.code != null && result.code!.isNotEmpty) {
          _makerCodeController.text = result.code!;
        }
        if (result.amount != null && result.amount! > 0) {
          _fiatController.text = result.amount!
              .toStringAsFixed(2)
              .replaceFirst(RegExp(r'\.00$'), '');
        }
      }
      FocusScope.of(context).unfocus();
    } catch (_) {
      if (mounted) _showImportFailure();
    } finally {
      if (mounted) setState(() => _isImportingTwint = false);
    }
  }

  void _showImportFailure() {
    final t = Translations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _usesShopQr
              ? t.twint.shop.imageFailed
              : t.twint.scanner.status.imageFailed,
        ),
      ),
    );
  }

  Future<bool> _confirmOnlineOcrUpload() async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Use online OCR?'),
            content: const Text(
              'The CHF amount could not be read on this device. '
              'OCR.space will receive this image to extract text. '
              'Do you want to upload it?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('OK'),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showInvalidShopQr() {
    final t = Translations.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(t.twint.shop.invalidQr)));
  }

  bool _applyOnlineTwintResult(TwintScanResult result) {
    final code =
        result.code ??
        parseTwintScreenshotText(result.rawQr ?? '', scanAmount: false)?.code;
    if (code == null ||
        code.isEmpty ||
        !_method.supportedCategories.contains(OfferCategory.online)) {
      return false;
    }
    setState(() {
      _selectedCategory = OfferCategory.online;
      _makerCodeController.text = code;
      _fiatController.text = result.amount == null
          ? ''
          : result.amount!
                .toStringAsFixed(2)
                .replaceFirst(RegExp(r'\.00$'), '');
      _showMakerProvidedEntryForm = true;
      _customAmountMode = false;
      _ecommerceRiskAccepted = false;
    });
    FocusScope.of(context).unfocus();
    return true;
  }

  bool _applyShopTwintResult(TwintScanResult result) {
    final shopQr = TwintShopQr.tryParse(result.rawQr ?? '');
    if (shopQr == null ||
        !_method.supportedCategories.contains(OfferCategory.shop)) {
      return false;
    }
    setState(() {
      _selectedCategory = OfferCategory.shop;
      _makerCodeController.text = shopQr.payload;
      _fiatController.text = shopQr.amountText;
      _showMakerProvidedEntryForm = true;
      _customAmountMode = false;
    });
    FocusScope.of(context).unfocus();
    return true;
  }

  void _showManualMakerProvidedEntry() {
    if (_usesShopQr) return;
    setState(() {
      _showMakerProvidedEntryForm = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_fiatController.text.trim().isEmpty) {
        _amountFocusNode.requestFocus();
      } else {
        _makerCodeFocusNode.requestFocus();
      }
    });
  }

  Widget _buildMakerProvidedScanCard() {
    final t = Translations.of(context);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? colors.onPrimaryContainer : const Color(0xFF0D8C7A);
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 18),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: isDark ? colors.surfaceContainerLow : const Color(0xFFF2FBF9),
        border: Border.all(
          color: isDark ? colors.outlineVariant : const Color(0xFFCFEDE7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark
                      ? colors.primaryContainer
                      : const Color(0xFFDDF5F0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.qr_code_scanner_rounded, color: accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.maker.amountForm.twintScan.cardTitle(
                        code: _method.codeLabel,
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _usesShopQr
                          ? t.twint.shop.scanInstructions
                          : t.maker.amountForm.twintScan.cardBody,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: isDark
                            ? colors.onSurfaceVariant
                            : Colors.grey[700],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 44,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 7,
                  child: _buildGradientButton(
                    onPressed: ref.watch(isLoadingProvider) || _isImportingTwint
                        ? null
                        : _scanTwintCodeAndAmount,
                    height: 44,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.camera_alt_rounded),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            t.maker.amountForm.twintScan.scanButton,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: OutlinedButton(
                    onPressed: ref.watch(isLoadingProvider) || _isImportingTwint
                        ? null
                        : _importTwintCodeAndAmount,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                      side: BorderSide(color: colors.error),
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    child: _isImportingTwint
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.error,
                            ),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _usesShopQr
                                  ? t.twint.shop.importImage
                                  : t.twint.scanner.importImage,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (!_usesShopQr)
            Center(
              child: TextButton(
                onPressed: _showManualMakerProvidedEntry,
                child: Text(t.maker.amountForm.twintScan.manualButton),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMakerProvidedCodeField() {
    final t = Translations.of(context);
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_usesShopQr) {
      return Column(
        children: [
          Text(t.twint.shop.scanned, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: ref.watch(isLoadingProvider)
                ? null
                : _scanTwintCodeAndAmount,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(t.twint.shop.rescan),
          ),
        ],
      );
    }
    final hasValue = _makerCodeController.text.trim().isNotEmpty;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
      decoration: BoxDecoration(
        color: isDark ? colors.surfaceContainerLow : Colors.grey[50],
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? colors.outlineVariant : Colors.grey.shade300,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                t.maker.amountForm.twintScan.codeLabel(code: _method.codeLabel),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? colors.onSurfaceVariant : Colors.grey[700],
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _scanTwintCodeAndAmount,
                icon: const Icon(Icons.center_focus_strong, size: 16),
                label: Text(t.maker.amountForm.twintScan.rescan),
                style: TextButton.styleFrom(
                  foregroundColor: isDark
                      ? colors.onSurfaceVariant
                      : Colors.grey[700],
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final available = constraints.maxWidth.clamp(
                0.0,
                double.infinity,
              );
              final perChar = _method.codeLength > 0
                  ? available / _method.codeLength
                  : 0.0;
              final fontSize = (perChar / 1.25).clamp(28.0, 52.0);
              final letterSpacing = (fontSize * 0.22).clamp(4.0, 10.0);
              final textStyle = TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                letterSpacing: letterSpacing,
                height: 1.1,
              );
              // Size the field to exactly fit the full code and center that
              // box, so the text block sits centered while the field itself
              // stays left-aligned and the cursor starts at its left edge.
              final placeholderPainter = TextPainter(
                text: TextSpan(text: _makerCodePlaceholder, style: textStyle),
                textDirection: ui.TextDirection.ltr,
              )..layout();
              final fieldWidth = (placeholderPainter.width + 4).clamp(
                0.0,
                available,
              );
              return Center(
                child: SizedBox(
                  width: fieldWidth,
                  child: TextField(
                    controller: _makerCodeController,
                    focusNode: _makerCodeFocusNode,
                    keyboardType: TextInputType.number,
                    maxLength: _method.codeLength,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.left,
                    style: textStyle,
                    decoration: InputDecoration(
                      hintText: _makerCodePlaceholder,
                      hintStyle: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w400,
                        letterSpacing: letterSpacing,
                        color: isDark
                            ? colors.onSurfaceVariant.withValues(alpha: 0.55)
                            : Colors.grey[350],
                        height: 1.1,
                      ),
                      border: InputBorder.none,
                      counterText: '',
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            hasValue
                ? t.maker.amountForm.twintScan.helperFilled(
                    code: _method.codeLabel,
                  )
                : t.maker.amountForm.twintScan.helperEmpty(
                    digits: _method.codeLength,
                  ),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: isDark ? colors.onSurfaceVariant : Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryOnboardingCard(Translations t) {
    const noteBackground = Color(0xFFFFF4CC);
    const noteAccent = Color(0xFF8A5A00);

    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 36),
            child: SizedBox(
              width: 18,
              height: 12,
              child: CustomPaint(
                painter: _OnboardingBeakPainter(
                  color: noteBackground.withValues(alpha: 0.96),
                  shadowColor: const Color(0x12000000),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            decoration: BoxDecoration(
              color: noteBackground.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x16000000),
                  blurRadius: 14,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFE8A3).withValues(alpha: 0.96),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lightbulb_outline,
                        color: noteAccent,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _categoryOnboardingTitle(t),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF513400),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _dismissCategoryOnboarding,
                      icon: const Icon(Icons.close, size: 17),
                      visualDensity: VisualDensity.compact,
                      splashRadius: 17,
                      color: Colors.grey[600],
                      tooltip: t.common.buttons.close,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  t.maker.amountForm.onboarding.body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: Color(0xFF6B4B06),
                  ),
                ),
                const SizedBox(height: 14),
                Column(
                  children: OfferCategory.values
                      .map((category) {
                        final label = switch (category) {
                          OfferCategory.shop =>
                            t.maker.amountForm.category.options.physicalShop,
                          OfferCategory.atm =>
                            t.maker.amountForm.category.options.atmCashout,
                          OfferCategory.online =>
                            t.maker.amountForm.category.options.onlineService,
                        };
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: category != OfferCategory.values.last
                                ? 8
                                : 0,
                          ),
                          child: Row(
                            children: [
                              _categoryIconWidget(category, 22, noteAccent),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  label,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF6B4B06),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    setState(() {
                      _categoryOnboardingExpanded =
                          !_categoryOnboardingExpanded;
                    });
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE9A8).withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _categoryOnboardingExpanded
                                ? t.maker.amountForm.onboarding.hideWhy
                                : t.maker.amountForm.onboarding.showWhy,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: noteAccent,
                            ),
                          ),
                        ),
                        AnimatedRotation(
                          turns: _categoryOnboardingExpanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: const Icon(
                            Icons.keyboard_arrow_down,
                            color: noteAccent,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8DE).withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.maker.amountForm.onboarding.whyTitle,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF6B4B06),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            t.maker.amountForm.onboarding.whyBody,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.42,
                              color: Color(0xFF7A5A10),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  crossFadeState: _categoryOnboardingExpanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 180),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _dismissCategoryOnboarding,
                    style: TextButton.styleFrom(
                      foregroundColor: noteAccent,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(t.maker.amountForm.onboarding.cta),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _categoryShortLabel(OfferCategory category, Translations t) {
    switch (category) {
      case OfferCategory.shop:
        return t.maker.amountForm.category.shortLabels.shop;
      case OfferCategory.atm:
        return t.maker.amountForm.category.shortLabels.atm;
      case OfferCategory.online:
        return t.maker.amountForm.category.shortLabels.online;
    }
  }

  void _showAllCategoriesInfoDialog() {
    final t = Translations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.maker.amountForm.category.label),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: OfferCategory.values.map((category) {
              final hint = switch (category) {
                OfferCategory.shop =>
                  t.maker.amountForm.category.physicalShopHint(
                    code: _method.localizedCodeLabel,
                    app: _method.brandName,
                  ),
                OfferCategory.atm => t.maker.amountForm.category.atmHint,
                OfferCategory.online =>
                  t.maker.amountForm.category.ecommerceWarningBody(
                    code: _method.localizedCodeLabel,
                  ),
              };
              final name = switch (category) {
                OfferCategory.shop =>
                  t.maker.amountForm.category.options.physicalShop,
                OfferCategory.atm =>
                  t.maker.amountForm.category.options.atmCashout,
                OfferCategory.online =>
                  t.maker.amountForm.category.options.onlineService,
              };
              return Padding(
                padding: EdgeInsets.only(
                  bottom: category != OfferCategory.values.last ? 16 : 0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _categoryIconWidget(category, 22, Colors.grey[700]!),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hint,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.common.buttons.close),
          ),
        ],
      ),
    );
  }

  IconData _categoryIcon(OfferCategory category) {
    switch (category) {
      case OfferCategory.shop:
        return Icons.storefront_outlined;
      case OfferCategory.atm:
        return Icons.local_atm_outlined;
      case OfferCategory.online:
        return Icons.shopping_cart_checkout_outlined;
    }
  }

  String? _categoryAsset(OfferCategory category) {
    switch (category) {
      case OfferCategory.shop:
        return 'assets/category_shop.png';
      case OfferCategory.atm:
        return 'assets/category_atm.png';
      case OfferCategory.online:
        return 'assets/category_online.png';
    }
  }

  /// Bank chooser for bank-scoped ATM markets (SK). Selecting a bank re-runs
  /// amount validation (presets/denominations/caps are per bank) and
  /// re-scales the countdown copy shown downstream.
  ///
  /// Where the coordinator takes multi-bank offers, the chips tick on and off:
  /// a maker standing between several banks' ATMs ticks each of them, and the
  /// first taker from any of them gets the offer. The first ticked bank is the
  /// first choice; the last one can't be unticked.
  Widget _buildBankPicker(Translations t) {
    final banks = _instrument?.banks ?? const <BankSpec>[];
    if (banks.isEmpty) return const SizedBox.shrink();
    final several = _canPickSeveralBanks;
    final ticked = _offerBankIds;
    // The tightest code window among the ticked banks is the one to warn of.
    final offerBanks = _offerBanks;
    final shortest = offerBanks.isEmpty
        ? null
        : offerBanks.reduce((a, b) => a.validity <= b.validity ? a : b);

    void toggle(BankSpec b) {
      setState(() {
        if (!several) {
          _selectedBankIds = [b.id];
        } else if (ticked.contains(b.id)) {
          if (ticked.length > 1) {
            _selectedBankIds = [
              for (final id in ticked)
                if (id != b.id) id,
            ];
          }
        } else {
          _selectedBankIds = [...ticked, b.id];
        }
      });
      // Presets/denominations/caps changed → revalidate.
      _validateAndRecalculate();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Centered when the chips fit (extra space split equally on both
          // sides); scrolls horizontally when they don't.
          LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final b in banks)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: several
                            ? FilterChip(
                                label: Text(b.label),
                                selected: ticked.contains(b.id),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                labelPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                onSelected: (_) => toggle(b),
                              )
                            : ChoiceChip(
                                label: Text(b.label),
                                selected: b.id == _selectedBankId,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                labelPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                onSelected: (_) => toggle(b),
                              ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (several) ...[
            const SizedBox(height: 6),
            Text(
              t.maker.amountForm.bank.multiHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (shortest != null && shortest.validity.inMinutes <= 10) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.timer_outlined, size: 16, color: Colors.amber),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    t.maker.amountForm.bank.shortValidityWarning(
                      minutes: shortest.validity.inMinutes,
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.amber.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAtmAmountPresets(Translations t) {
    // Only show presets within the selected coordinator's amount range.
    final rate = _rate;
    final info = _selectedCoordinatorInfo;
    double? minFiat;
    double? maxFiat;
    if (rate != null && info != null) {
      minFiat = (info.minAmountSats / 100000000.0) * rate;
      maxFiat = (info.maxAmountSats / 100000000.0) * rate;
    }
    final presetSource =
        _instrument?.presetsFor(_selectedBank) ?? const <int>[];
    final presets = presetSource
        .where(
          (amt) =>
              (maxFiat == null || amt <= maxFiat) &&
              (minFiat == null || amt >= minFiat),
        )
        .toList(growable: false);
    final current = _fiatController.text.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (final amt in presets)
            _amountPresetChip(
              label: '$amt ${_method.currencySymbol}',
              selected: current == '$amt',
              // The controller listener recalculates and rebuilds.
              onTap: () => _fiatController.text = '$amt',
            ),
          _amountPresetChip(
            label: t.maker.amountForm.labels.customAmount,
            selected: false,
            icon: Icons.tune,
            onTap: () {
              setState(() => _customAmountMode = true);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _amountFocusNode.requestFocus();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _amountPresetChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? Colors.red : Colors.grey.shade300,
            width: selected ? 1.6 : 1,
          ),
          color: selected ? const Color(0xFFFFF2F6) : Colors.white,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.red : Colors.grey[700],
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 18,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? Colors.red : Colors.grey[800],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryIconWidget(
    OfferCategory category,
    double size,
    Color color, {
    bool grayscale = false,
  }) {
    final asset = _categoryAsset(category);
    if (asset != null) {
      final image = Image.asset(asset, width: size, height: size);
      if (!grayscale) return image;
      // Desaturate the PNG logo for disabled categories (color is ignored by
      // Image.asset, so apply a luminance grayscale matrix instead).
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0, //
          0, 0, 0, 1, 0, //
        ]),
        child: image,
      );
    }
    return Icon(_categoryIcon(category), size: size, color: color);
  }

  String _categoryWarningTitle(BuildContext context, OfferCategory category) {
    final t = Translations.of(context);
    switch (category) {
      case OfferCategory.atm:
        return t.maker.amountForm.category.options.atmCashout;
      case OfferCategory.online:
        return t.maker.amountForm.category.options.onlineService;
      case OfferCategory.shop:
        return t.maker.amountForm.category.options.physicalShop;
    }
  }

  void _showCategoryInfoDialog(OfferCategory category) {
    final t = Translations.of(context);
    final title = _categoryWarningTitle(context, category);

    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          Widget? content;

          if (category == OfferCategory.shop) {
            content = Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Colors.blue, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.maker.amountForm.category.physicalShopHint(
                        code: _method.localizedCodeLabel,
                        app: _method.brandName,
                      ),
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            );
          } else if (category == OfferCategory.atm) {
            content = Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: Colors.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.maker.amountForm.category.atmHint,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            );
          } else if (category == OfferCategory.online) {
            final warningColor = Colors.amber[700]!;
            content = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: warningColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: warningColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: warningColor,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t.maker.amountForm.category.ecommerceWarningBody(
                            code: _method.localizedCodeLabel,
                          ),
                          style: const TextStyle(fontSize: 13, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _ecommerceRiskAccepted,
                      activeColor: Colors.red,
                      visualDensity: VisualDensity.compact,
                      onChanged: (value) {
                        final v = value ?? false;
                        setState(() {
                          _ecommerceRiskAccepted = v;
                        });
                        setDialogState(() {});
                        _saveEcommerceRiskAccepted(v);
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          final v = !_ecommerceRiskAccepted;
                          setState(() {
                            _ecommerceRiskAccepted = v;
                          });
                          setDialogState(() {});
                          _saveEcommerceRiskAccepted(v);
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            t.maker.amountForm.category.ecommerceConfirmation,
                            style: const TextStyle(fontSize: 13, height: 1.4),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }

          return AlertDialog(
            title: Text(title),
            content: content,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t.common.buttons.close),
              ),
            ],
          );
        },
      ),
    );
  }

  // Offer categories are always available; selectable categories are limited
  // only by the chosen payment method's supportedCategories.
  bool _supportsOfferCategory(String? version) => true;

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(isLoadingProvider);
    final globalErrorMessage = ref.watch(errorProvider);
    final publicKeyAsyncValue = ref.watch(publicKeyProvider);
    final coordinatorsAsync = ref.watch(enabledCoordinatorsProvider);
    _syncSelectedCoordinatorInfo(coordinatorsAsync);
    final t = Translations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final supportsCategory = _supportsOfferCategory(
      _selectedCoordinatorInfo?.version,
    );

    // Auto-select coordinator when they become available (only once).
    // Gate on !_isLoadingInitialData so this never fires before
    // _loadInitialData has applied the preferred-coordinator preference;
    // otherwise it races and picks candidates.first instead of the preferred.
    if (coordinatorsAsync is AsyncData<List<CoordinatorRecord>> &&
        !_isLoadingInitialData &&
        !_hasTriedAutoSelect &&
        _selectedCoordinatorPubkey == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedCoordinatorPubkey == null) {
          _hasTriedAutoSelect = true;
          _autoSelectCoordinator();
        }
      });
    }

    if (_isLoadingInitialData) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_coordinatorInfoError != null) {
      return Center(child: Text(_coordinatorInfoError!));
    }

    return GestureDetector(
      onTap: () {
        // Dismiss keyboard when tapping outside of text field
        FocusScope.of(context).unfocus();
      },
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Progress indicator
              const MakerProgressIndicator(),

              if (globalErrorMessage != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: Text(
                    globalErrorMessage,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],

              if (supportsCategory) ...[
                const SizedBox(height: 12),
                Row(
                  children: OfferCategory.values
                      .map((category) {
                        // Categories not served by the active payment method
                        // (e.g. MB WAY supports ATM only) are shown but disabled.
                        final isSupported = _method.supportedCategories
                            .contains(category);
                        final selected =
                            isSupported && _selectedCategory == category;
                        final Color accent = !isSupported
                            ? (isDark
                                  ? colors.onSurfaceVariant
                                  : Colors.grey.shade400)
                            : selected
                            ? Colors.red
                            : (isDark
                                  ? colors.onSurfaceVariant
                                  : Colors.grey[700]!);
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: category != OfferCategory.values.last
                                  ? 8
                                  : 0,
                            ),
                            // Empty message for supported tiles: the InkWell
                            // consumes the tap so the tooltip never fires. For
                            // disabled tiles the InkWell is inert, so a tap
                            // falls through and shows the explanation.
                            child: Tooltip(
                              message: isSupported
                                  ? ''
                                  : t.maker.amountForm.category
                                        .unsupportedForSystem(
                                          system: _method.label,
                                        ),
                              triggerMode: TooltipTriggerMode.tap,
                              child: Opacity(
                                opacity: isSupported ? 1.0 : 0.5,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: isSupported && !isLoading
                                      ? () {
                                          setState(() {
                                            if (_selectedCategory != category &&
                                                _usesMakerProvidedCodeFlow) {
                                              _makerCodeController.clear();
                                              _fiatController.clear();
                                              _showMakerProvidedEntryForm =
                                                  false;
                                            }
                                            _selectedCategory = category;
                                            // ATM defaults to preset amounts.
                                            _customAmountMode = false;
                                            if (category !=
                                                OfferCategory.online) {
                                              _ecommerceRiskAccepted = false;
                                            }
                                          });
                                          // Category-specific validation (ATM
                                          // denominations and bank limits) must
                                          // be recalculated after switching.
                                          _validateAndRecalculate();
                                        }
                                      : null,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 120),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: selected
                                            ? Colors.red
                                            : isDark
                                            ? colors.outlineVariant
                                            : Colors.grey.shade300,
                                        width: selected ? 1.6 : 1,
                                      ),
                                      color: !isSupported
                                          ? (isDark
                                                ? colors.surfaceContainerLow
                                                : Colors.grey.shade100)
                                          : selected
                                          ? (isDark
                                                ? Color.alphaBlend(
                                                    Colors.red.withValues(
                                                      alpha: 0.14,
                                                    ),
                                                    colors.surfaceContainerHigh,
                                                  )
                                                : const Color(0xFFFFF2F6))
                                          : (isDark
                                                ? colors.surfaceContainerHigh
                                                : Colors.white),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          _categoryIconWidget(
                                            category,
                                            28,
                                            accent,
                                            grayscale: !isSupported,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _categoryShortLabel(category, t),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: selected
                                                  ? FontWeight.w600
                                                  : FontWeight.w400,
                                              color: accent,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      })
                      .toList(growable: false),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GestureDetector(
                        onTap: _showAllCategoriesInfoDialog,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              t.maker.amountForm.category.whyThisIsNeeded,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[500],
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              Icons.info_outline,
                              size: 13,
                              color: Colors.grey[500],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_selectedCategory == OfferCategory.online) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Checkbox(
                            value: _ecommerceRiskAccepted,
                            activeColor: Colors.red,
                            visualDensity: const VisualDensity(
                              horizontal: -4,
                              vertical: -4,
                            ),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (value) {
                              final v = value ?? false;
                              setState(() {
                                _ecommerceRiskAccepted = v;
                              });
                              _saveEcommerceRiskAccepted(v);
                            },
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  _showCategoryInfoDialog(OfferCategory.online),
                              child: Text(
                                t
                                    .maker
                                    .amountForm
                                    .category
                                    .ecommerceConfirmation,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                            visualDensity: const VisualDensity(
                              horizontal: -4,
                              vertical: -4,
                            ),
                            icon: const Icon(
                              Icons.info_outline,
                              color: Colors.amber,
                              size: 18,
                            ),
                            onPressed: () =>
                                _showCategoryInfoDialog(OfferCategory.online),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                // if (_showCategoryOnboarding)
                //   Padding(
                //     padding: const EdgeInsets.only(top: 10),
                //     child: _buildCategoryOnboardingCard(t),
                //   ),
                const SizedBox(height: 4),
              ],
              // Bank picker for bank-scoped markets (SK ATM). The maker chooses
              // the bank whose ATM they can reach; it is fixed for the offer.
              if (_needsBank) _buildBankPicker(t),
              if (_usesMakerProvidedCodeFlow && !_makerProvidedFieldsVisible)
                _buildMakerProvidedScanCard()
              // Amount entry: ATM presets (default) or the traditional input.
              else if (_selectedCategory == OfferCategory.atm &&
                  !_customAmountMode)
                _buildAtmAmountPresets(t)
              else
                // Large amount input field
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 22.0,
                    horizontal: 20,
                  ),
                  decoration: isDark
                      ? BoxDecoration(
                          color: colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                        )
                      : null,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: TextField(
                          focusNode: _amountFocusNode,
                          controller: _fiatController,
                          readOnly: _usesShopQr,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: false,
                          ),
                          style: const TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.w400,
                            height: 1.2,
                          ),
                          decoration: InputDecoration(
                            filled: false,
                            hintText: t.maker.amountForm.labels.enterAmount,
                            hintStyle: TextStyle(
                              fontSize: 36,
                              color: colors.onSurfaceVariant.withValues(
                                alpha: 0.72,
                              ),
                              fontWeight: FontWeight.w300,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            errorText: null, // Error shown below
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _method.currencySymbol,
                        style: TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w400,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              if (_usesMakerProvidedCodeFlow && _makerProvidedFieldsVisible)
                _buildMakerProvidedCodeField(),
              if (_usesShopQr &&
                  _selectedCoordinatorInfo?.supportsTwintShopQr != true)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t.twint.shop.coordinatorUnsupported),
                ),
              if (_amountErrorText != null) ...[
                Text(
                  _amountErrorText!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Details section
              Container(
                padding: const EdgeInsets.only(left: 10.0, right: 10.0),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    // Coordinator row - clickable to select/change coordinator
                    GestureDetector(
                      onTap: () async {
                        if (_selectedCoordinatorInfo == null) {
                          final registry = await ref.read(
                            coordinatorRegistryProvider.future,
                          );
                          unawaited(registry.discover());
                        }
                        if (!mounted) return;
                        _showCoordinatorPicker(this.context);
                      },
                      child: _buildDetailRow(
                        t.maker.amountForm.labels.coordinator,
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Dropdown indicator before the logo (opens the
                            // chooser via the row's GestureDetector). Points
                            // right when closed, down while the chooser is open.
                            Icon(
                              _coordinatorPickerOpen
                                  ? Icons.arrow_drop_down_sharp
                                  : Icons.arrow_right_sharp,
                              size: 32,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 2),
                            if (_selectedCoordinatorInfo != null) ...[
                              _buildSelectedCoordinatorLogo(),
                              const SizedBox(width: 8),
                              Text(
                                _selectedCoordinatorName(),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                              const SizedBox(width: 18),
                              // Right arrow → coordinator detail view. Own tap
                              // handler so it doesn't open the chooser.
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  final pk = _selectedCoordinatorPubkey;
                                  if (pk != null) {
                                    openCoordinatorDetails(context, pk);
                                  }
                                },
                                child: Transform.translate(
                                  offset: const Offset(4, 0),
                                  child: const Padding(
                                    padding: EdgeInsets.only(
                                      left: 2,
                                      top: 4,
                                      bottom: 4,
                                    ),
                                    child: Icon(
                                      Icons.arrow_forward_ios,
                                      size: 20,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                            ] else
                              Text(
                                t.maker.amountForm.labels.tapToSelect,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    // Exchange Rate row
                    _buildDetailRow(
                      t.maker.amountForm.labels.exchangeRate,
                      Text(
                        _rate != null
                            ? '${_formatNumber(_rate!.round())} ${_method.currency} / BTC'
                            : '-',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      infoIcon: Icons.info_outline,
                      onInfoTap: () => _showExchangeRateSourcesDialog(context),
                    ),

                    // Fee row
                    if (_selectedCoordinatorInfo == null ||
                        _selectedCoordinatorInfo!.makerFee != 0)
                      _buildDetailRow(
                        t.maker.amountForm.labels.fee,
                        Text(
                          (_selectedCoordinatorInfo != null &&
                                  _satsEquivalent != null)
                              ? _formatBitcoinAmount(
                                  _satsEquivalent! *
                                      _selectedCoordinatorInfo!.makerFee /
                                      100,
                                  approximate: true,
                                )
                              : '-',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        infoIcon: Icons.info_outline,
                        onInfoTap: () {
                          if (_selectedCoordinatorInfo != null) {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(t.maker.amountForm.labels.fee),
                                content: Text(
                                  t.maker.amountForm.tooltips.feeInfo(
                                    feePercent: _selectedCoordinatorInfo!
                                        .makerFee
                                        .toString(),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    child: Text(t.common.buttons.close),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
                      ),

                    // Premium/discount row + slider (only when coordinator
                    // allows either)
                    if (_premiumEnabled &&
                        _selectedCoordinatorInfo != null &&
                        _premiumRange.isOffered) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: _showPremiumInfoDialog,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _premiumPercent < 0
                                        ? t.maker.amountForm.labels.discount
                                        : t.maker.amountForm.labels.premium,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w400,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.info_outline,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: _premiumAccent,
                                  thumbColor: _premiumAccent,
                                  overlayColor: _premiumAccent.withValues(
                                    alpha: 0.2,
                                  ),
                                  trackHeight: 2,
                                  overlayShape: SliderComponentShape.noOverlay,
                                ),
                                // Constrain height so the row matches the
                                // other detail rows (overlay disabled above).
                                child: SizedBox(
                                  height: 28,
                                  child: Slider(
                                    value: _premiumRange.clamp(_premiumPercent),
                                    min: _premiumRange.min,
                                    max: _premiumRange.max,
                                    divisions:
                                        ((_premiumRange.max -
                                                    _premiumRange.min) /
                                                0.5)
                                            .round()
                                            .clamp(1, 1000),
                                    label:
                                        '${formatSignedPremium(_premiumPercent)}%',
                                    onChanged: (value) {
                                      setState(() {
                                        // Snap to 0.5 steps.
                                        _premiumPercent = _premiumRange.clamp(
                                          (value * 2).round() / 2,
                                        );
                                        _userAdjustedPremium = true;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              '${formatSignedPremium(_premiumPercent)}%',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: premiumAccentColor(_premiumPercent),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const Divider(height: 16),

                    // Satoshis to pay row
                    _selectedCoordinatorInfo != null
                        ? _buildDetailRow(
                            t.maker.amountForm.labels.satoshisToPay,
                            Text(
                              _satsEquivalent != null
                                  ? _formatBitcoinAmount(
                                      _satsEquivalent! *
                                              (1 - _premiumPercent / 100) +
                                          (_satsEquivalent! *
                                              _selectedCoordinatorInfo!
                                                  .makerFee /
                                              100),
                                      approximate: true,
                                    )
                                  : '-',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            infoIcon: Icons.info_outline,
                            onInfoTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: Text(
                                    t.maker.amountForm.labels.satoshisToPay,
                                  ),
                                  content: Text(
                                    t.maker.amountForm.tooltips.payInfo,
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                      child: Text(t.common.buttons.close),
                                    ),
                                  ],
                                ),
                              );
                            },
                          )
                        : Container(),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Terms of Usage checkbox
              if (_selectedCoordinatorInfo?.termsOfUsageNaddr != null)
                Row(
                  children: [
                    Checkbox(
                      value: _termsAccepted,
                      activeColor: Colors.red,
                      fillColor: WidgetStateProperty.resolveWith<Color?>((
                        Set<WidgetState> states,
                      ) {
                        if (states.contains(WidgetState.selected)) {
                          return Colors.red;
                        }
                        return null;
                      }),
                      checkColor: Colors.white,
                      onChanged: (bool? value) async {
                        if (value != null &&
                            _selectedCoordinatorPubkey != null) {
                          final prefs = await SharedPreferences.getInstance();
                          final key =
                              'terms_accepted_$_selectedCoordinatorPubkey';
                          await prefs.setBool(key, value);
                          setState(() {
                            _termsAccepted = value;
                          });
                        }
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          if (_selectedCoordinatorPubkey != null) {
                            final prefs = await SharedPreferences.getInstance();
                            final key =
                                'terms_accepted_$_selectedCoordinatorPubkey';
                            final newValue = !_termsAccepted;
                            await prefs.setBool(key, newValue);
                            setState(() {
                              _termsAccepted = newValue;
                            });
                          }
                        },
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.normal,
                            ),
                            children: [
                              TextSpan(
                                text: t.coordinator.selector.termsAccept,
                              ),
                              const TextSpan(text: ' '),
                              TextSpan(
                                text: t.coordinator.selector.termsOfUsage,
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurface,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = () async {
                                    final url =
                                        'https://njump.to/${_selectedCoordinatorInfo!.termsOfUsageNaddr}';
                                    await launchUrl(
                                      Uri.parse(url),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              const SizedBox(height: 24),

              // Generate Invoice button with gradient
              _buildGradientButton(
                onPressed:
                    _selectedCoordinatorPubkey == null ||
                        (supportsCategory && _selectedCategory == null) ||
                        isLoading ||
                        _isLoadingInitialData ||
                        publicKeyAsyncValue.isLoading ||
                        _amountErrorText != null ||
                        _fiatController.text.isEmpty ||
                        (_usesShopQr &&
                            _selectedCoordinatorInfo?.supportsTwintShopQr !=
                                true) ||
                        (_method.makerProvidesCodeAtOfferCreation &&
                            !_validMakerCode) ||
                        _rate == null ||
                        (_selectedCategory == OfferCategory.online &&
                            !_ecommerceRiskAccepted) ||
                        (_selectedCoordinatorInfo?.termsOfUsageNaddr != null &&
                            !_termsAccepted)
                    ? null
                    : () {
                        _initiateOffer();
                      },
                child: isLoading
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      )
                    : Text(
                        t.maker.amountForm.actions.generateInvoice,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Premium range of the selected coordinator (market price only if none).
  PremiumRange get _premiumRange =>
      _selectedCoordinatorInfo?.premiumRange ?? PremiumRange.none;

  /// Slider accent: pink for a premium, green for a discount.
  Color get _premiumAccent =>
      premiumAccentColor(_premiumPercent, neutral: kPremiumColor);

  void _showPremiumInfoDialog() {
    showPremiumInfoDialog(context, premiumPercent: _premiumPercent);
  }

  /// Formats a number with spaces as thousand separators
  String _formatNumber(int number) {
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final formatter = NumberFormat.decimalPattern(localeTag);
    return formatter.format(number);
  }

  String _formatBitcoinAmount(double amount, {bool approximate = false}) {
    final prefix = approximate ? '≈' : '';
    final formatted = _formatNumber(amount.round());
    switch (_bitcoinDisplayUnit) {
      case BitcoinDisplayUnit.sats:
        return '$prefix$formatted sats';
      case BitcoinDisplayUnit.bitcoin:
        return '$prefix₿$formatted';
    }
  }
}
