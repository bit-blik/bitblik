import 'dart:async'; // For StreamSubscription, Timer
import 'dart:convert'; // For jsonDecode
import 'dart:io'; // For File operations
import 'dart:math'; // For random preimage
import 'dart:typed_data'; // For Uint8List

import 'package:yaml/yaml.dart';
import 'package:clock/clock.dart'; // Added for Clock
import 'package:crypto/crypto.dart'; // For SHA256
import 'package:dotenv/dotenv.dart';
import 'package:http/http.dart' as http; // For exchange-rate HTTP requests
import 'package:matrix/matrix.dart' as matrix; // Import Matrix SDK
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as path;
import 'package:process_run/process_run.dart';
import 'package:bolt11_decoder/bolt11_decoder.dart';
import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import 'package:bitblik_core/core.dart';
import 'database_service.dart';
import 'ldk_server_service.dart';
import 'lnd_service.dart';
import 'nwc_service.dart';
import 'hold_invoice_policy.dart';
import 'payment_service.dart';
import 'relay_reachability.dart';
import '../models/cancel_invoice_result.dart';
import '../models/invoice_details.dart';
import '../models/invoice_status.dart';
import '../models/invoice_update.dart';
import '../models/pay_invoice_result.dart';
import '../models/pay_offer_result.dart';
import '../models/payment_status.dart';
import '../models/outgoing_payment_attempt.dart';
import '../models/pending_offer_intent.dart';
import '../models/rpc_exception.dart';
import '../models/stored_setting.dart';
import '../models/taker_bond.dart';
import '../models/taker_trust.dart';
import '../models/offer_initiation_receipt.dart';
import 'payment_diagnostics.dart';
import 'nostr_service.dart';
import 'telegram_service.dart';
import 'telegram_offer_cleanup.dart';
import '../environment.dart';
import '../flow/flow_loader.dart';
import '../logging/app_logger.dart';

// The YAML-driven offer flow shares this library's privates so it can reach the
// coordinator's common services without widening its public API.
part 'coordinator_flow_generic.dart';
part 'coordinator_hold_guard.dart';
part 'coordinator_taker_bond.dart';
// Flow action implementations (one file per yml action keyword).
part 'actions/all_actions.dart';
part 'actions/common/accept_taker_invoice.dart';
part 'actions/common/accept_taker_payout.dart';
part 'actions/common/assert_assigned_taker.dart';
part 'actions/common/assert_hold_live.dart';
part 'actions/common/cancel_hold_invoice.dart';
part 'actions/common/cancel_reservation.dart';
part 'actions/common/clear_taker_fields.dart';
part 'actions/common/limit_code_attempts.dart';
part 'actions/common/record_manual_refund.dart';
part 'actions/common/refund_maker.dart';
part 'actions/common/reject_reused_code.dart';
part 'actions/common/require_maker_refund_invoice.dart';
part 'actions/common/require_maker_refund_payout.dart';
part 'actions/common/require_secured_hold.dart';
part 'actions/common/resolve_taker_invoice.dart';
part 'actions/common/resolve_taker_payout.dart';
part 'actions/common/reserve_taker.dart';
part 'actions/common/send_offer_notifications.dart';
part 'actions/common/send_payment.dart';
part 'actions/common/settle_offer_funds.dart';
part 'actions/common/stamp_code_received_at.dart';
part 'actions/common/stamp_maker_confirmed_at.dart';
part 'actions/common/stamp_reserved_at.dart';
part 'actions/common/stamp_taker_charged_at.dart';
part 'actions/common/update_taker_invoice.dart';
part 'actions/common/update_maker_refund_invoice.dart';
part 'actions/common/update_taker_payout.dart';
part 'actions/common/validate_code.dart';
part 'actions/twint/notify_maker_of_charge.dart';
part 'actions/twint/send_twint_code_to_taker.dart';
part 'actions/twint/set_new_code.dart';

// Taker payment fee limit as a fraction of taker fees (0.2 = 20%)
const double kTakerFeeLimitFactor = 0.2;
const int kMinimumTakerRoutingFeeSats = 10;

class _OutgoingPaymentResult {
  final PaymentStatus status;
  final String? paymentId;
  final String? preimage;
  final String? payerProof;
  final String? error;
  final int feeSat;
  final OutgoingPaymentAttempt? attempt;

  const _OutgoingPaymentResult({
    required this.status,
    this.paymentId,
    this.preimage,
    this.payerProof,
    this.error,
    this.feeSat = 0,
    this.attempt,
  });

  bool get isSuccess => status == PaymentStatus.SUCCEEDED;
}

/// Obtains a payment backend: a connected service plus the type name to report
/// ("lnd" / "nwc" / "ldk-server"), or `(null, "none")` when the configured backend could not
/// be reached. Throwing means the coordinator is misconfigured, which is fatal
/// at startup; returning `(null, "none")` means "down right now", which is not.
typedef PaymentBackendConnector
    = Future<({PaymentService? backend, String type})> Function();

class PaymentBackendCandidate {
  final String type;
  final Future<PaymentService> Function() connect;

  const PaymentBackendCandidate({required this.type, required this.connect});
}

Future<({PaymentService? backend, String type})>
    connectPaymentBackendCandidates(
        List<PaymentBackendCandidate> candidates) async {
  if (candidates.isEmpty) {
    throw Exception(
        'CRITICAL: No payment backend configured. Hold invoice functionality will be disabled.');
  }
  for (final candidate in candidates) {
    AppLogger.info('Initializing ${candidate.type} payment backend...');
    try {
      final backend = await candidate.connect();
      AppLogger.info('${candidate.type} payment backend connected.');
      return (backend: backend, type: candidate.type);
    } catch (error) {
      AppLogger.warning(
          '${candidate.type} payment backend failed; trying next.',
          error: error);
    }
  }
  return (backend: null, type: 'none');
}

/// Reads the maker premium range from the `MIN_PREMIUM` / `MAX_PREMIUM`
/// settings (percent). Unset means `0`, so an unconfigured coordinator allows
/// neither a premium nor a discount. A negative `MIN_PREMIUM` allows a
/// discount; it must stay above -100 and not exceed `MAX_PREMIUM`. Invalid
/// values are reported through [onInvalid] and replaced by market price
/// (see [PremiumRange.sanitized]), so a typo can never widen the range.
PremiumRange parsePremiumRangeConfig({
  String? minPremium,
  String? maxPremium,
  void Function(String message)? onInvalid,
}) {
  double parse(String name, String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return 0;
    final value = double.tryParse(trimmed);
    if (value == null || !value.isFinite || value <= -100 || value >= 100) {
      onInvalid?.call('$name="$raw" is not a percentage between -100 and 100 '
          '(exclusive); using 0.');
      return 0;
    }
    return value;
  }

  var min = parse('MIN_PREMIUM', minPremium);
  final max = parse('MAX_PREMIUM', maxPremium);
  const cap = PremiumRange.maxDiscountPercent;
  if (min < -cap) {
    final capText = cap.toStringAsFixed(0);
    onInvalid?.call('MIN_PREMIUM=$min is a deeper discount than the '
        '$capText% cap; using MIN_PREMIUM=-$capText.');
    min = -cap;
  }
  final range = PremiumRange.sanitized(min: min, max: max);
  if (range.min != min || range.max != max) {
    onInvalid?.call('MIN_PREMIUM ($min) is above MAX_PREMIUM ($max); using '
        'MIN_PREMIUM=${range.min}, MAX_PREMIUM=${range.max}.');
  }
  return range;
}

class CoordinatorService {
  final DatabaseService _dbService;
  PaymentService? _paymentBackend; // Unified payment backend
  String _paymentBackendType =
      "none"; // To track active backend: "lnd", "nwc", "ldk-server", or "none"

  /// Active backend type; "none" while no backend is connected.
  String get paymentBackendType => _paymentBackendType;

  late final PaymentBackendConnector _connectPaymentBackend;

  // A backend that is unreachable at startup is retried, instead of leaving the
  // coordinator permanently unable to create hold invoices.
  static const _backendRetryFirstDelay = Duration(seconds: 15);
  static const _backendRetryMaxDelay = Duration(minutes: 5);
  Timer? _backendRetryTimer;
  Duration _backendRetryDelay = _backendRetryFirstDelay;

  final Clock _clock; // Added for testable time
  final RelayReachability _relayReachability;
  final http.Client _httpClient; // Added for testable HTTP calls
  late DotEnv _env;
  NostrService? _nostrService; // Nostr service for publishing events
  final String? _coordinatorPubkeyForTest;

  matrix.Client? _matrixClient; // Matrix client instance
  TelegramService? _telegramService; // Telegram service for notifications
  TelegramOfferCleanup? _telegramCleanup;

  late final String _matrixHomeserver;
  late final String _matrixUser;
  late final String _matrixClientName;
  late final String _matrixPassword;
  late final String _matrixRoomId;

  // Coordinator Info
  late final String _coordinatorName;
  late final String _coordinatorIconUrl;
  late final String _termsOfUsageNaddr;

  /// Community/notification channel links advertised in get_info, keyed by
  /// messenger id. Set from `<MESSENGER>_CHANNEL_LINK` env vars.
  late final Map<String, String> _channelLinks;

  /// Bank-scoped channel links advertised in get_info, `bankId → (messenger →
  /// url)`. Set from `<MESSENGER>_CHANNEL_LINK_<BANKID>` env vars (e.g.
  /// `TELEGRAM_CHANNEL_LINK_TATRABANKA`). Lets takers subscribe only to the
  /// banks they hold; falls back to [_channelLinks] client-side.
  late final Map<String, Map<String, String>> _bankChannelLinks;

  /// Per-bank notification targets, `bankId → [targets]`, set from
  /// `<CHANNEL>_<BANKID>` env vars (e.g. `TELEGRAM_CHAT_ID_TATRABANKA`,
  /// `MATRIX_ROOM_SLSP`, `SIMPLEX_GROUP_VUB`, `SIGNAL_GROUP_ID_VUB`). A new-offer
  /// notification for a bank-scoped offer is sent to the general channel AND the
  /// offer bank's channel (both only if configured).
  late final Map<String, List<String>> _telegramChatIdsByBank;
  late final Map<String, List<String>> _matrixRoomsByBank;
  late final Map<String, List<String>> _simplexGroupsByBank;
  late final Map<String, List<String>> _signalGroupsByBank;

  /// The general (non-bank) Telegram chat ids, so per-offer sends can union them
  /// with the offer bank's chat ids.
  late final List<String> _telegramGeneralChatIds;

  /// Read `<baseKey>_<BANKID>` env for each served bank into `bankId →
  /// [comma-split values]`, dropping banks with no configured value.
  Map<String, List<String>> _perBankEnvTargets(String baseKey) {
    final out = <String, List<String>>{};
    for (final bankId in servedBanks) {
      final raw = _env['${baseKey}_${bankId.toUpperCase()}'];
      final vals = (raw?.split(',') ?? const <String>[])
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (vals.isNotEmpty) out[bankId] = vals;
    }
    return out;
  }

  // Offer amount limits
  late final int _minAmountSats;
  late final int _maxAmountSats;

  // Maker premium range (%). max > 0 allows a premium above market price;
  // min < 0 allows a discount below it. Both 0 = feature disabled.
  late final PremiumRange _premiumRange;

  // The single payment method this coordinator serves (BLIK, MB WAY, ...).
  // Drives the code-confirmation window and the default currency.
  late final PaymentSystem _paymentSystem;

  /// The payment system this coordinator serves. Used by [NostrService] to tag
  /// published offers with the matching `y` (platform) and `pm` values so each
  /// market's clients filter to their own offers.
  PaymentSystem get paymentSystem => _paymentSystem;

  /// The bank ids this coordinator serves within a bank-scoped market. Empty
  /// means it serves every bank the market's instrument defines. Set from the
  /// `BANKS` env (comma list), validated against the instrument's bank list.
  late final List<String> _servedBanks;

  /// The instrument driving offers of [category], falling back to the market's
  /// primary (first) instrument when the category is null or unmapped. The
  /// fallback preserves pre-split behavior for legacy/older clients that omit a
  /// category on markets with a single effective instrument (BLIK, MB WAY) or
  /// TWINT — the old market-level scalars always resolved to that instrument
  /// regardless of category.
  InstrumentSpec _instrumentForCategory(OfferCategory? category) =>
      _paymentSystem.instrumentFor(category) ??
      _paymentSystem.instruments.values.first;

  /// The market's primary instrument — drives deployment-level flow config
  /// (engine mode, flowId). Current markets have one flow across their
  /// categories; a market with per-category flows would need the FlowRegistry
  /// (deferred to the QR phase).
  InstrumentSpec get _primaryInstrument =>
      _paymentSystem.instruments.values.first;

  /// Whether [offer]'s instrument has the maker supply the payment code upfront
  /// (TWINT). Public so the RPC layer can gate code reveal without reaching for
  /// deprecated market-level scalars.
  bool offerUsesMakerProvidedCode(Offer offer) =>
      _instrumentForCategory(offer.category).makerProvidesCode;

  /// Bank ids this coordinator will accept on new offers: the configured
  /// [_servedBanks] subset, or all of the market ATM instrument's banks when
  /// unset. Empty for bank-agnostic markets.
  List<String> get servedBanks {
    if (_servedBanks.isNotEmpty) return _servedBanks;
    return [
      for (final b in _instrumentForCategory(OfferCategory.atm).banks) b.id
    ];
  }

  /// Flow timeout parameters this coordinator can resolve (yaml `after: $name`).
  static const Set<String> _knownFlowDurationParams = {
    'code_validity',
    'taker_charged_auto_confirm',
  };

  /// Resolve a timeout edge's duration for [offer]: a fixed `after:` int, or a
  /// `$param` resolved per offer. `code_validity` comes from the offer's bank;
  /// `taker_charged_auto_confirm` comes from coordinator configuration. Null
  /// when the edge has neither (no timer) or an unknown param.
  int? _resolveTimeoutSeconds(Offer offer, FlowTransition t) {
    if (t.durationSeconds != null) return t.durationSeconds;
    final param = t.durationParam;
    if (param == null) return null;
    switch (param) {
      case 'code_validity':
        return _codeValidityForOffer(offer).inSeconds;
      case 'taker_charged_auto_confirm':
        return _takerChargedAutoConfirmTimeoutSeconds;
      default:
        AppLogger.warning(
            'FLOW ENGINE: unknown timeout param "\$$param" for offer '
            '${offer.id}; no timer armed.');
        return null;
    }
  }

  /// The code-validity window for [offer] — its bank's override, else the
  /// instrument default. Drives the `$code_validity` flow timeouts so Tatra /
  /// SLSP / VÚB get 20 / 15 / 10 minutes from one flow.
  Duration _codeValidityForOffer(Offer offer) {
    final instrument = _instrumentForCategory(offer.category);
    return instrument.validityFor(instrument.bankById(offer.bankId));
  }

  /// Validate the maker-chosen banks for a new offer in [category]: the
  /// single [bank] older clients send, or the [banks] list of a multi-bank
  /// offer (whose first entry is the maker's first choice; [bank], when also
  /// sent, must be in it and is moved to the front). Returns the deduplicated
  /// ids to store — empty for bank-agnostic instruments. Throws when a
  /// bank-scoped instrument gets no bank, or any bank is unknown or unserved.
  List<String> _resolveOfferBanks(
    String? bank,
    List<String>? banks,
    OfferCategory? category,
  ) {
    final instrument = _instrumentForCategory(category);
    if (!instrument.hasBanks) return const [];
    final primary = bank?.trim();
    final ids = <String>[
      if (primary != null && primary.isNotEmpty) primary,
    ];
    for (final raw in banks ?? const <String>[]) {
      final id = raw.trim();
      if (id.isNotEmpty && !ids.contains(id)) ids.add(id);
    }
    if (ids.isEmpty) {
      throw Exception(
          'A bank is required for ${_paymentSystem.id} offers (one of: '
          '${servedBanks.join(', ')}).');
    }
    if (primary != null &&
        primary.isNotEmpty &&
        banks != null &&
        banks.isNotEmpty &&
        !banks.map((b) => b.trim()).contains(primary)) {
      throw Exception('Bank "$primary" is not among the offer\'s banks '
          '(${banks.join(', ')}).');
    }
    for (final id in ids) {
      if (instrument.bankById(id) == null) {
        throw Exception('Unknown bank "$id" for ${_paymentSystem.id}.');
      }
      if (!servedBanks.contains(id)) {
        throw Exception('This coordinator does not serve bank "$id" '
            '(served: ${servedBanks.join(', ')}).');
      }
    }
    return ids;
  }

  /// State-machine engine loaded from the active method's bundled flow
  /// definition. It is required: every coordinator operates through the
  /// generic YAML flow executor.
  late final FlowEngine _flowEngine;

  // Test-only engine override for exercising deep startup validation against
  // deliberately malformed definitions.
  final FlowEngine? _flowEngineOverride;

  // Test-only override for the payment method id, bypassing `.env`.
  final String? _paymentSystemIdOverride;

  // Supported currencies
  late final List<String> _supportedCurrencies;

  // Reservation timeout configuration
  late final int? _reservationTimeoutSeconds;

  /// Reservation window in seconds. Environment configuration overrides the
  /// flow's fixed YAML timeout; YAML remains the fallback for deployments that
  /// do not configure RESERVATION_SECONDS.
  int get _reservationSeconds {
    return _reservationTimeoutSeconds ??
        _flowEngine.timeoutFor('reserved')?.durationSeconds ??
        33;
  }

  // Funded expire timeout configuration
  late final int _fundedExpireTimeoutSeconds;

  /// Funded-state expiry window in seconds, read from the YAML definition.
  int get fundedExpirySeconds => _fundedExpirySeconds;

  int get _fundedExpirySeconds {
    return _flowEngine.timeoutFor(_flowEngine.initialState)?.durationSeconds ??
        _fundedExpireTimeoutSeconds;
  }

  // taker charged timeout configuration
  late final int _takerChargedAutoConfirmTimeoutSeconds;

  // Advertised evidence-collection policy. It never triggers a payout by
  // itself; the coordinator still makes an explicit ruling.
  late final int _disputeEvidencePeriodSeconds;

  // Exchange rate cache, keyed by uppercase currency code (e.g. PLN, EUR).
  static const Duration _rateCacheTtl = Duration(minutes: 5);
  static const Duration _rateBackgroundRefreshAge = Duration(minutes: 4);
  static const Duration _rateLookupTimeout = Duration(seconds: 5);
  static const Duration _initiateOfferDeadline = Duration(seconds: 20);

  final Map<String, double> _cachedRates = {};
  final Map<String, DateTime> _cachedRateTimes = {};
  final Map<String, Future<void>> _rateRefreshes = {};

  // Build the exchange-rate sources for [currency] (case-insensitive).
  static List<Map<String, String>> _exchangeRateSourcesFor(String currency) {
    final lower = currency.toLowerCase();
    return [
      {
        'name': 'CoinGecko',
        'url':
            'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=$lower',
        'parser': 'coingecko',
      },
      {
        'name': 'Yadio',
        'url': 'https://api.yadio.io/exrates/$lower',
        'parser': 'yadio',
      },
      {
        'name': 'Blockchain.info',
        'url': 'https://blockchain.info/ticker',
        'parser': 'blockchain',
      },
    ];
  }

  // Parser for CoinGecko response
  double? _parseCoinGeckoResponse(String responseBody, String currency) {
    try {
      final data = jsonDecode(responseBody);
      final rate = data['bitcoin']?[currency.toLowerCase()];
      if (rate is num) {
        return rate.toDouble();
      }
    } catch (e) {
      AppLogger.info('Error parsing CoinGecko response: $e');
    }
    return null;
  }

  // Parser for Yadio.io response (BTC price in the requested base currency)
  double? _parseYadioResponse(String responseBody, String currency) {
    try {
      final data = jsonDecode(responseBody);
      final rate = data['BTC'];
      if (rate is num) {
        return rate.toDouble();
      }
    } catch (e) {
      AppLogger.info('Error parsing Yadio response: $e');
    }
    return null;
  }

  // Parser for Blockchain.info response
  double? _parseBlockchainInfoResponse(String responseBody, String currency) {
    try {
      final data = jsonDecode(responseBody);
      final rate = data[currency.toUpperCase()]?['last'];
      if (rate is num) {
        return rate.toDouble();
      }
    } catch (e) {
      AppLogger.info('Error parsing Blockchain.info response: $e');
    }
    return null;
  }

  Future<double> _getRate(String currency) async {
    final cur = currency.toUpperCase();
    final now = _clock.now();
    final cached = _cachedRates[cur];
    final cachedTime = _cachedRateTimes[cur];
    final cacheAge = cachedTime == null ? null : now.difference(cachedTime);
    if (cached != null && cacheAge != null && cacheAge < _rateCacheTtl) {
      if (cacheAge >= _rateBackgroundRefreshAge) {
        _refreshRateInBackground(cur);
      }
      return cached;
    }

    final freshRate = await _fetchAndCacheRate(cur);
    if (freshRate != null) return freshRate;

    if (cached != null) {
      AppLogger.warning(
          'Returning stale BTC/$cur rate because the bounded refresh failed.');
      return cached;
    }
    throw Exception('Failed to fetch BTC/$cur rate from all sources.');
  }

  Future<double?> _fetchAndCacheRate(String currency) async {
    final fetchFutures = <Future<double?>>[];
    for (var source in _exchangeRateSourcesFor(currency)) {
      fetchFutures.add(_fetchRateFromSource(source, currency));
    }

    final List<double?> results = await Future.wait(fetchFutures).timeout(
      _rateLookupTimeout,
      onTimeout: () {
        AppLogger.warning(
            'BTC/$currency rate lookup exceeded ${_rateLookupTimeout.inSeconds}s.');
        return List<double?>.filled(fetchFutures.length, null);
      },
    );
    final List<double> validRates =
        results.where((rate) => rate != null).cast<double>().toList();

    if (validRates.isNotEmpty) {
      final averageRate =
          validRates.reduce((a, b) => a + b) / validRates.length;
      _cachedRates[currency] = averageRate;
      _cachedRateTimes[currency] = _clock.now();
      AppLogger.info(
          'Successfully fetched and averaged BTC/$currency rate: $averageRate from ${validRates.length} sources.');
      return averageRate;
    }
    return null;
  }

  void _refreshRateInBackground(String currency) {
    if (_rateRefreshes.containsKey(currency)) return;

    late final Future<void> refresh;
    refresh = _fetchAndCacheRate(currency).then<void>((rate) {
      if (rate == null) {
        AppLogger.warning(
            'Background BTC/$currency rate refresh failed; keeping cached rate.');
      }
    }).whenComplete(() {
      if (identical(_rateRefreshes[currency], refresh)) {
        _rateRefreshes.remove(currency);
      }
    });
    _rateRefreshes[currency] = refresh;
    unawaited(refresh);
  }

  Future<double?> _fetchRateFromSource(
      Map<String, String> source, String currency) async {
    final url = Uri.parse(source['url']!);
    final parserName = source['parser']!;
    final sourceName = source['name']!;

    try {
      final response = await _httpClient
          .get(url)
          .timeout(_rateLookupTimeout); // Use _httpClient
      if (response.statusCode == 200) {
        double? rate;
        if (parserName == 'coingecko') {
          rate = _parseCoinGeckoResponse(response.body, currency);
        } else if (parserName == 'yadio') {
          rate = _parseYadioResponse(response.body, currency);
        } else if (parserName == 'blockchain') {
          rate = _parseBlockchainInfoResponse(response.body, currency);
        }
        if (rate != null) {
          AppLogger.info('Successfully fetched rate from $sourceName: $rate');
          return rate;
        } else {
          AppLogger.info('Failed to parse response from $sourceName');
          return null;
        }
      } else {
        AppLogger.info(
            'Failed to fetch BTC/$currency rate from $sourceName: ${response.statusCode} ${response.body}');
        return null;
      }
    } catch (e) {
      AppLogger.info('Error fetching BTC/$currency rate from $sourceName: $e');
      return null;
    }
  }

  final Map<String, PendingOfferIntent> _pendingOffers = {};
  final Map<String, StreamSubscription> _invoiceSubscriptions = {};
  final Map<String, Object> _invoiceSubscriptionTokens = {};
  final Map<String, Timer> _pendingOfferTimeouts = {};
  final Map<String, Future<void>> _pendingOfferWork = {};
  final Set<String> _pendingNeedsLookup = {};
  // Intents whose wallet reported no such invoice: next lookup time and the
  // current backoff, so a missing invoice is not queried every sweep.
  final Map<String, ({DateTime next, Duration delay})> _pendingMissing = {};
  static const _pendingMissingFirstDelay = Duration(minutes: 1);
  static const _pendingMissingMaxDelay = Duration(hours: 1);

  /// How long after its expiry a pending intent the wallet has never heard of
  /// is kept. Covers a temporarily wrong or restored wallet answering lookups.
  static const pendingMissingRetention = Duration(hours: 24);
  Timer? _pendingRecoveryTimer;
  Timer? _holdCheckTimer;
  Future<void>? _pendingRecovery;
  String? _pendingRecoveryCursor;
  bool _shuttingDown = false;
  // Per-stage offer timers live in the generic flow. The coordinator keeps
  // only the shared republish timer.
  final Map<String, Timer> _statusRepublishTimers = {};

  // Fee percentages, configurable via environment variables
  late final double _makerFeePercentage;
  late final double _takerFeePercentage;

  /// Deposit, in percent of the offer amount, that a taker without a track
  /// record locks to reserve an offer. 0 disables bonds.
  double get takerBondPercent => _bondPercentOverride ?? _defaultBondPercent;
  late final double _defaultBondPercent;

  /// Null: every taker needs a deposit.
  late final TakerTrust? _takerTrust;

  /// Set by the operator while running; survives restarts.
  double? _bondPercentOverride;
  int _bondPercentRevision = 0;
  static const _bondPercentKey = 'taker_bond_percent';
  late final int? _configuredPendingOfferTimeoutSeconds;
  int get _pendingOfferTimeoutSeconds =>
      _configuredPendingOfferTimeoutSeconds ??
      (_paymentBackendType == 'nwc' ? 2 * 60 * 60 : 26 * 60 * 60);

  /// Lightning chain accepted for payout invoices. BOLT11 uses the same
  /// `lntb` prefix for testnet and signet.
  late final String _lightningNetwork;

  late final _simplexGroup;
  late final _simplexChatExec;
  late final _signalCliExec;
  late final _signalGroupId;
  late final frontendDomain;

  CoordinatorService(this._dbService,
      {PaymentService? paymentServiceForTest,
      Clock? clock,
      http.Client? httpClient,
      NostrService? nostrService,
      RelayReachability? relayReachability,
      TelegramService? telegramServiceForTest,
      String? paymentSystemIdForTest,
      TakerTrust? takerTrustForTest,
      String? coordinatorPubkeyForTest,
      FlowEngine? flowEngineForTest,
      PremiumRange? premiumRangeForTest,
      int? maxAmountSatsForTest,
      PaymentBackendConnector? paymentBackendConnectorForTest})
      : _clock = clock ?? const Clock(),
        _relayReachability = relayReachability ?? RelayReachability(),
        _httpClient = httpClient ?? http.Client(),
        _nostrService = nostrService,
        _coordinatorPubkeyForTest = coordinatorPubkeyForTest,
        _paymentSystemIdOverride = paymentSystemIdForTest,
        _flowEngineOverride = flowEngineForTest {
    _connectPaymentBackend =
        paymentBackendConnectorForTest ?? _connectPaymentBackendFromEnv;
    // Initialize dotenv
    _env = loadEnvironment();

    // Initialize all configuration values
    _matrixHomeserver = _env['MATRIX_HOMESERVER'] ?? 'https://matrix.org';
    _matrixClientName = _env['MATRIX_CLIENT_NAME'] ?? 'BitBlik';
    _matrixUser = _env['MATRIX_USER'] ?? '';
    _matrixPassword = _env['MATRIX_PASSWORD'] ?? '';
    _matrixRoomId = _env['MATRIX_ROOM'] ?? '';

    frontendDomain = _env['FRONTEND_DOMAIN'] ?? 'bitblik.app';

    _simplexGroup = _env['SIMPLEX_GROUP'] ?? 'Bitblik new offers';
    _simplexChatExec = _env['SIMPLEX_CHAT_EXEC'] ?? './simplex-chat';

    _signalCliExec = _env['SIGNAL_CLI_EXEC'] ?? 'signal-cli';
    _signalGroupId = _env['SIGNAL_GROUP_ID'] ?? '';

    _coordinatorName = _env['NAME'] ?? 'BitBlik Coordinator';
    _coordinatorIconUrl =
        _env['ICON_URL'] ?? 'https://bitblik.app/splash/img/dark-2x.png';

    final termsOfUsageEnv = _env['TERMS_OF_USAGE_NADDR'] ?? '';
    _termsOfUsageNaddr = termsOfUsageEnv;

    // Community group/notification links, advertised in get_info. Operators set
    // TELEGRAM_CHANNEL_LINK, MATRIX_CHANNEL_LINK, SIMPLEX_CHANNEL_LINK,
    // SIGNAL_CHANNEL_LINK. Unset = app falls back to its bundled defaults for
    // the payment system.
    _channelLinks = {
      for (final id in CoordinatorInfo.messengerIds)
        if ((_env['${id.toUpperCase()}_CHANNEL_LINK'] ?? '').trim().isNotEmpty)
          id: _env['${id.toUpperCase()}_CHANNEL_LINK']!.trim(),
    };

    _minAmountSats = int.tryParse(_env['MIN_AMOUNT_SATS'] ?? '') ?? 1000;
    _maxAmountSats = maxAmountSatsForTest ??
        int.tryParse(_env['MAX_AMOUNT_SATS'] ?? '') ??
        250000;

    // Maker premium range (%). Defaults 0/0 = feature off; operator opts in.
    // MIN_PREMIUM below 0 lets makers offer a discount.
    _premiumRange = premiumRangeForTest ??
        parsePremiumRangeConfig(
          minPremium: _env['MIN_PREMIUM'],
          maxPremium: _env['MAX_PREMIUM'],
          onInvalid: AppLogger.warning,
        );

    // One method per deployment. Default 'blik' keeps existing PL coordinators
    // unchanged. The method's currency is the default when CURRENCIES is unset.
    // Tests pin the method via [_paymentSystemIdOverride] so they don't depend
    // on a local `.env`.
    _paymentSystem = paymentSystemById(
        _paymentSystemIdOverride ?? _env['PAYMENT_SYSTEM']?.trim());

    // Bank subset served by this deployment (bank-scoped markets only, e.g. SK).
    // `BANKS=tatrabanka,slsp` serves those; unset serves every bank the market's
    // ATM instrument defines. Unknown ids are rejected at startup.
    final atmInstrument = _paymentSystem.instrumentFor(OfferCategory.atm) ??
        _paymentSystem.instrumentFor(null);
    final knownBankIds = {
      for (final b in atmInstrument?.banks ?? const []) b.id,
    };
    _servedBanks = (_env['BANKS']?.split(',') ?? const <String>[])
        .map((b) => b.trim())
        .where((b) => b.isNotEmpty)
        .toList();
    final unknownBanks =
        _servedBanks.where((b) => !knownBankIds.contains(b)).toList();
    if (unknownBanks.isNotEmpty) {
      throw StateError(
          'BANKS lists unknown bank(s) ${unknownBanks.join(', ')} for market '
          '"${_paymentSystem.id}" (known: ${knownBankIds.join(', ')}).');
    }

    // Per-bank channel links from `<MESSENGER>_CHANNEL_LINK_<BANKID>` envs, only
    // for the banks this deployment serves.
    final servedBankIds =
        _servedBanks.isNotEmpty ? _servedBanks : knownBankIds.toList();
    _bankChannelLinks = {};
    for (final bankId in servedBankIds) {
      final links = <String, String>{};
      for (final id in CoordinatorInfo.messengerIds) {
        final envKey =
            '${id.toUpperCase()}_CHANNEL_LINK_${bankId.toUpperCase()}';
        final url = (_env[envKey] ?? '').trim();
        if (url.isNotEmpty) links[id] = url;
      }
      if (links.isNotEmpty) _bankChannelLinks[bankId] = links;
    }

    _supportedCurrencies =
        (_env['CURRENCIES']?.split(',') ?? [_paymentSystem.currency])
            .map((c) => c.trim().toUpperCase())
            .toList();

    _reservationTimeoutSeconds =
        int.tryParse(_env['RESERVATION_SECONDS'] ?? '');
    _fundedExpireTimeoutSeconds =
        int.tryParse(_env['FUNDED_EXPIRY_SECONDS'] ?? '') ?? 600;
    _takerChargedAutoConfirmTimeoutSeconds =
        int.tryParse(_env['TAKER_CHARGED_AUTO_CONFIRM_SECONDS'] ?? '') ??
            1800; // 30 min
    final configuredDisputeEvidencePeriod = int.tryParse(
      _env['DISPUTE_EVIDENCE_PERIOD_SECONDS'] ?? '',
    );
    _disputeEvidencePeriodSeconds = configuredDisputeEvidencePeriod != null &&
            configuredDisputeEvidencePeriod > 0
        ? configuredDisputeEvidencePeriod
        : 48 * 60 * 60;
    _makerFeePercentage =
        double.tryParse(_env['MAKER_FEE'] ?? '') ?? 0.5; // Default to 0.5%
    _takerFeePercentage =
        double.tryParse(_env['TAKER_FEE'] ?? '') ?? 0.5; // Default to 0.5%
    final bondPercent =
        double.tryParse(_env['TAKER_BOND_PERCENT']?.trim() ?? '') ?? 5;
    if (!_isBondPercent(bondPercent)) {
      throw StateError('TAKER_BOND_PERCENT must be between 0 and 100.');
    }
    _defaultBondPercent = bondPercent;
    final configured = TakerTrust.parse((key) => _env[key]);
    _takerTrust = takerTrustForTest ?? configured.trust;
    if (_takerTrust == null) {
      AppLogger.warning('Every taker needs a bond while bonds are on: '
          '${configured.problem}.');
    }
    _configuredPendingOfferTimeoutSeconds =
        int.tryParse(_env['PENDING_OFFER_TIMEOUT_SECONDS'] ?? '');
    _lightningNetwork =
        (_env['LIGHTNING_NETWORK'] ?? 'mainnet').trim().toLowerCase();
    if (!const {'mainnet', 'testnet', 'signet', 'regtest'}
        .contains(_lightningNetwork)) {
      throw StateError('Unsupported LIGHTNING_NETWORK "$_lightningNetwork".');
    }

    // Per-bank notification targets (bank-scoped markets, e.g. SK). A bank-scoped
    // offer notifies the general channel AND the offer bank's channel.
    _telegramChatIdsByBank = _perBankEnvTargets('TELEGRAM_CHAT_ID');
    _matrixRoomsByBank = _perBankEnvTargets('MATRIX_ROOM');
    _simplexGroupsByBank = _perBankEnvTargets('SIMPLEX_GROUP');
    _signalGroupsByBank = _perBankEnvTargets('SIGNAL_GROUP_ID');

    // Initialize Telegram service
    final telegramBotToken = _env['TELEGRAM_BOT_TOKEN'];
    final telegramChatIds =
        (_env['TELEGRAM_CHAT_ID']?.split(',') ?? const <String>[])
            .map((chatId) => chatId.trim())
            .where((chatId) => chatId.isNotEmpty)
            .toSet()
            .toList();
    _telegramGeneralChatIds = telegramChatIds;
    _telegramService = telegramServiceForTest;
    if (_telegramService != null) {
      AppLogger.info('Telegram service initialized from test override.');
    } else if (telegramBotToken != null &&
        telegramBotToken.isNotEmpty &&
        (telegramChatIds.isNotEmpty || _telegramChatIdsByBank.isNotEmpty)) {
      _telegramService = TelegramService(
        botToken: telegramBotToken,
        chatIds: telegramChatIds,
        httpClient: _httpClient,
      );
      AppLogger.info('Telegram service initialized.');
      // } else {
      //   AppLogger.info(
      //       'Telegram not configured: TELEGRAM_BOT_TOKEN or TELEGRAM_CHAT_ID not set. Skipping Telegram initialization.');
    }

    if (paymentServiceForTest != null) {
      _paymentBackend = paymentServiceForTest;
      AppLogger.info(
          'CoordinatorService initialized with injected payment backend for testing.');
      _paymentBackendType = "injected_test_backend";
    }
  }

  Future<void> init() async {
    if (_paymentBackend == null) {
      await _initializePaymentBackend();
    }
    await _loadBondPercent();
    await _loadFlowEngine();
    if (_telegramService?.isConfigured == true) {
      _telegramCleanup ??= TelegramOfferCleanup(
        database: _dbService,
        telegram: _telegramService!,
        onError: (error) => AppLogger.warning(
            'Telegram offer cleanup failed: ${error.runtimeType}'),
      );
      _telegramCleanup!.start();
    }
    AppLogger.info(
        'CoordinatorService initialized with $_paymentBackendType backend '
        '(generic YAML flow).');
    if (_paymentBackend == null) {
      _scheduleBackendRetry();
    }
  }

  static bool _isBondPercent(num value) =>
      value.isFinite && value >= 0 && value <= 100;

  Future<void> _loadBondPercent() async =>
      _useBondPercent(
          await _dbService.getSetting(_paymentSystem.id, _bondPercentKey));

  void _useBondPercent(StoredSetting? stored) {
    // An older answer may arrive after a newer one.
    if (stored == null || stored.revision < _bondPercentRevision) return;
    final percent = double.tryParse(stored.value ?? '');
    final valid = percent != null && _isBondPercent(percent);
    if (stored.value != null && !valid) {
      AppLogger.warning('Ignoring the stored taker bond '
          '"${stored.value}"; using $_defaultBondPercent%.');
    }
    _bondPercentOverride = valid ? percent : null;
    _bondPercentRevision = stored.revision;
  }

  /// What the operator sees in the coordinator console.
  Map<String, dynamic> bondSettings() => {
        'percent': takerBondPercent,
        'default_percent': _defaultBondPercent,
        'uses_default': _bondPercentOverride == null,
        'revision': _bondPercentRevision,
      };

  /// `set_bond_percent`: takes effect for the next reservation, and is
  /// announced to apps at once. Deposits already asked for keep their amount.
  /// [params] `percent` is null to go back to TAKER_BOND_PERCENT. `revision` is
  /// the one the operator saw, so that two operators cannot undo each other
  /// unknowingly, and an old request cannot be replayed.
  Future<Map<String, dynamic>> setBondPercent(
      Map<String, dynamic> params) async {
    final percent = params['percent'];
    final revision = params['revision'];
    if (!params.containsKey('percent') ||
        percent != null && (percent is! num || !_isBondPercent(percent)) ||
        revision is! int ||
        revision < 0) {
      throw const RpcException('INVALID_PARAMS',
          'The bond must be between 0 and 100 percent.');
    }
    final value = (percent as num?)?.toDouble().toString();
    final before = takerBondPercent;
    final saved = await _dbService.saveSetting(
        _paymentSystem.id, _bondPercentKey, value,
        expectedRevision: revision);
    if (saved == null) {
      await _loadBondPercent();
      throw const RpcException('CHANGED_MEANWHILE',
          'The bond was changed in the meantime. Reload and try again.');
    }
    _useBondPercent(saved);
    AppLogger.info('Operator changed the taker bond from $before% to '
        '$takerBondPercent%${percent == null ? ' (default)' : ''}.');
    unawaited(_nostrService?.refreshInfo());
    return bondSettings();
  }

  Future<void> _loadFlowEngine() async {
    final method = _paymentSystem.id;
    final flowId = _primaryInstrument.flowId;

    if (_flowEngineOverride != null) {
      _flowEngine = _flowEngineOverride;
    } else {
      try {
        final engine = await FlowLoader.load(flowId);
        if (engine == null) {
          throw StateError(
              'FLOW ENGINE: flow "$flowId" could not be located for method '
              '"$method". Refusing to start.');
        }
        _flowEngine = engine;
      } catch (e) {
        throw StateError(
            'FLOW ENGINE: "$flowId.yml" failed to load or validate for method '
            '"$method": $e');
      }
    }

    // Deep self-check beyond structural parse: effects, timer durations,
    // payout wiring and nip69. Any inconsistency prevents startup.
    flow.validateDefinition();
    _dbService.openReservationStates =
        openReservationStatesOf(_flowEngine.definition);
    AppLogger.info(
        'FLOW ENGINE: generic enforcement active for method "$method" '
        '(flow=$flowId).');
  }

  // ════════════════════════════════════════════════════════════════════
  // The flow logic lives in coordinator_flow_generic.dart; this class owns the
  // shared services it calls.
  // ════════════════════════════════════════════════════════════════════

  bool isTerminalOffer(Offer offer) {
    return _flowEngine.definition.state(offer.statusRaw)?.terminal ?? false;
  }

  GenericOfferFlow? _flow;

  /// The coordinator's sole offer-flow strategy. Nostr routes offer-action RPCs
  /// through it; it also owns funded-timer arming and startup recovery.
  GenericOfferFlow get flow => _flow ??= GenericOfferFlow(this);

  /// NIP-69 status category declared by the flow state [raw], for the broadcast
  /// layer, read from the YAML state's `nip69:` attribute.
  String? nip69CategoryForRaw(String raw) =>
      _flowEngine.definition.state(raw)?.nip69;

  Future<void> doInitialCheckStatuses() async {
    await _initializeMatrixClient();
    // The generic flow re-arms YAML-driven timers for live offers.
    await flow.recoverTimers();
  }

  Future<void> _initializeMatrixClient() async {
    if (_matrixUser.isEmpty ||
        _matrixPassword.isEmpty ||
        _matrixRoomId.isEmpty) {
      AppLogger.info(
          'Matrix credentials or Room ID not configured. Skipping Matrix initialization.');
      return;
    }
    try {
      AppLogger.info(
          'Initializing Matrix client for $_matrixUser on $_matrixHomeserver... client name: $_matrixClientName');

      // Initialize sqflite_common_ffi for server-side usage
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;

      // Create data directory for matrix database
      final dataDir = Directory('data/matrix');
      if (!await dataDir.exists()) {
        await dataDir.create(recursive: true);
      }

      final dbPath = path.join(dataDir.path, 'matrix_database.sqlite');

      // Create the database using sqflite_common_ffi
      final database = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, version) async {
          // Let the matrix SDK handle database creation
          AppLogger.info('Matrix database created at $dbPath');
        },
      );

      // Initialize the matrix client with the new database approach
      _matrixClient = matrix.Client(
        _matrixClientName,
        database: await matrix.MatrixSdkDatabase.init(
          _matrixClientName,
          database: database,
        ),
      );

      // await _matrixClient!.init();

      // Check homeserver
      await _matrixClient!.checkHomeserver(Uri.parse(_matrixHomeserver));

      // Login
      final loginResponse = await _matrixClient!.login(
        matrix.LoginType.mLoginPassword,
        identifier: matrix.AuthenticationUserIdentifier(user: _matrixUser),
        password: _matrixPassword,
      );

      AppLogger.info(
          'Matrix client logged in successfully as ${loginResponse.userId.localpart}');
    } catch (e) {
      AppLogger.info('Error initializing or logging in Matrix client: $e');
      _matrixClient = null;
    }
  }

  Future<void> _initializePaymentBackend() async {
    final result = await _connectPaymentBackend();
    _paymentBackend = result.backend;
    _paymentBackendType = result.type;
  }

  Future<({PaymentService? backend, String type})>
      _connectPaymentBackendFromEnv() async {
    final nwcUri = _env['NWC_URI'];
    final lndHost = _env['LND_HOST'];
    final ldkHost = _env['LDK_SERVER_HOST'];
    final ldkCertPath = _env['LDK_SERVER_CERT_PATH'];
    final ldkApiKey = _env['LDK_SERVER_API_KEY'];
    final ldkPortText = _env['LDK_SERVER_PORT'];
    final ldkPort = ldkPortText == null || ldkPortText.trim().isEmpty
        ? 3536
        : int.tryParse(ldkPortText) ?? 0;
    final hasLdkConfiguration = ldkHost?.isNotEmpty == true &&
        ldkCertPath?.isNotEmpty == true &&
        ldkApiKey?.isNotEmpty == true;
    final candidates = <PaymentBackendCandidate>[];

    if (nwcUri != null && nwcUri.isNotEmpty) {
      candidates.add(PaymentBackendCandidate(
        type: 'nwc',
        connect: () async {
          final service = NwcService(
            nwcUri: nwcUri,
            enableBolt12Recovery:
                nwcBolt12RecoveryEnabled(_env['NWC_BOLT12_RECOVERY']),
            reachability: _relayReachability,
          );
          await service.connect();
          return service;
        },
      ));
    }

    if (hasLdkConfiguration) {
      candidates.add(PaymentBackendCandidate(
        type: 'ldk-server',
        connect: () async {
          final service = LdkServerService(
            host: ldkHost!,
            port: ldkPort,
            certificatePath: ldkCertPath!,
            apiKey: ldkApiKey!,
            clock: _clock,
          );
          await service.connect();
          return service;
        },
      ));
    } else if (ldkHost?.isNotEmpty == true ||
        ldkCertPath?.isNotEmpty == true ||
        ldkApiKey?.isNotEmpty == true) {
      AppLogger.warning('Incomplete ldk-server configuration; LDK_SERVER_HOST, '
          'LDK_SERVER_CERT_PATH, and LDK_SERVER_API_KEY are all required.');
    }

    if (lndHost != null && lndHost.isNotEmpty) {
      candidates.add(PaymentBackendCandidate(
        type: 'lnd',
        connect: () async {
          final service = LndService();
          await service.connect();
          return service;
        },
      ));
    }
    return connectPaymentBackendCandidates(candidates);
  }

  /// Re-attempts the payment backend connection after a failed one.
  ///
  /// Returns true once a backend is connected. A configuration error (the
  /// connector throwing) is reported and treated as "still down": the
  /// coordinator is already serving by the time this runs, so it must not be
  /// taken down by an exception on a background timer.
  Future<bool> retryPaymentBackend() async {
    if (_paymentBackend != null) return true;

    try {
      await _initializePaymentBackend();
    } catch (e) {
      AppLogger.severe('Payment backend retry failed: $e');
      return false;
    }

    if (_paymentBackend == null) return false;

    _backendRetryTimer?.cancel();
    _backendRetryTimer = null;
    _backendRetryDelay = _backendRetryFirstDelay;
    AppLogger.info('Payment backend recovered: now on $_paymentBackendType. '
        'Hold invoices work again.');
    return true;
  }

  void _scheduleBackendRetry() {
    _backendRetryTimer?.cancel();
    AppLogger.severe(
        'No payment backend: every offer will fail to get a hold invoice '
        'until one connects. Retrying in ${_backendRetryDelay.inSeconds}s.');
    _backendRetryTimer = Timer(_backendRetryDelay, () async {
      if (await retryPaymentBackend()) return;
      final doubled = _backendRetryDelay * 2;
      _backendRetryDelay =
          doubled > _backendRetryMaxDelay ? _backendRetryMaxDelay : doubled;
      _scheduleBackendRetry();
    });
  }

  /// One bounded page per pass. Read-only wallet reconciliation never retries
  /// invoice creation, even when the original backend call timed out.
  Future<void> reconcilePendingOffers() {
    if (_shuttingDown) return Future.value();
    return _pendingRecovery ??=
        _recoverPendingOfferPage().whenComplete(() => _pendingRecovery = null);
  }

  Future<void> _recoverPendingOfferPage() async {
    try {
      final intents = await _dbService.getPendingOfferIntents(_paymentSystem.id,
          afterHash: _pendingRecoveryCursor);
      _pendingRecoveryCursor =
          intents.length == 100 ? intents.last.paymentHash : null;
      for (var index = 0;
          index < intents.length && !_shuttingDown;
          index += 2) {
        await Future.wait(intents.skip(index).take(2).map((intent) async {
          final hash = intent.paymentHash;
          final missing = _pendingMissing[hash];
          if (missing != null && _clock.now().isBefore(missing.next)) return;
          _pendingOffers.putIfAbsent(hash, () => intent);
          await _withPendingOffer(hash, () => _reconcilePendingOffer(hash));
        }));
      }
    } catch (error) {
      AppLogger.warning('Pending offer recovery failed: ${error.runtimeType}');
    }
  }

  Future<void> _withPendingOffer(String hash, Future<void> Function() work) {
    final previous = _pendingOfferWork[hash] ?? Future<void>.value();
    final operation = previous.then((_) async {
      if (!_shuttingDown && _pendingOffers.containsKey(hash)) await work();
    }).catchError((Object error) {
      // Do not log recovery payloads or backend exception bodies: they may
      // contain settlement preimages or invoice details.
      AppLogger.warning(
          'Pending offer $hash recovery failed: ${error.runtimeType}');
    });
    _pendingOfferWork[hash] = operation;
    unawaited(operation.then((_) {
      if (identical(_pendingOfferWork[hash], operation))
        _pendingOfferWork.remove(hash);
    }));
    return operation;
  }

  Future<void> _reconcilePendingOffer(String hash) async {
    final intent = _pendingOffers[hash];
    final backend = _paymentBackend;
    if (intent == null || backend == null || _shuttingDown) return;
    if (intent.data['backendType'] != _paymentBackendType) {
      AppLogger.warning(
          'Pending offer $hash belongs to a different backend type; retained for reconciliation');
      return;
    }
    final existing = await _dbService.getOfferByPaymentHash(hash);
    if (existing != null) {
      await _createOfferFromFundedInvoice(hash);
      return;
    }
    final details = await backend
        .lookupInvoice(paymentHashHex: hash)
        .timeout(const Duration(seconds: 5));
    if (_shuttingDown) return;
    if (details.notFound && details.paymentHash == hash) {
      await _handleMissingPendingInvoice(hash, intent);
      return;
    }
    _pendingMissing.remove(hash);
    if (details.error != null ||
        details.paymentHash != hash ||
        details.type == 'outgoing') return;
    if (intent.data['operationId'] != null &&
        intent.data['initiationInvoiceSaved'] != true &&
        (details.status == InvoiceStatus.OPEN ||
            details.status == InvoiceStatus.ACCEPTED) &&
        details.invoice?.isNotEmpty == true &&
        (holdInvoiceCltvDelta(details.invoice!) ?? 0) >= kMinHoldCltvDelta) {
      await _dbService.saveOfferInitiationInvoice(hash, details.invoice!);
      intent.data['initiationInvoiceSaved'] = true;
    }
    switch (details.status) {
      case InvoiceStatus.ACCEPTED:
        await _createOfferFromFundedInvoice(hash);
      case InvoiceStatus.CANCELED:
        await _clearPendingOffer(hash, reason: 'wallet confirmed canceled');
      case InvoiceStatus.OPEN:
      case InvoiceStatus.UNKNOWN when details.hasAmbiguousHoldExpiry:
        if (!intent.expiresAt.isAfter(_clock.now().toUtc())) {
          await _expirePendingOffer(hash);
        } else {
          _armPendingOfferTimeout(hash);
          _startInvoiceSubscription(hash);
        }
      default:
        // Unknown/missing/settled is not evidence of a canceled hold. Retain
        // the durable record; never fabricate a funded offer or recreate it.
        AppLogger.warning(
            'Pending offer $hash has no recoverable hold state; retained');
    }
  }

  /// The wallet has no invoice for this intent, typically because invoice
  /// creation failed after the intent was saved. Such an invoice cannot have
  /// been paid to this wallet, so the intent is removed once it has been
  /// expired for [pendingMissingRetention]. Until then lookups back off.
  Future<void> _handleMissingPendingInvoice(
      String hash, PendingOfferIntent intent) async {
    final now = _clock.now().toUtc();
    if (!now.isBefore(intent.expiresAt.add(pendingMissingRetention))) {
      AppLogger.warning('Pending offer $hash: wallet has no such invoice '
          '${pendingMissingRetention.inHours}h after expiry; removing intent');
      _pendingMissing.remove(hash);
      await _clearPendingOffer(hash, reason: 'wallet has no such invoice');
      return;
    }
    final previous = _pendingMissing[hash]?.delay;
    var delay = previous == null ? _pendingMissingFirstDelay : previous * 2;
    if (delay > _pendingMissingMaxDelay) delay = _pendingMissingMaxDelay;
    if (previous == null) {
      AppLogger.warning('Pending offer $hash: wallet has no such invoice; '
          'retained until ${pendingMissingRetention.inHours}h after expiry');
    }
    _pendingMissing[hash] = (next: now.add(delay), delay: delay);
  }

  Future<void> _removeInvoiceSubscription(String paymentHashHex) async {
    _invoiceSubscriptionTokens.remove(paymentHashHex);
    final subscription = _invoiceSubscriptions.remove(paymentHashHex);
    await subscription?.cancel();
  }

  void _armPendingOfferTimeout(String paymentHashHex) {
    final pending = _pendingOffers[paymentHashHex];
    if (pending == null || _shuttingDown) return;
    final remaining = pending.expiresAt.difference(_clock.now().toUtc());
    // Expired/unknown outcomes are checked by the bounded recovery sweep;
    // never create a tight loop of zero-duration timers.
    if (remaining <= Duration.zero) return;
    _pendingOfferTimeouts[paymentHashHex]?.cancel();
    _pendingOfferTimeouts[paymentHashHex] = Timer(
      remaining,
      () {
        _pendingOfferTimeouts.remove(paymentHashHex);
        unawaited(_withPendingOffer(
            paymentHashHex, () => _reconcilePendingOffer(paymentHashHex)));
      },
    );
  }

  Future<void> _expirePendingOffer(String paymentHashHex) async {
    final pending = _pendingOffers[paymentHashHex];
    if (pending == null) return;

    AppLogger.info(
      'Pending offer for $paymentHashHex exceeded the pre-funding retention '
      'window (${_pendingOfferTimeoutSeconds}s). Cleaning up.',
    );

    // Caller verified OPEN or ambiguous hold expiry, with no committed offer.
    // A cancellation timeout retains recovery data for a later lookup/retry.
    final backend = _paymentBackend;
    if (backend == null) return;
    _pendingNeedsLookup.add(paymentHashHex);
    await backend
        .cancelInvoice(paymentHashHex: paymentHashHex)
        .timeout(const Duration(seconds: 10));
    await _clearPendingOffer(paymentHashHex, reason: 'pending offer timeout');
  }

  Future<void> _clearPendingOffer(
    String paymentHashHex, {
    String? reason,
  }) async {
    await _dbService.deletePendingOfferIntent(paymentHashHex);
    _pendingNeedsLookup.remove(paymentHashHex);
    _pendingMissing.remove(paymentHashHex);
    _pendingOfferTimeouts.remove(paymentHashHex)?.cancel();
    _pendingOffers.remove(paymentHashHex);
    await _removeInvoiceSubscription(paymentHashHex);
    if (reason != null && reason.isNotEmpty) {
      AppLogger.info(
        'Cleared pending offer resources for $paymentHashHex ($reason).',
      );
    }
  }

  void _startInvoiceSubscription(String paymentHashHex) {
    if (_shuttingDown ||
        _invoiceSubscriptions.containsKey(paymentHashHex) ||
        !_pendingOffers.containsKey(paymentHashHex)) return;
    AppLogger.info('Starting subscription for invoice: $paymentHashHex');

    if (_paymentBackend == null) {
      AppLogger.info(
          'CRITICAL: No payment backend configured for _startInvoiceSubscription.');
      return;
    }

    final token = Object();
    _invoiceSubscriptionTokens[paymentHashHex] = token;
    void interrupted() {
      if (!identical(_invoiceSubscriptionTokens[paymentHashHex], token)) return;
      _invoiceSubscriptionTokens.remove(paymentHashHex);
      final subscription = _invoiceSubscriptions.remove(paymentHashHex);
      unawaited(subscription?.cancel().catchError((Object _) {}));
      // The durable intent remains. Recovery looks up the wallet and reopens
      // the stream on its next bounded pass.
    }

    try {
      final subscription = _paymentBackend!
          .subscribeToInvoiceUpdates(paymentHashHex: paymentHashHex)
          .listen(
        (InvoiceUpdate update) {
          if (!identical(_invoiceSubscriptionTokens[paymentHashHex], token) ||
              update.paymentHash != paymentHashHex ||
              _shuttingDown) return;
          AppLogger.info(
              '$_paymentBackendType Invoice Update for $paymentHashHex: Status=${update.status}');
          if (update.status == InvoiceStatus.ACCEPTED) {
            AppLogger.info(
                '$_paymentBackendType Invoice ACCEPTED (funded): $paymentHashHex');
            unawaited(_withPendingOffer(
                paymentHashHex,
                () => _pendingNeedsLookup.contains(paymentHashHex)
                    ? _reconcilePendingOffer(paymentHashHex)
                    : _createOfferFromFundedInvoice(paymentHashHex)));
          } else if (update.status == InvoiceStatus.CANCELED) {
            AppLogger.info(
                '$_paymentBackendType Invoice CANCELED: $paymentHashHex');
            unawaited(_withPendingOffer(
                paymentHashHex,
                () => _clearPendingOffer(paymentHashHex,
                    reason: 'invoice canceled')));
          } else if (update.status == InvoiceStatus.SETTLED) {
            _pendingNeedsLookup.add(paymentHashHex);
            // This case might be less common for hold invoices before BLIK,
            // but good to handle if the backend sends it.
            AppLogger.info(
                '$_paymentBackendType Invoice SETTLED: $paymentHashHex');
            // Unexpected settlement is not a normal funded hold. Keep its
            // recovery material for operator reconciliation, never erase it.
          }
        },
        onError: (error) {
          AppLogger.info(
              'Error in $_paymentBackendType subscription stream for $paymentHashHex: $error');
          interrupted();
        },
        onDone: () {
          AppLogger.info(
              '$_paymentBackendType Subscription stream closed for $paymentHashHex');
          interrupted();
        },
        cancelOnError: true,
      );
      _invoiceSubscriptions[paymentHashHex] = subscription;
    } catch (e) {
      AppLogger.info(
          'Failed to initiate $_paymentBackendType subscription for $paymentHashHex: $e');
      interrupted();
    }
  }

  Future<void> _createOfferFromFundedInvoice(String paymentHashHex) async {
    final pending = _pendingOffers[paymentHashHex];
    final pendingData = pending?.data;
    if (pendingData == null) {
      AppLogger.info(
          'Warning: _createOfferFromFundedInvoice called for unknown or already processed payment hash: $paymentHashHex');
      final existingOffer =
          await _dbService.getOfferByPaymentHash(paymentHashHex);
      if (existingOffer == null) {
        AppLogger.info(
            'Error: No pending data and no existing offer found for funded hash: $paymentHashHex');
      } else {
        AppLogger.info('Offer already exists for funded hash: $paymentHashHex');
      }
      return;
    }

    AppLogger.info(
        'Creating offer in DB for funded payment hash: $paymentHashHex');
    try {
      // Covers a committed INSERT whose acknowledgement was lost. The unique
      // payment-hash constraint also arbitrates concurrent coordinator workers.
      final existing = await _dbService.getOfferByPaymentHash(paymentHashHex);
      if (existing != null) {
        if (existing.makerPubkey != pendingData['makerId']) {
          throw StateError(
              'Pending invoice maker differs from committed offer');
        }
        if (existing.statusRaw == _flowEngine.initialState)
          flow._armTimer(existing);
        await _clearPendingOffer(paymentHashHex,
            reason: 'offer already committed');
        await _publishStatusUpdate(existing);
        return;
      }
      final offer = Offer(
        id: pendingData['offerId'] as String,
        createdAt: DateTime.now().toUtc(),
        coordinatorPubkey: _nostrService?.coordinatorPubkey ?? '',
        amountSats: pendingData['amountSats'],
        makerFees: pendingData['makerFees'],
        takerFees: pendingData['takerFees'],
        makerPubkey: pendingData['makerId'],
        holdInvoicePaymentHash: paymentHashHex,
        holdInvoicePreimage: pendingData['preimageHex'],
        // Enum view stays funded; generic flows persist the raw initial-state
        // name from the flow definition (== funded for current flows).
        status: OfferStatus.funded,
        statusRaw: _flowEngine.initialState,
        blikCode: pendingData['blikCode'] as String?,
        // Maker-provides-code flows (TWINT): the code is issued now — this
        // stamp is the base for its yaml lifespan timeout (code_received_at),
        // reset only when a fresh code is entered, not by reserve/revert.
        blikReceivedAt: pendingData['blikCode'] != null &&
                _primaryInstrument.makerProvidesCode
            ? DateTime.now().toUtc()
            : null,
        fiatAmount: pendingData['fiatAmount'],
        fiatCurrency: pendingData['fiatCurrency'],
        category: () {
          final raw = pendingData['category'];
          if (raw is! String || raw.trim().isEmpty) return null;
          try {
            return OfferCategory.values.byName(raw);
          } catch (_) {
            return null;
          }
        }(),
        premiumPercent:
            (pendingData['premiumPercent'] as num?)?.toDouble() ?? 0,
        // Market id + maker-chosen bank, so per-offer instrument/bank
        // resolution (validity windows, labels) works everywhere downstream.
        paymentSystemId: _paymentSystem.id,
        bankId: pendingData['bank'] as String?,
        bankIds: [
          for (final id in (pendingData['banks'] as List?) ?? const [])
            id.toString(),
        ],
        clientVersion: pendingData['clientVersion'] as String?,
      );
      await _dbService.createOffer(offer);
      // State/timers are installed before optional network publication. The
      // intent is only discarded after the authoritative offer is persisted.
      flow.onOfferFunded(offer);
      await _clearPendingOffer(paymentHashHex, reason: 'offer committed');
      // --- Begin: broadcast NIP-69 order event ---
      final expirationUnix = offer.createdAt
              .add(Duration(seconds: _fundedExpirySeconds))
              .millisecondsSinceEpoch ~/
          1000;
      await _nostrService?.broadcastNip69OrderFromOffer(offer,
          expiration: expirationUnix, premium: offer.premiumPercent);
      // --- End: broadcast NIP-69 order event ---
      // Publish status update
      await _publishStatusUpdate(offer);

      AppLogger.info('Offer ${offer.id} created successfully in DB.',
          offerId: offer.id);
    } catch (e) {
      AppLogger.warning(
          'Error creating offer in DB for $paymentHashHex: ${e.runtimeType}');
    }
  }

  /// Send SimpleX notification (returns Future for parallel execution)
  Future<void> _sendSimpleXNotification(String notificationText,
      {String? group}) async {
    try {
      final simplexMsg = "#'${group ?? _simplexGroup}' $notificationText";
      final result = await run('$_simplexChatExec -e "$simplexMsg" --ha');
      if (result.first.stderr.isNotEmpty) {
        AppLogger.info('simplex command error: ${result.first.stderr}');
      }
    } catch (e) {
      AppLogger.info('Error sending SimpleX notification: $e');
    }
  }

  /// Send Matrix notification (returns Future for parallel execution)
  Future<void> _sendMatrixNotification(String notificationText,
      {String? roomId}) async {
    try {
      final targetRoom = roomId ?? _matrixRoomId;
      AppLogger.info('Sending Matrix notification to room $targetRoom');
      final room = _matrixClient!.getRoomById(targetRoom);
      if (room == null) {
        AppLogger.info('Error: Could not find Matrix room $targetRoom');
      } else {
        await room.sendTextEvent(notificationText);
        AppLogger.info('Matrix notification sent successfully.');
      }
    } catch (e) {
      AppLogger.info('Error sending Matrix notification: $e');
    }
  }

  /// Send Telegram notification (returns Future for parallel execution).
  /// Persists the sent message ids so the message can be edited later
  /// (struck out) if the offer is cancelled or expires.
  Future<void> _sendTelegramNotification(
      String notificationText, String offerId,
      {List<String>? chatIds}) async {
    try {
      final result = await _telegramService!
          .sendMessageDetailed(notificationText, chatIds: chatIds);
      for (final sent in result.sentMessages) {
        try {
          await _dbService.saveTelegramOfferMessage(
            offerId: offerId,
            chatId: sent.chatId,
            messageId: sent.messageId,
            messageText: notificationText,
          );
        } catch (e) {
          AppLogger.info(
              'Error persisting Telegram message id for offer $offerId: $e',
              offerId: offerId);
        }
      }
      // The offer may have completed while Telegram was sending its initial
      // message. Reconcile late persisted references against current state.
      _telegramCleanup?.wake();
    } catch (e) {
      AppLogger.info('Error sending Telegram notification: $e');
    }
  }

  void _syncTelegramOfferMessagesForState(Offer offer) {
    switch (offer.statusRaw) {
      case 'cancelled':
      case 'expired':
      case 'takerPaid':
      case 'refundedMaker':
        _telegramCleanup?.wake();
        return;
      default:
        return;
    }
  }

  /// Send Signal notification (returns Future for parallel execution)
  Future<void> _sendSignalNotification(String notificationText,
      {String? groupId}) async {
    try {
      final group = groupId ?? _signalGroupId;
      final signalCmd = '$_signalCliExec send -g $group -m "$notificationText"';
      final result = await run(signalCmd);
      if (result.first.stderr.isNotEmpty) {
        AppLogger.info('signal-cli command error: ${result.first.stderr}');
      } else {
        AppLogger.info('Signal notification sent successfully.');
      }
    } catch (e) {
      AppLogger.info('Error sending Signal notification: $e');
    }
  }

  String _buildFundedOfferNotification(Offer offer) {
    // Resolved through THIS coordinator's own market/instrument, not the
    // global bankForOffer(offer): offer.paymentSystemId is not a DB column, so
    // a DB-loaded offer always has it null, and bankForOffer's currency
    // fallback (paymentSystemForCurrency('EUR')) resolves to the first EUR
    // market (MB WAY) rather than sk — silently dropping the bank tag for
    // every re-list notification (see SendOfferNotificationsAction for why
    // re-lists are now suppressed instead of just mislabeled).
    return formatFundedOfferNotification(
      offer,
      frontendDomain: frontendDomain,
      paymentSystem: _paymentSystem,
    );
  }

  /// General target [general] (dropped if empty) unioned with the offer bank's
  /// targets from [byBank], deduped. Both only when configured.
  List<String> _notifyTargets(
    String general,
    Map<String, List<String>> byBank,
    List<String> bankIds,
  ) {
    final s = <String>{if (general.isNotEmpty) general};
    for (final bankId in bankIds) {
      s.addAll(byBank[bankId] ?? const []);
    }
    return s.toList();
  }

  Future<void> _sendOfferNotifications(Offer offer) async {
    final notificationText = _buildFundedOfferNotification(offer);
    // A multi-bank offer is announced in every accepted bank's channel.
    final bankIds = offer.acceptedBankIds;
    final notificationFutures = <Future<void>>[];

    // Each messenger: send to the general channel AND the offer bank's channel
    // (both only if configured). For bank-agnostic offers, just the general one.
    if (_simplexChatExec != '') {
      for (final group in _notifyTargets(
          _simplexGroup as String? ?? '', _simplexGroupsByBank, bankIds)) {
        notificationFutures
            .add(_sendSimpleXNotification(notificationText, group: group));
      }
    }

    if (_matrixClient != null && _matrixClient!.isLogged()) {
      for (final room
          in _notifyTargets(_matrixRoomId, _matrixRoomsByBank, bankIds)) {
        notificationFutures
            .add(_sendMatrixNotification(notificationText, roomId: room));
      }
    }

    if (_telegramService != null && _telegramService!.isConfigured) {
      // Default (null) → the service's own general chats. When the offer's bank
      // has its own chats, override with general ∪ bank so both are notified.
      final bankChats = <String>{
        for (final bankId in bankIds)
          ...(_telegramChatIdsByBank[bankId] ?? const <String>[]),
      };
      final chatIds = bankChats.isEmpty
          ? null
          : <String>{..._telegramGeneralChatIds, ...bankChats}.toList();
      notificationFutures.add(_sendTelegramNotification(
          notificationText, offer.id,
          chatIds: chatIds));
    }

    if (_signalCliExec != '') {
      for (final group
          in _notifyTargets(_signalGroupId, _signalGroupsByBank, bankIds)) {
        notificationFutures
            .add(_sendSignalNotification(notificationText, groupId: group));
      }
    }

    if (notificationFutures.isNotEmpty) {
      await Future.wait(notificationFutures, eagerError: false);
    }
  }

  int _expectedTakerNetAmountSats(Offer offer) {
    return offer.amountSats -
        (offer.takerFees ??
            OfferQuote.takerFeeSats(offer.amountSats, _takerFeePercentage));
  }

  int _effectiveTakerFeeSats(Offer offer) {
    return offer.takerFees ??
        OfferQuote.takerFeeSats(offer.amountSats, _takerFeePercentage);
  }

  Future<({String? invoice, String? offer})> _validateTakerPayoutInstruction(
    Offer offer,
    Map<String, dynamic> params, {
    required String action,
    bool required = true,
  }) async {
    final invoice =
        _cleanParam(params['taker_invoice']) ?? _cleanParam(params['bolt11']);
    final bolt12Offer = _cleanParam(params['taker_offer']);
    if (!required && invoice == null && bolt12Offer == null) {
      return (invoice: null, offer: null);
    }
    return _validateOutgoingInstruction(
      invoice: invoice,
      offer: bolt12Offer,
      expectedAmountSats: _expectedTakerNetAmountSats(offer),
      action: action,
    );
  }

  Future<({String? invoice, String? offer})> _validateOutgoingInstruction({
    required String? invoice,
    required String? offer,
    required int expectedAmountSats,
    required String action,
  }) async {
    if (expectedAmountSats <= 0) {
      throw Exception('Expected payout for $action must be positive.');
    }
    if ((invoice == null) == (offer == null)) {
      throw Exception(
        'Exactly one BOLT11 invoice or BOLT12 offer is required for $action.',
      );
    }
    if (invoice != null) {
      if (!isBolt11(invoice)) {
        throw Exception('Invalid BOLT11 invoice for $action.');
      }
      final req = Bolt11PaymentRequest(invoice);
      final invoiceAmountSats =
          (req.amount * Decimal.fromInt(100000000)).toBigInt().toInt();
      _validateEncodedAmount(
        invoiceAmountSats,
        expectedAmountSats,
        action: action,
      );
      return (invoice: invoice, offer: null);
    }

    final backend = _paymentBackend;
    final Bolt12PaymentService? bolt12Backend = backend is Bolt12PaymentService
        ? backend as Bolt12PaymentService
        : null;
    if (bolt12Backend == null || !bolt12Backend.isBolt12Available) {
      throw Exception('BOLT12 payouts are not available for $action.');
    }
    final info = await bolt12Backend.decodeOffer(offer: offer!);
    if (info.isExpired) {
      throw Exception('BOLT12 offer for $action has expired.');
    }
    final amountMsat = info.amountMsat;
    if (amountMsat != null) {
      final minimumMsat = (expectedAmountSats - 100) * 1000;
      final maximumMsat = (expectedAmountSats + 10) * 1000;
      if (amountMsat < minimumMsat || amountMsat > maximumMsat) {
        throw Exception(
          'BOLT12 offer amount does not match the expected $expectedAmountSats sats for $action.',
        );
      }
    }
    return (invoice: null, offer: info.normalized);
  }

  void _validateEncodedAmount(
    int actualAmountSats,
    int expectedAmountSats, {
    required String action,
  }) {
    if (actualAmountSats <= 0) {
      throw Exception(
        'Payment instruction for $action must encode an amount close to $expectedAmountSats sats.',
      );
    }
    if (actualAmountSats > expectedAmountSats + 10 ||
        actualAmountSats < expectedAmountSats - 100) {
      throw Exception(
        'Payment amount $actualAmountSats sats does not match the expected ~$expectedAmountSats sats for $action.',
      );
    }
  }

  /// Durable, at-most-once outgoing payment. Every instruction gets a stable
  /// attempt row before submission. A resumed submitted/unknown attempt is
  /// reconciled and never blindly sent again. The attempt belongs to [revision],
  /// by default that of the offer.
  Future<_OutgoingPaymentResult> _attemptOutgoingPayment({
    required Offer offer,
    required String purpose,
    required String? invoice,
    required String? bolt12Offer,
    required int amountSats,
    required int feeLimitSat,
    int? revision,
  }) async {
    final backend = _paymentBackend;
    if (backend == null) {
      return const _OutgoingPaymentResult(
        status: PaymentStatus.UNKNOWN,
        error: 'No payment backend configured',
      );
    }
    if ((invoice == null) == (bolt12Offer == null)) {
      return const _OutgoingPaymentResult(
        status: PaymentStatus.FAILED,
        error: 'Exactly one outgoing payment instruction is required',
      );
    }

    var attempt = await _dbService.getOrCreateOutgoingPaymentAttempt(
      id: const Uuid().v4(),
      offerId: offer.id,
      purpose: purpose,
      offerStateRevision: revision ?? offer.stateRevision,
      paymentType: invoice != null
          ? OutgoingPaymentType.bolt11
          : OutgoingPaymentType.bolt12,
      encoded: invoice ?? bolt12Offer!,
      expectedAmountSats: amountSats,
      feeLimitSats: feeLimitSat,
      backendType: _paymentBackendType,
    );
    if (attempt.backendType != _paymentBackendType) {
      return _OutgoingPaymentResult(
        status: PaymentStatus.UNKNOWN,
        error:
            'Outgoing payment belongs to backend ${attempt.backendType}; active backend is $_paymentBackendType',
      );
    }
    if (attempt.state == OutgoingPaymentAttemptState.succeeded ||
        attempt.state == OutgoingPaymentAttemptState.failed) {
      return _resultFromAttempt(attempt);
    }

    final reconciled = await _reconcileAttempt(backend, attempt);
    if (reconciled != null) {
      attempt = await _persistAttemptResult(attempt, reconciled);
      if (reconciled.status != PaymentStatus.UNKNOWN)
        return _resultFromAttempt(attempt);
    }

    if (attempt.state != OutgoingPaymentAttemptState.prepared) {
      return _resultFromAttempt(attempt);
    }

    try {
      await _validateOutgoingInstruction(
          invoice: invoice,
          offer: bolt12Offer,
          expectedAmountSats: amountSats,
          action: purpose);
    } catch (error) {
      final failed = _OutgoingPaymentResult(
          status: PaymentStatus.FAILED, error: error.toString());
      return _resultFromAttempt(await _persistAttemptResult(attempt, failed));
    }

    // Persist the submission claim before making the external call. A crash
    // after this point recovers via authoritative wallet history only.
    attempt = await _dbService.updateOutgoingPaymentAttempt(
      attempt.id,
      state: OutgoingPaymentAttemptState.submitted,
      expectedRevision: attempt.revision,
    );
    _OutgoingPaymentResult submitted;
    try {
      if (invoice != null) {
        final result = await backend.payInvoice(
          invoice: invoice,
          amountSat: amountSats,
          feeLimitSat: feeLimitSat,
        );
        submitted = _fromInvoiceResult(result);
      } else if (backend is Bolt12PaymentService &&
          (backend as Bolt12PaymentService).isBolt12Available) {
        final bolt12Backend = backend as Bolt12PaymentService;
        final result = await bolt12Backend.payOffer(
          offer: bolt12Offer!,
          amountSat: amountSats,
          feeLimitSat: feeLimitSat,
          paymentAttemptId: attempt.id,
        );
        submitted = _fromOfferResult(result);
      } else {
        submitted = const _OutgoingPaymentResult(
          status: PaymentStatus.FAILED,
          error: 'BOLT12 payment backend unavailable',
        );
      }
    } catch (e) {
      submitted = _OutgoingPaymentResult(
        status: PaymentStatus.UNKNOWN,
        error: e.toString(),
      );
    }
    return _resultFromAttempt(await _persistAttemptResult(attempt, submitted));
  }

  Future<
      ({
        String? invoice,
        String? offer,
        String? paymentHash,
        int amountSats
      })> _validateMakerRefundPayout(
    Offer trade, {
    required String? invoice,
    required String? bolt12Offer,
  }) async {
    if ((invoice == null) == (bolt12Offer == null)) {
      throw Exception(
          'Exactly one BOLT11 invoice or BOLT12 offer is required for maker refund.');
    }
    if (invoice != null) {
      final validated = _validateMakerRefundInvoice(trade, invoice);
      return (
        invoice: validated.invoice,
        offer: null,
        paymentHash: validated.paymentHash,
        amountSats: validated.amountSats
      );
    }
    final backend = _paymentBackend;
    if (backend is! Bolt12PaymentService ||
        !(backend as Bolt12PaymentService).isBolt12Available) {
      throw Exception('BOLT12 payouts are not available for maker refund.');
    }
    final info = await (backend as Bolt12PaymentService)
        .decodeOffer(offer: bolt12Offer!);
    final expectedSats = trade.amountSats + trade.makerFees;
    if (expectedSats <= 0) {
      throw Exception('Maker refund amount must be positive.');
    }
    if (info.network != _lightningNetwork) {
      throw Exception(
          'Maker refund offer is for ${info.network}, not $_lightningNetwork.');
    }
    if (info.isExpired) {
      throw Exception('Maker refund offer has expired.');
    }
    if (info.quantityMax != null && info.quantityMax != 1) {
      throw Exception('Maker refund offer must not require a quantity.');
    }
    // Amountless reusable offers are valid: payOffer receives the exact refund
    // amount. A fixed-amount offer must match, without the taker tolerance.
    if (info.amountMsat != null && info.amountMsat != expectedSats * 1000) {
      throw Exception('Maker refund offer must be exactly $expectedSats sats.');
    }
    return (
      invoice: null,
      offer: info.normalized,
      paymentHash: null,
      amountSats: expectedSats
    );
  }

  ({String invoice, String paymentHash, int amountSats})
      _validateMakerRefundInvoice(Offer offer, String invoice) {
    if (_paymentBackend == null) {
      throw Exception('No Lightning payment backend is available.');
    }

    final trimmed = invoice.trim();
    if (trimmed.isEmpty) {
      throw Exception('Missing maker refund invoice.');
    }

    late final Bolt11PaymentRequest req;
    try {
      req = Bolt11PaymentRequest(trimmed);
    } catch (_) {
      throw Exception('Invalid BOLT11 maker refund invoice.');
    }

    final expectedPrefix = switch (_lightningNetwork) {
      'mainnet' => PayRequestPrefix.lnbc,
      'regtest' => PayRequestPrefix.lnbcrt,
      'testnet' || 'signet' => PayRequestPrefix.lntb,
      _ => throw StateError('Unsupported Lightning network.'),
    };
    if (req.prefix != expectedPrefix) {
      throw Exception(
          'Maker refund invoice is for ${req.prefix.name}, not $_lightningNetwork.');
    }

    final amountSats =
        (req.amount * Decimal.fromInt(100000000)).toBigInt().toInt();
    final expectedSats = offer.amountSats + offer.makerFees;
    if (amountSats != expectedSats) {
      throw Exception('Maker refund invoice must be exactly $expectedSats sats '
          '(received $amountSats sats).');
    }

    var expirySeconds = 3600;
    String? paymentHash;
    for (final tag in req.tags) {
      if (tag.type == 'expiry' && tag.data is num) {
        expirySeconds = (tag.data as num).toInt();
      } else if (tag.type == 'payment_hash' && tag.data is String) {
        paymentHash = (tag.data as String).toLowerCase();
      }
    }
    if (expirySeconds <= 0) {
      throw Exception('Maker refund invoice has an invalid expiry.');
    }
    final nowSeconds = _clock.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final createdSeconds = req.timestamp.toInt();
    if (createdSeconds > nowSeconds + 300) {
      throw Exception('Maker refund invoice timestamp is in the future.');
    }
    if (nowSeconds >= createdSeconds + expirySeconds) {
      throw Exception('Maker refund invoice has expired.');
    }
    if (paymentHash == null ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(paymentHash)) {
      throw Exception('Maker refund invoice has no valid payment hash.');
    }
    if (paymentHash == offer.holdInvoicePaymentHash?.toLowerCase()) {
      throw Exception('Maker refund invoice reuses the offer hold invoice.');
    }

    return (
      invoice: trimmed,
      paymentHash: paymentHash,
      amountSats: amountSats,
    );
  }

  Future<_OutgoingPaymentResult?> _reconcileAttempt(
    PaymentService backend,
    OutgoingPaymentAttempt attempt,
  ) async {
    try {
      if (attempt.paymentType == OutgoingPaymentType.bolt11) {
        final result = await backend.reconcileOutgoingPayment(
          invoice: attempt.bolt11Invoice!,
        );
        return result == null ? null : _fromInvoiceResult(result);
      }
      if (backend is! Bolt12PaymentService ||
          !(backend as Bolt12PaymentService).isBolt12Available) {
        return null;
      }
      final bolt12Backend = backend as Bolt12PaymentService;
      final result = await bolt12Backend.reconcileOutgoingOffer(
        offer: attempt.bolt12Offer!,
        paymentAttemptId: attempt.id,
        paymentId: attempt.backendPaymentId,
      );
      return result == null ? null : _fromOfferResult(result);
    } catch (e) {
      AppLogger.warning(
        'Outgoing payment reconciliation failed for offer ${attempt.offerId}',
        offerId: attempt.offerId,
        error: e,
      );
      return null;
    }
  }

  Future<OutgoingPaymentAttempt> _persistAttemptResult(
    OutgoingPaymentAttempt attempt,
    _OutgoingPaymentResult result,
  ) {
    final state = switch (result.status) {
      PaymentStatus.SUCCEEDED => OutgoingPaymentAttemptState.succeeded,
      PaymentStatus.FAILED => OutgoingPaymentAttemptState.failed,
      PaymentStatus.PENDING => OutgoingPaymentAttemptState.pending,
      PaymentStatus.UNKNOWN => OutgoingPaymentAttemptState.unknown,
    };
    return _dbService.updateOutgoingPaymentAttempt(
      attempt.id,
      expectedRevision: attempt.revision,
      state: state,
      backendPaymentId: result.paymentId,
      preimage: result.preimage,
      payerProof: result.payerProof,
      feePaidSats: result.feeSat,
      failureReason: result.error,
    );
  }

  _OutgoingPaymentResult _fromInvoiceResult(PayInvoiceResult result) =>
      _OutgoingPaymentResult(
        status: result.status,
        paymentId: result.paymentId,
        preimage: result.paymentPreimage,
        error: result.paymentError,
        feeSat: result.feeSat ?? 0,
      );

  _OutgoingPaymentResult _fromOfferResult(PayOfferResult result) =>
      _OutgoingPaymentResult(
        status: result.status,
        paymentId: result.paymentId,
        preimage: result.paymentPreimage,
        payerProof: result.payerProof,
        error: result.paymentError,
        feeSat: result.feeSat ?? 0,
      );

  _OutgoingPaymentResult _resultFromAttempt(OutgoingPaymentAttempt attempt) =>
      _OutgoingPaymentResult(
        attempt: attempt,
        status: switch (attempt.state) {
          OutgoingPaymentAttemptState.succeeded => PaymentStatus.SUCCEEDED,
          OutgoingPaymentAttemptState.failed => PaymentStatus.FAILED,
          OutgoingPaymentAttemptState.pending => PaymentStatus.PENDING,
          OutgoingPaymentAttemptState.prepared ||
          OutgoingPaymentAttemptState.submitted ||
          OutgoingPaymentAttemptState.unknown =>
            PaymentStatus.UNKNOWN,
        },
        paymentId: attempt.backendPaymentId,
        preimage: attempt.preimage,
        payerProof: attempt.payerProof,
        error: attempt.failureReason,
        feeSat: attempt.feePaidSats ?? 0,
      );

  Uint8List _generatePreimage() {
    final random = Random.secure();
    return Uint8List.fromList(
        List<int>.generate(32, (_) => random.nextInt(256)));
  }

  Uint8List hexToBytes(String hex) {
    hex = hex.replaceAll(RegExp(r'\s+'), '');
    if (hex.length % 2 != 0) {
      throw ArgumentError("Hex string must have an even number of characters");
    }
    final bytes = <int>[];
    for (int i = 0; i < hex.length; i += 2) {
      final hexPair = hex.substring(i, i + 2);
      bytes.add(int.parse(hexPair, radix: 16));
    }
    return Uint8List.fromList(bytes);
  }

  /// Set the Nostr service for publishing status updates
  void setNostrService(NostrService nostrService) {
    _nostrService = nostrService;

    // Startup initializes the flow before Nostr identity/transport. Recovered
    // offers must not be inserted with an empty coordinator pubkey or lose
    // their initial publication because the publisher is not installed yet.
    if (!_shuttingDown) {
      _pendingRecoveryTimer ??= Timer.periodic(const Duration(seconds: 30),
          (_) => unawaited(reconcilePendingOffers()));
      unawaited(reconcilePendingOffers());
      _holdCheckTimer ??= Timer.periodic(
          const Duration(minutes: 1), (_) {
        unawaited(flow.checkHolds());
        unawaited(flow.bonds.sweep());
      });
      unawaited(flow.checkHolds());
      unawaited(flow.bonds.sweep());
    }

    AppLogger.info('Nostr service set for status update publishing');
  }

  /// Publish offer status update via Nostr
  Future<void> _publishStatusUpdate(
    Offer offer, {
    bool allowCompatibilityRetry = true,
  }) async {
    if (_nostrService == null) {
      AppLogger.info(
          'Nostr service not available, skipping status update publication');
      return;
    }

    try {
      AppLogger.info(
        'Queueing status update offer=${offer.id} status=${offer.status.name} paymentHash=${offer.holdInvoicePaymentHash ?? ''} maker=${offer.makerPubkey} taker=${offer.takerPubkey ?? '-'} retry=${allowCompatibilityRetry ? 'primary' : 'compat'}',
        offerId: offer.id,
      );
      await _nostrService!.publishOfferStatusUpdate(
        offerId: offer.id,
        paymentHash: offer.holdInvoicePaymentHash ?? '',
        // Use the raw status string so generic (yaml-driven) flows broadcast
        // their real state (e.g. `twint_charged`) instead of the enum's
        // `unknown` fallback. For legacy flows statusRaw == status.name.
        status: offer.statusRaw,
        timestamp: DateTime.now().toUtc(),
        createdAt: offer.createdAt,
        reservedAt: offer.reservedAt,
        blikReceivedAt: offer.blikReceivedAt,
        disputeAt: offer.disputeAt,
        // Only a multi-bank offer's bank changes after creation (the taker's
        // pick on reserve, the first choice again on release). The maker's
        // app must follow it, or it would send them to the wrong ATM.
        bankId: offer.isMultiBank ? offer.bankId : null,
        makerPubkey: offer.makerPubkey,
        takerPubkey: offer.takerPubkey,
      );
      if (allowCompatibilityRetry) {
        _scheduleCompatibilityStatusRepublish(offer);
      }
    } catch (e) {
      AppLogger.info('Error publishing status update for offer ${offer.id}: $e',
          offerId: offer.id);
    }
  }

  void _scheduleCompatibilityStatusRepublish(Offer offer) {
    _statusRepublishTimers[offer.id]?.cancel();

    // Legacy clients subscribe to offer status updates from "now", and may
    // briefly restart the subscription as local offer ids are reconciled.
    // A one-shot re-publication of `blikReceived` gives them a second chance
    // to observe the transition and trigger `get_blik`.
    if (offer.status != OfferStatus.blikReceived) {
      _statusRepublishTimers.remove(offer.id);
      return;
    }

    _statusRepublishTimers[offer.id] =
        Timer(const Duration(seconds: 4), () async {
      _statusRepublishTimers.remove(offer.id);
      try {
        AppLogger.info(
          'Compatibility re-publish timer fired for offer ${offer.id}',
          offerId: offer.id,
        );
        final current = await _dbService.getOfferById(offer.id);
        if (current == null || current.status != OfferStatus.blikReceived) {
          AppLogger.info(
            'Skipping compatibility re-publish for offer ${offer.id}; current status=${current?.status.name ?? 'missing'}',
            offerId: offer.id,
          );
          return;
        }
        await _publishStatusUpdate(
          current,
          allowCompatibilityRetry: false,
        );
      } catch (e) {
        AppLogger.info(
          'Error re-publishing blikReceived compatibility update for offer ${offer.id}: $e',
          offerId: offer.id,
        );
      }
    });
  }

  Future<void> shutdown() async {
    _shuttingDown = true;
    _pendingRecoveryTimer?.cancel();
    _holdCheckTimer?.cancel();
    _pendingRecoveryTimer = null;
    await _telegramCleanup?.close();
    _backendRetryTimer?.cancel();
    _backendRetryTimer = null;

    for (final timer in _pendingOfferTimeouts.values) {
      timer.cancel();
    }
    _pendingOfferTimeouts.clear();

    for (final timer in _statusRepublishTimers.values) {
      timer.cancel();
    }
    _statusRepublishTimers.clear();

    for (final subscription in _invoiceSubscriptions.values.toList()) {
      await subscription.cancel();
    }
    _invoiceSubscriptions.clear();
    _invoiceSubscriptionTokens.clear();
    await _flow?.bonds.shutdown();
    await _pendingRecovery;
    await Future.wait(_pendingOfferWork.values.toList());
    _pendingOffers.clear();
    _pendingNeedsLookup.clear();

    await _paymentBackend?.disconnect();
    _httpClient.close();
  }

  Map<String, dynamic> debugSnapshot() {
    final flowCounters = flow.debugCounters();
    return {
      'payment_backend_type': _paymentBackendType,
      'payment_system': _paymentSystem.id,
      'supported_currencies': _supportedCurrencies,
      'pending_offers': _pendingOffers.length,
      'invoice_subscriptions': _invoiceSubscriptions.length,
      'pending_offer_timeouts': _pendingOfferTimeouts.length,
      'pending_offer_recovery_running': _pendingRecovery != null,
      'status_republish_timers': _statusRepublishTimers.length,
      'cached_rates': _cachedRates.length,
      'cached_rate_timestamps': _cachedRateTimes.length,
      'matrix_initialized': _matrixClient != null,
      'telegram_configured': _telegramService?.isConfigured ?? false,
      'ldk_server': _paymentBackend is LdkServerService
          ? (_paymentBackend as LdkServerService).debugSnapshot()
          : null,
      'flow_counters': flowCounters,
    };
  }

  Future<Map<String, dynamic>> getSuccessfulOffersWithStats() async {
    AppLogger.info('Fetching successful offers with stats...');
    final allSuccessfulOffers = await _dbService.getOffersByStatus(
        OfferStatus.takerPaid,
        limit: 10000); // Fetch a large number for stats for calculations

    final List<Map<String, dynamic>> offersJsonLast7Days =
        []; // For the response's "offers" field
    Duration totalBlikReceivedToCreatedDuration =
        Duration.zero; // For stats calculation
    int countBlikReceivedToCreated = 0; // For stats calculation
    Duration totalTakerPaidToCreatedDuration = Duration.zero;
    int countTakerPaidToCreated = 0;

    Duration last7DaysBlikReceivedToCreatedDuration = Duration.zero;
    int last7DaysCountBlikReceivedToCreated = 0;
    Duration last7DaysTakerPaidToCreatedDuration = Duration.zero;
    int last7DaysCountTakerPaidToCreated = 0;

    final sevenDaysAgo =
        DateTime.now().toUtc().subtract(const Duration(days: 7));

    // Iterate over all successful offers for stats calculation
    for (final offer in allSuccessfulOffers) {
      offer.holdInvoicePaymentHash = "";
      // Add to offersJsonLast7Days only if created in the last 7 days
      if (offer.createdAt.isAfter(sevenDaysAgo)) {
        offersJsonLast7Days.add(offer.toStatsJson());
      }

      // Calculate stats based on allSuccessfulOffers
      if (offer.blikReceivedAt != null) {
        final duration = offer.blikReceivedAt!.difference(offer.createdAt);
        totalBlikReceivedToCreatedDuration += duration;
        countBlikReceivedToCreated++;
        if (offer.createdAt.isAfter(sevenDaysAgo)) {
          last7DaysBlikReceivedToCreatedDuration += duration;
          last7DaysCountBlikReceivedToCreated++;
        }
      }

      if (offer.takerPaidAt != null) {
        final duration = offer.takerPaidAt!.difference(offer.createdAt);
        totalTakerPaidToCreatedDuration += duration;
        countTakerPaidToCreated++;
        if (offer.createdAt.isAfter(sevenDaysAgo)) {
          last7DaysTakerPaidToCreatedDuration += duration;
          last7DaysCountTakerPaidToCreated++;
        }
      }
    }

    final avgBlikReceivedToCreatedLifetime = countBlikReceivedToCreated > 0
        ? (totalBlikReceivedToCreatedDuration.inSeconds /
                countBlikReceivedToCreated)
            .round()
        : 0;
    final avgTakerPaidToCreatedLifetime = countTakerPaidToCreated > 0
        ? (totalTakerPaidToCreatedDuration.inSeconds / countTakerPaidToCreated)
            .round()
        : 0;

    final avgBlikReceivedToCreatedLast7Days =
        last7DaysCountBlikReceivedToCreated > 0
            ? (last7DaysBlikReceivedToCreatedDuration.inSeconds /
                    last7DaysCountBlikReceivedToCreated)
                .round()
            : 0;
    final avgTakerPaidToCreatedLast7Days = last7DaysCountTakerPaidToCreated > 0
        ? (last7DaysTakerPaidToCreatedDuration.inSeconds /
                last7DaysCountTakerPaidToCreated)
            .round()
        : 0;

    return {
      'offers': offersJsonLast7Days, // Return only offers from the last 7 days
      'stats': {
        'lifetime': {
          'avg_time_blik_received_to_created_seconds':
              avgBlikReceivedToCreatedLifetime,
          'avg_time_taker_paid_to_created_seconds':
              avgTakerPaidToCreatedLifetime,
          'count': allSuccessfulOffers.length, // Count based on all offers
        },
        'last_7_days': {
          'avg_time_blik_received_to_created_seconds':
              avgBlikReceivedToCreatedLast7Days,
          'avg_time_taker_paid_to_created_seconds':
              avgTakerPaidToCreatedLast7Days,
          'count':
              allSuccessfulOffers // Count for last_7_days stats based on filtering all offers
                  .where((o) => o.createdAt.isAfter(sevenDaysAgo))
                  .length,
        }
      }
    };
  }

  Future<Map<String, dynamic>> initiateOfferFiat({
    required double fiatAmount,
    required String makerId,
    String? fiatCurrency,
    OfferCategory? category,
    double premiumPercent = 0,
    String? blikCode,
    String? bank,
    List<String>? banks,
    String? clientVersion,
    String? operationId,
  }) {
    var timedOut = false;
    return _initiateOfferFiat(
      fiatAmount: fiatAmount,
      makerId: makerId,
      fiatCurrency: fiatCurrency,
      category: category,
      premiumPercent: premiumPercent,
      blikCode: blikCode,
      bank: bank,
      banks: banks,
      clientVersion: clientVersion,
      operationId: operationId,
      canStartInvoice: () => !timedOut && !_shuttingDown,
    ).timeout(
      _initiateOfferDeadline,
      onTimeout: () {
        timedOut = true;
        throw TimeoutException(
          'initiate_offer exceeded the ${_initiateOfferDeadline.inSeconds}s coordinator deadline',
          _initiateOfferDeadline,
        );
      },
    );
  }

  Future<Map<String, dynamic>> _initiateOfferFiat({
    required bool Function() canStartInvoice,
    required double fiatAmount,
    required String makerId,
    String? fiatCurrency,
    OfferCategory? category,
    double premiumPercent = 0,
    String? blikCode,
    String? bank,
    List<String>? banks,
    String? clientVersion,
    String? operationId,
  }) async {
    String? fingerprint;
    if (operationId != null) {
      _validateInitiationId(operationId);
      // Fixed field order, no transient client version or changing quote/rate.
      // An ID belongs to exactly one maker intent, not just one sats amount.
      fingerprint = sha256
          .convert(utf8.encode(jsonEncode({
            'fiatAmount': fiatAmount,
            'fiatCurrency':
                (fiatCurrency ?? _paymentSystem.currency).toUpperCase(),
            'category': category?.name,
            'premiumPercent': premiumPercent,
            'blikCode': blikCode,
            'bank': bank,
            // Only multi-bank intents carry the list, so single-bank
            // fingerprints stay what older coordinators computed.
            if (banks != null && banks.isNotEmpty) 'banks': banks,
          })))
          .toString();
      final existing = await _dbService.getOfferInitiation(
          paymentSystem: _paymentSystem.id,
          makerId: makerId,
          operationId: operationId);
      if (existing != null) return _replayInitiation(existing, fingerprint);
    }
    // Resolve the currency: client-supplied, else this coordinator's method
    // currency. Reject currencies this coordinator does not serve.
    final currency = (fiatCurrency ?? _paymentSystem.currency).toUpperCase();
    if (!_supportedCurrencies.contains(currency)) {
      throw Exception(
          'Unsupported currency: $currency (supported: ${_supportedCurrencies.join(',')})');
    }
    fiatCurrency = currency;
    // Reject categories this coordinator's payment method does not serve
    // (e.g. MB WAY only supports ATM cash-out).
    if (category != null &&
        !_paymentSystem.supportedCategories.contains(category)) {
      throw Exception(
          'Unsupported category ${category.name} for ${_paymentSystem.id}');
    }
    // Resolve the payment instrument for this offer's category. Bank-scoped
    // markets (SK ATM) require the maker to pick at least one served bank up
    // front — they withdraw at that bank's ATM. A maker with several banks'
    // ATMs nearby may accept all of them; the taker's bank then decides.
    final instrument = _instrumentForCategory(category);
    final resolvedBanks = _resolveOfferBanks(bank, banks, category);
    final resolvedBank = resolvedBanks.isEmpty ? null : resolvedBanks.first;
    // Some banks cap a single cardless withdrawal below what this coordinator's
    // sats limits allow (Prima banka: 200 EUR per code). Reject here, while the
    // amount is still fiat and nothing is locked — past this point the offer
    // would fund normally and only fail at the ATM. Every accepted bank must
    // pay the amount out, since any of them may end up running the offer.
    final offerBankSpec = instrument.bankById(resolvedBank);
    for (final spec in <BankSpec?>[
      if (resolvedBanks.isEmpty) null,
      for (final id in resolvedBanks) instrument.bankById(id),
    ]) {
      if (instrument.isWithinAtmLimit(fiatAmount, bank: spec)) continue;
      // A cap can also sit on the instrument itself, so fall back to the
      // market label when the offer carries no bank.
      final capped = spec?.label ?? _paymentSystem.label;
      throw Exception('$capped pays out at most '
          '${instrument.maxAmountFor(spec)} ${_paymentSystem.currency} '
          'per cardless withdrawal; requested $fiatAmount.');
    }
    if (instrument.makerProvidesCode) {
      final normalizedCode = instrument.kind == InstrumentKind.qrPayload
          ? blikCode ?? ''
          : blikCode?.trim() ?? '';
      if (!instrument.validate(normalizedCode, bank: offerBankSpec)) {
        if (instrument.kind == InstrumentKind.qrPayload) {
          throw const FormatException('Invalid TWINT shop QR payload.');
        }
        throw Exception(
            'Invalid ${instrument.codeLabel} code. Expected exactly '
            '${instrument.codeLengthFor(offerBankSpec)} digits.');
      }
      blikCode = normalizedCode;
      if (_paymentSystem.id == 'twint' && category == OfferCategory.shop) {
        final qr = TwintShopQr.tryParse(normalizedCode)!;
        if (fiatCurrency != qr.currency || !qr.matchesAmount(fiatAmount)) {
          throw const FormatException(
              'TWINT shop QR amount must exactly match the CHF offer amount.');
        }
      }
    }
    // Clamp premium (or discount) to what this coordinator allows.
    final premium = _premiumRange.clamp(premiumPercent);
    AppLogger.info(
        'Initiating offer: fiatAmount=$fiatAmount $fiatCurrency, maker=$makerId, category=${category?.name}, premium=$premium%');
    final rate = await _getRate(fiatCurrency);
    final btcPerFiat = 1 / rate;
    final btcAmount = fiatAmount * btcPerFiat;
    // Market-value sats; range validation runs on this base amount.
    final baseSats = (btcAmount * 100000000).round();

    if (baseSats < _minAmountSats) {
      throw Exception(
          'Amount $baseSats sats is below minimum $_minAmountSats sats');
    }
    if (baseSats > _maxAmountSats) {
      throw Exception(
          'Amount $baseSats sats exceeds maximum $_maxAmountSats sats');
    }

    // Premium reduces the sats the maker locks for the same fiat amount; a
    // discount (negative premium) increases them.
    final satsAmount = PremiumRange.adjustedSats(baseSats, premium);
    // MAX_AMOUNT_SATS caps what the coordinator holds and later pays out, and
    // a discount makes that more than the base amount checked above.
    if (satsAmount > _maxAmountSats) {
      throw Exception('Amount $satsAmount sats after the ${-premium}% '
          'discount exceeds maximum $_maxAmountSats sats');
    }

    // Maker fee is charged on the original market value, unaffected by premium.
    final makerFees = OfferQuote.makerFeeSats(baseSats, _makerFeePercentage);
    final takerFees = OfferQuote.takerFeeSats(satsAmount, _takerFeePercentage);
    final totalAmountSats = satsAmount + makerFees;
    final preimage = _generatePreimage();
    final paymentHash = sha256.convert(preimage).bytes;
    final paymentHashHex = paymentHash
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join('');
    final memo =
        '${_coordinatorName} - Payment $fiatAmount $fiatCurrency reference: $paymentHashHex. This payment WILL FREEZE IN YOUR WALLET, check on BitBlik if the lock was successful. It will be unlocked (fail) unless you cheat or cancel unilaterally.';

    String holdInvoice;

    if (_paymentBackend == null) {
      AppLogger.info(
          'CRITICAL: No payment backend configured for initiateOfferFiat.');
      throw Exception("No payment backend configured to create hold invoice.");
    }

    final quote = <String, dynamic>{
      'paymentHash': paymentHashHex,
      'fiatAmount': fiatAmount,
      'fiatCurrency': fiatCurrency,
      'amountSats': satsAmount,
      'makerFees': makerFees,
      'totalAmountSats': totalAmountSats,
      'premiumPercent': premium,
      'rate': rate,
    };
    final intent = PendingOfferIntent(
      paymentHash: paymentHashHex,
      paymentSystem: _paymentSystem.id,
      expiresAt: _clock
          .now()
          .toUtc()
          .add(Duration(seconds: _pendingOfferTimeoutSeconds)),
      data: {
        'offerId': const Uuid().v4(),
        'backendType': _paymentBackendType,
        'amountSats': satsAmount,
        'makerFees': makerFees,
        'takerFees': takerFees,
        'makerId': makerId,
        'preimageHex': preimage
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join(''),
        'fiatAmount': fiatAmount,
        'fiatCurrency': fiatCurrency,
        'blikCode': blikCode,
        'category': category?.name,
        'bank': resolvedBank,
        if (resolvedBanks.length > 1) 'banks': resolvedBanks,
        'premiumPercent': premium,
        'clientVersion': clientVersion,
        if (operationId != null) 'operationId': operationId,
      },
    );
    var claimed = true;
    try {
      if (operationId == null) {
        await _dbService.savePendingOfferIntent(intent);
      } else {
        claimed = await _dbService.claimOfferInitiation(
            operationId: operationId,
            fingerprint: fingerprint!,
            intent: intent,
            quote: quote);
      }
    } catch (_) {
      throw StateError(
          'Unable to persist offer recovery data; wallet was not called');
    }
    if (!claimed) {
      final existing = await _dbService.getOfferInitiation(
          paymentSystem: _paymentSystem.id,
          makerId: makerId,
          operationId: operationId!);
      if (existing == null)
        throw StateError('Initiation claim could not be read');
      return _replayInitiation(existing, fingerprint!);
    }
    if (!canStartInvoice()) {
      // This invocation has not called the wallet, and recovery never creates
      // invoices. Deleting this unused intent is safe; failure retains it.
      await _dbService.deletePendingOfferIntent(paymentHashHex);
      throw TimeoutException('initiate_offer expired before wallet request');
    }
    _pendingOffers[paymentHashHex] = intent;
    _armPendingOfferTimeout(paymentHashHex);
    final backendResponse = await _paymentBackend!.createHoldInvoice(
        amountSats: totalAmountSats,
        memo: memo,
        paymentHashHex: paymentHashHex);
    holdInvoice = backendResponse.invoice;
    final cltvDelta = holdInvoiceCltvDelta(holdInvoice);
    if (cltvDelta == null || cltvDelta < kMinHoldCltvDelta) {
      // The wallet could return the payment in the middle of a trade. Nobody
      // has seen this invoice, so dropping the intent cannot lose a payment.
      AppLogger.severe('Refusing hold invoice with a final CLTV delta of '
          '${cltvDelta ?? 'unknown'}; at least $kMinHoldCltvDelta blocks are '
          'needed. Update or replace the $_paymentBackendType wallet.');
      await _clearPendingOffer(paymentHashHex, reason: 'hold time too short');
      unawaited(_paymentBackend!
          .cancelInvoice(paymentHashHex: paymentHashHex)
          .then<void>((_) {}, onError: (_) {}));
      throw StateError('The coordinator wallet cannot hold payments long '
          'enough for a safe trade');
    }
    if (backendResponse.paymentHash.isNotEmpty) {
      if (_paymentBackendType == 'nwc' &&
          backendResponse.paymentHash != paymentHashHex) {
        AppLogger.info(
            'NWC returned payment hash ${backendResponse.paymentHash} different from requested $paymentHashHex. Keeping the requested hash for offer lifecycle operations.');
      } else {
        if (backendResponse.paymentHash != paymentHashHex) {
          // We cannot settle a different hash with the persisted preimage.
          // Do not hand an unmanageable invoice to the maker.
          throw StateError(
              'Hold invoice backend returned an unexpected payment hash');
        }
      }
    }
    AppLogger.info('Pending offer stored for payment hash $paymentHashHex');
    if (operationId != null) {
      // Save even if the RPC already timed out. A lost response must still be
      // retrievable without sending another wallet mutation.
      await _dbService.saveOfferInitiationInvoice(paymentHashHex, holdInvoice);
      intent.data['initiationInvoiceSaved'] = true;
    }
    _startInvoiceSubscription(paymentHashHex);
    return {
      ...quote,
      'holdInvoice': holdInvoice,
    };
  }

  static void _validateInitiationId(String operationId) {
    if (!RegExp(r'^[\x21-\x7e]{1,128}$').hasMatch(operationId)) {
      throw const OfferInitiationException('INVALID_OPERATION_ID',
          'operation_id must contain 1–128 printable non-space ASCII characters');
    }
  }

  Map<String, dynamic> _replayInitiation(
      OfferInitiationReceipt receipt, String fingerprint) {
    if (receipt.fingerprint != fingerprint) {
      throw const OfferInitiationException('INITIATION_CONFLICT',
          'This operation ID was already used with different offer parameters');
    }
    final result = receipt.result;
    if (result != null) return result;
    throw const OfferInitiationException('INITIATION_PENDING',
        'Invoice creation outcome is pending or unknown; use get_offer_initiation with the same operation_id. No new invoice was created by this retry.');
  }

  /// Authenticated maker-only result retrieval. Never calls createHoldInvoice.
  Future<Map<String, dynamic>> getOfferInitiation({
    required String makerId,
    required String operationId,
  }) async {
    _validateInitiationId(operationId);
    final receipt = await _dbService.getOfferInitiation(
        paymentSystem: _paymentSystem.id,
        makerId: makerId,
        operationId: operationId);
    if (receipt == null) return {'status': 'not_found'};
    final result = receipt.result;
    return result == null
        ? {'status': 'pending', 'paymentHash': receipt.paymentHash}
        : {'status': 'ready', 'result': result};
  }

  Future<CoordinatorInfo> getCoordinatorInfo() async {
    String? version = Platform.environment['APP_VERSION'];
    if (version == null || version.isEmpty) {
      try {
        final pubspecFile = File('pubspec.yaml');
        if (await pubspecFile.exists()) {
          final yamlContent = await pubspecFile.readAsString();
          final yamlMap = loadYaml(yamlContent);
          final v = yamlMap['version'];
          if (v != null) version = v.toString();
        }
      } catch (_) {}
    }

    return CoordinatorInfo(
      name: _coordinatorName,
      reservationSeconds: _reservationSeconds,
      makerFee: _makerFeePercentage,
      takerFee: _takerFeePercentage,
      takerBondPercent: takerBondPercent,
      minAmountSats: _minAmountSats,
      maxAmountSats: _maxAmountSats,
      takerChargedAutoConfirmSeconds: _takerChargedAutoConfirmTimeoutSeconds,
      disputeEvidencePeriodSeconds: _disputeEvidencePeriodSeconds,
      maxPremiumPercent: _premiumRange.max,
      minPremiumPercent: _premiumRange.min,
      currencies: List<String>.from(_supportedCurrencies),
      outgoingPaymentTypes: [
        'bolt11',
        if (_paymentBackend case final Bolt12PaymentService bolt12
            when bolt12.isBolt12Available)
          'bolt12',
      ],
      paymentSystem: _paymentSystem.id,
      supportsTwintShopQr: _paymentSystem.id == 'twint',
      supportsOfferInitiationRecovery: true,
      // A maker can only pick several banks where there are several to pick.
      supportsMultiBankOffers: servedBanks.length > 1,
      banks: List<String>.from(_servedBanks),
      nostrNpub: null,
      icon: _coordinatorIconUrl.isNotEmpty ? _coordinatorIconUrl : null,
      version: (version != null && version.isNotEmpty) ? version : null,
      termsOfUsageNaddr:
          _termsOfUsageNaddr.isNotEmpty ? _termsOfUsageNaddr : null,
      channelLinks: _channelLinks,
      bankChannelLinks: _bankChannelLinks,
    );
  }

  // --- Other API Endpoint Logic ---

  Future<List<Offer>> getMyActiveOffers(String userPubkey) async {
    // AppLogger.info('Fetching active offers for user: $userPubkey');
    return await _dbService.getMyActiveOffers(userPubkey);
  }

  /// The offer a client that lost its local storage should resume: the newest
  /// unfinished one. A later completed trade must not hide an open dispute.
  Future<Offer?> getMyCurrentOffer(String userPubkey) async {
    final offers = await getMyActiveOffers(userPubkey);
    for (final offer in offers) {
      if (!isTerminalOffer(offer)) return offer;
    }
    return offers.isEmpty ? null : offers.first;
  }

  Future<Offer?> getOfferByPaymentHash(String paymentHash) async {
    // AppLogger.info('Fetching offer by payment hash: $paymentHash');
    return await _dbService.getOfferByPaymentHash(paymentHash);
  }

  Future<Offer?> getOfferById(String offerId) async {
    // AppLogger.info('Fetching offer by ID: $offerId', offerId: offerId);
    return await _dbService.getOfferById(offerId);
  }

  Future<List<Offer>> getDisputedOffers({
    int limit = 25,
    DateTime? beforeDisputeAt,
    DateTime? beforeCreatedAt,
    String? beforeId,
  }) =>
      _dbService.getDisputedOffers(
        limit: limit,
        beforeDisputeAt: beforeDisputeAt,
        beforeCreatedAt: beforeCreatedAt,
        beforeId: beforeId,
      );

  /// Offers that can still change state. The coordinator console uses this
  /// complete set so an operator can join a participant chat before a case
  /// reaches the explicit dispute state.
  Future<List<Offer>> getNonFinalOffers({
    int limit = 25,
    DateTime? beforeCreatedAt,
    String? beforeId,
  }) {
    final terminalStatuses = _flowEngine.definition.states.values
        .where((state) => state.terminal)
        .map((state) => state.name)
        .toList(growable: false);
    return _dbService.getOffersNotInRawStatuses(
      terminalStatuses,
      limit: limit,
      beforeCreatedAt: beforeCreatedAt,
      beforeId: beforeId,
    );
  }

  ({int makerRefundSats, int takerPayoutSats}) disputeDecisionAmounts(
    Offer offer,
  ) =>
      (
        makerRefundSats: offer.amountSats + offer.makerFees,
        takerPayoutSats: _expectedTakerNetAmountSats(offer),
      );

  Future<List<Map<String, dynamic>>> getOfferStateHistory(String offerId) =>
      _dbService.getOfferStateHistory(offerId);

  Future<Map<String, dynamic>> getPaymentDiagnostics(Offer offer) async {
    final attempts = await _dbService.getOutgoingPaymentAttempts(offer.id);
    final history = await _dbService.getOfferStateHistory(offer.id);
    final secrets = <String?>[
      offer.holdInvoicePreimage,
      offer.takerInvoice,
      offer.takerOffer,
      offer.makerRefundInvoice,
      offer.makerRefundOffer,
      for (final a in attempts) ...[
        a.preimage,
        a.payerProof,
        a.bolt11Invoice,
        a.bolt12Offer
      ],
    ];
    String? safe(String? value) =>
        value == null ? null : redactPaymentDiagnostic(value, secrets: secrets);
    final failures = <Map<String, dynamic>>[];
    for (final row in history.reversed) {
      final meta = row['metadata'];
      if (meta is Map && meta['payment_error'] is Map) {
        final error = meta['payment_error'] as Map;
        failures.add({
          'at': row['created_at'],
          'state': row['from_state'],
          'message': safe(error['message']?.toString()),
          'stack_trace': safe(error['stack_trace']?.toString()),
        });
        if (failures.length == 10) break;
      }
    }
    return {
      'retry_supported': const {
        'payingTaker',
        'takerPaymentFailed',
        'refundingMaker',
        'payingMaker'
      }.contains(offer.statusRaw),
      'processing':
          flow._runningPaymentStates.any((entry) => entry.$1 == offer.id),
      'last_error': flow._paymentErrors[offer.id] == null
          ? null
          : {
              ...flow._paymentErrors[offer.id]!,
              'message':
                  safe(flow._paymentErrors[offer.id]!['message'] as String?),
              'stack_trace': safe(
                  flow._paymentErrors[offer.id]!['stack_trace'] as String?),
            },
      'offer_error': safe(offer.takerPaymentFailureReason),
      'state_errors': failures,
      'attempts': [
        for (final a in attempts)
          {
            'id': a.id,
            'purpose': a.purpose,
            'generation': a.generation,
            'payment_type': a.paymentType.name,
            'backend_type': a.backendType,
            'state': a.state.name,
            'amount_sats': a.expectedAmountSats,
            'fee_limit_sats': a.feeLimitSats,
            'fee_paid_sats': a.feePaidSats,
            'backend_payment_id': a.backendPaymentId,
            'payment_hash': a.paymentHash,
            'failure_reason': safe(a.failureReason),
            'created_at': a.createdAt.toUtc().toIso8601String(),
            'updated_at': a.updatedAt.toUtc().toIso8601String(),
            'settled_at': a.settledAt?.toUtc().toIso8601String(),
          }
      ],
    };
  }

  Future<Offer?> getOfferDetailsForParticipant(
    String userPubkey, {
    String? offerId,
    String? paymentHash,
  }) async {
    Offer? offer;
    if (offerId != null && offerId.isNotEmpty) {
      offer = await _dbService.getOfferById(offerId);
    } else if (paymentHash != null && paymentHash.isNotEmpty) {
      offer = await _dbService.getOfferByPaymentHash(paymentHash);
    } else {
      throw ArgumentError('offerId or paymentHash is required');
    }

    if (offer == null) return null;
    if (offer.makerPubkey != userPubkey && offer.takerPubkey != userPubkey) {
      return null;
    }
    return offer;
  }
}
