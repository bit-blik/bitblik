import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:bolt11_decoder/bolt11_decoder.dart';
import 'package:convert/convert.dart'; // Added for hex
import 'package:crypto/crypto.dart'; // For sha256 if used directly
import 'package:ndk/domain_layer/usecases/nwc/nwc_notification.dart';
// NDK imports
import 'package:ndk/ndk.dart';
import 'package:bitblik_core/core.dart';

import '../models/cancel_invoice_result.dart';
import '../models/create_hold_invoice_result.dart';
import '../models/invoice_details.dart'; // Added import
import '../models/invoice_status.dart';
import '../models/invoice_update.dart';
import '../models/pay_invoice_result.dart';
import '../models/pay_offer_result.dart';
import '../models/bolt12_offer_info.dart';
import '../models/payment_status.dart';
// Import the interface
import 'hold_invoice_policy.dart';
import 'payment_service.dart';
import 'relay_reachability.dart';
import 'bolt12_offer_parser.dart';
import '../logging/app_logger.dart';

bool hasSafeNwcBolt12Capability({
  required bool recoveryEnabled,
  required String network,
  required Set<String> advertisedMethods,
}) =>
    recoveryEnabled &&
    const {'mainnet', 'testnet', 'signet', 'regtest'}.contains(network) &&
    advertisedMethods.contains('pay') &&
    advertisedMethods.contains('list_transactions');

bool nwcBolt12RecoveryEnabled(String? configuredValue) => !const {
      '0',
      'false',
      'no'
    }.contains((configuredValue ?? '').trim().toLowerCase());

/// Service to interact with Nostr Wallet Connect (NWC) for hold invoices.
class NwcService implements PaymentService, Bolt12PaymentService {
  static const Duration _makeHoldInvoiceTimeout = Duration(seconds: 10);
  static const Duration _holdInvoiceExpiry = Duration(hours: 1);

  final String _nwcUri;

  /// Timeout for the NWC `pay_invoice` request. NDK defaults to a mere 5s,
  /// which is far too short for real Lightning routing/settlement and causes
  /// legitimate taker payments to spuriously time out.
  static const Duration _payInvoiceTimeout = Duration(seconds: 60);

  /// After this long past an invoice's expiry, a wallet that has no record of
  /// paying it can no longer start or complete the payment.
  static const Duration _expiredSendGrace = Duration(minutes: 5);

  final DateTime Function() _now;

  /// When set, wallet relays that fail their connection check are left out.
  final RelayReachability? _reachability;

  late final Ndk _ndk; // NDK instance managed by the service
  late final Nwc321Client _nwc321;
  NwcConnection? _nwcConnection;
  final bool enableBolt12Recovery;
  bool _isBolt12Available = false;
  String _network = 'mainnet';

  final StreamController<InvoiceUpdate> _invoiceSubscriptionController =
      StreamController<InvoiceUpdate>.broadcast();
  StreamSubscription? _internalNwcNotificationSubscription;

  NwcService({
    required String nwcUri,
    this.enableBolt12Recovery = true,
    Ndk? ndk,
    Nwc321Client? nwc321,
    DateTime Function()? now,
    RelayReachability? reachability,
  })  : _nwcUri = nwcUri,
        _reachability = reachability,
        _now = now ?? DateTime.now {
    _ndk = ndk ??
        Ndk(
          NdkConfig(
            cache: MemCacheManager(),
            eventVerifier: Bip340EventVerifier(),
            bootstrapRelays: const [],
            useRequestPipeline: false,
            // NWC is another long-lived relay connection owned by the coordinator.
            // Avoid retaining native WebSocket compression state here as well.
            webSocketCompression: false,
          ),
        );
    _nwc321 = nwc321 ?? Nwc321Client(_ndk);
  }

  @override
  Future<void> connect(
      {bool doGetInfoMethod = true, Function(String?)? onError}) async {
    // If _nwcConnection is not null, it implies a connection attempt was made.
    // NDK's connect method should handle re-initialization or throw if called inappropriately.
    if (_nwcConnection != null) {
      AppLogger.info(
          'NWC Service: _nwcConnection object exists. Assuming NDK connect handles this or will refresh.');
      // To ensure a completely fresh connection, one might explicitly disconnect first:
      // await disconnect();
      // _nwcConnection = null;
      // However, for now, we assume NDK's connect() is robust enough or that
      // if _nwcConnection is non-null, it's in a usable state or connect() will rectify.
      // If issues persist with re-connection, uncommenting the disconnect lines might be necessary.
    }
    try {
      AppLogger.info('NWC Service: Connecting to configured wallet...');
      _nwcConnection = await _ndk.nwc.connect(
        await _reachableUri(),
        doGetInfoMethod: doGetInfoMethod,
        onError: onError ??
            (error) {
              AppLogger.info('NWC Service: Connection error: $error');
              _nwcConnection = null; // Ensure _nwcConnection is null on error
              throw Exception('NWC Connection failed: $error');
            },
      );

      // After NDK's connect, _nwcConnection should be non-null if successful.
      // NDK's connect method itself is expected to throw on critical failure.
      if (_nwcConnection == null) {
        // This case implies NDK's connect returned null without throwing, which is unexpected
        // if it's designed to throw on failure.
        throw Exception(
            'NWC Connection failed: _nwcConnection is null after connect call.');
      }
      if (!_nwcConnection!.permissions.contains("make_hold_invoice") ||
          !_nwcConnection!.permissions.contains("settle_hold_invoice") ||
          !_nwcConnection!.permissions.contains("cancel_hold_invoice")) {
        throw Exception(
            'NWC Connection failed: make_hold_invoice, settle_hold_invoice & cancel_hold_invoice permission needed. Make sure to use a NWC wallet provider that supports these permissions like Alby Hub >= 1.18.0');
      }

      _network = _nwcConnection!.info?.network.plaintext ?? 'mainnet';
      final advertised = <String>{
        ..._nwcConnection!.permissions,
        ...?_nwcConnection!.info?.methods,
      };
      _isBolt12Available = hasSafeNwcBolt12Capability(
        recoveryEnabled: enableBolt12Recovery,
        network: _network,
        advertisedMethods: advertised,
      );
      AppLogger.info(
        'NWC Service: BOLT12 payouts '
        '${_isBolt12Available ? 'enabled' : 'disabled'} '
        '(recovery=${enableBolt12Recovery ? 'enabled' : 'disabled'}, '
        'network=$_network, pay=${advertised.contains('pay')}, '
        'list_transactions=${advertised.contains('list_transactions')}).',
      );

      AppLogger.info(
          'NWC Service: Connected successfully to wallet: ${_nwcConnection?.uri.walletPubkey}.');
      _subscribeToInternalNwcNotifications();
    } catch (e) {
      AppLogger.info('NWC Service: Failed to connect: $e');
      _nwcConnection =
          null; // Ensure _nwcConnection is null on any exception during connect
      // A relay left out may be the one we need: check again on the next try.
      _reachability?.forget(_uriRelays());
      rethrow;
    }
  }

  List<String> _uriRelays() => NostrWalletConnectUri.parseConnectionUri(_nwcUri)
      .relays
      .map(Uri.decodeFull)
      .toList();

  /// The connection string without unreachable relays: NDK sends every request
  /// to all relays in it, and tries to connect again each time. When none is
  /// reachable they all stay, as there is no other way to the wallet.
  Future<String> _reachableUri() async {
    final reachability = _reachability;
    if (reachability == null) return _nwcUri;
    final relays = _uriRelays();
    await reachability.check(relays);
    final usable = reachability.usable(relays);
    if (usable.isEmpty || usable.length == relays.length) return _nwcUri;
    AppLogger.warning('Could not connect to wallet relays '
        '${relays.where((r) => !usable.contains(r)).toList()}; not using them '
        'until the next restart.');
    final uri = NostrWalletConnectUri.parseConnectionUri(_nwcUri);
    return NostrWalletConnectUri(
      walletPubkey: uri.walletPubkey,
      relays: usable,
      secret: uri.secret,
      lud16: uri.lud16,
    ).toUri();
  }

  void _subscribeToInternalNwcNotifications() {
    _internalNwcNotificationSubscription?.cancel();
    _internalNwcNotificationSubscription =
        _nwcConnection?.holdInvoiceStateStream.listen(
      (NwcNotification notification) {
        AppLogger.info(
            'NWC Service: Internal NWC Notification: ${notification.notificationType} for hash ${notification.paymentHash}');
        final paymentHash = notification.paymentHash;
        if (paymentHash == null) return;
        InvoiceStatus status; // Use InvoiceStatus from interface
        // Assuming notification.notificationType is a String.
        // NwcNotification.kHoldInvoiceAccepted is assumed to be a valid string constant.
        // For settled and canceled, using string literals as constants are not found.
        switch (notification.notificationType) {
          case NwcNotification
                .kHoldInvoiceAccepted: // Assumed valid and a string
            status = InvoiceStatus.ACCEPTED; // Use InvoiceStatus from interface
            break;
          case "holdInvoiceSettled": // Using string literal
            status = InvoiceStatus.SETTLED; // Use InvoiceStatus from interface
            break;
          case "holdInvoiceCanceled": // Using string literal
            status = InvoiceStatus.CANCELED; // Use InvoiceStatus from interface
            break;
          default:
            status = InvoiceStatus.UNKNOWN; // Use InvoiceStatus from interface
        }
        _invoiceSubscriptionController
            .add(InvoiceUpdate(paymentHash: paymentHash, status: status));
      },
      onError: (error) {
        AppLogger.info(
            'NWC Service: Error on internal NWC notification stream: $error');
        _invoiceSubscriptionController.addError(error);
      },
      onDone: () {
        AppLogger.info(
            'NWC Service: Internal NWC notification stream completed.');
      },
    );
  }

  @override
  Future<void> disconnect() async {
    AppLogger.info('NWC Service: Disconnecting...');
    await _internalNwcNotificationSubscription?.cancel();
    // Do not close _invoiceSubscriptionController here, its lifecycle is managed by its listeners.
    if (_nwcConnection != null) {
      // No .isConnected check
      await _ndk.nwc.disconnect(_nwcConnection!);
    }
    _nwcConnection = null;
    _isBolt12Available = false;
    // _ndk.destroy(); // NDK instance might be shared or have a longer lifecycle.
    // Consider if NDK should be destroyed here or managed externally.
    // For now, let's assume NDK is managed at a higher level or NwcService is a singleton.
    AppLogger.info('NWC Service: Disconnected.');
  }

  @override
  Future<CreateHoldInvoiceResult> createHoldInvoice({
    required int amountSats,
    required String memo, // NWC uses 'description'
    required String paymentHashHex,
    Duration? expiry,
  }) async {
    if (_nwcConnection == null) {
      // No .isConnected check
      throw Exception('NWC Service: Not connected.');
    }
    AppLogger.info('NWC Service: Creating hold invoice.');
    try {
      // NWC's makeHoldInvoice uses 'description' not 'memo'
      final response = await _ndk.nwc.makeHoldInvoice(
        _nwcConnection!,
        amountSats: amountSats,
        paymentHash: paymentHashHex,
        description: memo, // Use memo as description
        expiry: (expiry ?? _holdInvoiceExpiry).inSeconds,
        // A wallet may ignore this; the coordinator checks the invoice itself.
        minCltvExpiryDelta: kMinHoldCltvDelta,
        timeout: _makeHoldInvoiceTimeout,
      );
      if (response.errorCode != null) {
        throw Exception(
            'NWC Error creating hold invoice: ${response.errorCode} - ${response.errorMessage}');
      }
      AppLogger.info('NWC Service: Hold invoice created.');
      return CreateHoldInvoiceResult(
        invoice: response.invoice,
        paymentHash: response.paymentHash, // Prefer response hash if available
      );
    } catch (e) {
      AppLogger.info('NWC Service: Error in createHoldInvoice: $e');
      rethrow;
    }
  }

  @override
  Stream<InvoiceUpdate> subscribeToInvoiceUpdates(
      {required String paymentHashHex}) {
    if (_nwcConnection == null) {
      // No .isConnected check
      // Or connect if not connected? For now, require prior connection.
      throw Exception(
          'NWC Service: Not connected. Cannot subscribe to invoice updates.');
    }
    AppLogger.info(
        'NWC Service: Subscribing to invoice updates for $paymentHashHex');
    // Filter the broadcast stream for the specific payment hash
    return _invoiceSubscriptionController.stream
        .where((data) => data.paymentHash == paymentHashHex);
  }

  @override
  Future<void> settleInvoice({required String preimageHex}) async {
    if (_nwcConnection == null) {
      throw Exception('NWC Service: Not connected.');
    }
    AppLogger.info('NWC Service: Settling hold invoice.');
    try {
      final response = await _ndk.nwc.settleHoldInvoice(
        _nwcConnection!,
        preimage: preimageHex,
      );
      if (response.errorCode != null) {
        throw Exception(
            'NWC Error settling hold invoice: ${response.errorCode} - ${response.errorMessage}');
      }
      AppLogger.info('NWC Service: Hold invoice settled successfully.');
    } catch (e) {
      AppLogger.info('NWC Service: Error in settleHoldInvoice: $e');
      rethrow;
    }
  }

  @override
  Future<CancelInvoiceResult> cancelInvoice(
      {required String paymentHashHex}) async {
    if (_nwcConnection == null) {
      throw Exception('NWC Service: Not connected.');
    }
    AppLogger.info(
        'NWC Service: Canceling hold invoice with paymentHash: $paymentHashHex');
    try {
      final response = await _ndk.nwc.cancelHoldInvoice(
        _nwcConnection!,
        paymentHash: paymentHashHex,
      );
      if (response.errorCode != null) {
        if (response.errorCode == 'NOT_FOUND') {
          AppLogger.info(
              'NWC Service: Hold invoice already missing for paymentHash: $paymentHashHex');
          return const CancelInvoiceResult.alreadyMissing();
        }
        if (response.errorCode == 'TEMPORARILY_UNAVAILABLE') {
          throw InvoiceCancelPending(paymentHashHex);
        }
        throw Exception(
            'NWC Error canceling hold invoice: ${response.errorCode} - ${response.errorMessage}');
      }
      AppLogger.info('NWC Service: Hold invoice canceled successfully.');
      return const CancelInvoiceResult.cancelled();
    } on InvoiceCancelPending {
      rethrow; // Expected; the caller tries again.
    } catch (e) {
      AppLogger.info('NWC Service: Error in cancelHoldInvoice: $e');
      rethrow;
    }
  }

  @override
  Future<PayInvoiceResult> payInvoice({
    required String invoice,
    int? amountSat, // NWC doesn't typically use this for BOLT11 with amount
    // Sent as `max_fee` (nostr-protocol/nips#2444). Wallets without support
    // are expected to ignore it and use their own limit.
    int? feeLimitSat,
  }) async {
    if (_nwcConnection == null) {
      throw Exception('NWC Service: Not connected.');
    }
    if (!isBolt11(invoice)) {
      return PayInvoiceResult(
        status: PaymentStatus.FAILED,
        paymentError: 'payInvoice accepts BOLT11 invoices only',
      );
    }
    AppLogger.info('NWC Service: Paying BOLT11 invoice.');
    try {
      final response = await _ndk.nwc.payInvoice(
        _nwcConnection!,
        invoice: invoice,
        maxFeeMsat: feeLimitSat == null ? null : feeLimitSat * 1000,
        timeout: _payInvoiceTimeout,
      );

      if (response.errorCode != null) {
        AppLogger.info(
            'NWC Service: Error paying invoice: ${response.errorCode} - ${response.errorMessage}');
        return PayInvoiceResult(
          // An RPC error is not authoritative outgoing-payment history.
          // In particular INTERNAL/timeout errors may follow wallet acceptance.
          status: PaymentStatus.UNKNOWN,
          paymentError: // Use paymentError
              '${response.errorCode}: ${response.errorMessage ?? "Unknown NWC error"}',
        );
      }

      AppLogger.info(
          'NWC Service: Invoice paid successfully; fees: ${response.feesPaid} msat.');
      if (feeLimitSat != null && response.feesPaid > feeLimitSat * 1000) {
        AppLogger.warning(
            'NWC Service: The wallet paid more than the fee limit of $feeLimitSat sats; it does not seem to support max_fee.');
      }
      return PayInvoiceResult(
        status: PaymentStatus.SUCCEEDED,
        paymentPreimage: response.preimage,
        // NWC reports fees_paid in msats; PayInvoiceResult.feeSat is in sats.
        feeSat: (response.feesPaid / 1000).round(),
      );
    } catch (e) {
      AppLogger.info('NWC Service: Exception in payInvoice: $e');
      return PayInvoiceResult(
        // Any other error may follow wallet acceptance, so the outcome stays
        // unknown until the wallet's history tells.
        status: isNwcFeeLimitError(e)
            ? PaymentStatus.FAILED
            : PaymentStatus.UNKNOWN,
        paymentError: e.toString(),
      );
    }
  }

  // sendPaymentStream method is now removed.

  // --- Original NWC specific methods (can be kept if needed for other purposes) ---
  // For example, if CoordinatorService or other parts of the app used these directly.
  // For now, we assume the interface methods are sufficient.

  /// Disconnects from the NWC provider and cleans up NDK resources.
  /// This is a more complete dispose if NwcService owns the NDK instance.
  Future<void> disposeNdk() async {
    await disconnect(); // Disconnects NWC connection
    await _ndk.destroy(); // Destroys the NDK instance
    AppLogger.info('NWC Service: NDK instance disposed.');
  }

  /// Checks if the service is currently connected to an NWC provider.
  /// Relies on _nwcConnection being non-null as an indicator that a connection
  /// attempt was made and did not result in _nwcConnection being nullified by an error.
  /// NDK's connect() method should throw if a connection cannot be established.
  bool get isConnected => _nwcConnection != null;

  /// Provides direct access to the NWC connection object if needed for advanced use cases.
  NwcConnection? get rawConnection => _nwcConnection;

  // Helper methods like generatePreimage, calculatePaymentHash, bytesToHex
  // can be moved to PaymentBackendInterface as static methods if they are generic enough
  // or kept here if specific to NWC's typical usage patterns.
  // For now, PaymentBackendInterface has its own hexToBytes.
  // These could be removed if not used elsewhere after refactoring.
  static Uint8List generatePreimage() {
    final random = Random.secure();
    return Uint8List.fromList(
        List<int>.generate(32, (_) => random.nextInt(256)));
  }

  static String calculatePaymentHash(Uint8List preimage) {
    final paymentHashBytes = sha256.convert(preimage).bytes;
    return hex.encode(paymentHashBytes);
  }

  static String bytesToHex(Uint8List bytes) {
    return hex.encode(bytes);
  }

  @override
  Future<int?> getBlockHeight() async {
    if (_nwcConnection == null) throw Exception('NWC Service: Not connected.');
    final info = await _ndk.nwc
        .getInfo(_nwcConnection!, timeout: const Duration(seconds: 8));
    return info.blockHeight;
  }

  @override
  Future<InvoiceDetails> lookupInvoice({required String paymentHashHex}) async {
    if (_nwcConnection == null) {
      throw Exception('NWC Service: Not connected.');
    }
    try {
      // The NDK's lookupInvoice returns a response object (e.g. NwcPayInvoiceResponse or LookupInvoiceResponse)
      // which should have top-level fields like errorCode, errorMessage, and then specific invoice fields.
      final nwcResponse = await _ndk.nwc.lookupInvoice(
        _nwcConnection!,
        paymentHash: paymentHashHex,
      );

      if (nwcResponse.errorCode != null) {
        AppLogger.info(
            'NWC Service: Error looking up invoice ${nwcResponse.paymentHash}: ${nwcResponse.errorCode} - ${nwcResponse.errorMessage}');
        return InvoiceDetails(
          paymentHash: nwcResponse.paymentHash,
          error:
              '${nwcResponse.errorCode}: ${nwcResponse.errorMessage ?? "Unknown NWC error"}',
          notFound: nwcResponse.errorCode == 'NOT_FOUND',
        );
      }

      // Determine status from the explicit NWC state first, then fall back.
      InvoiceStatus? status;
      if (nwcResponse.state == 'expired' &&
          nwcResponse.settleDeadline != null) {
        // Some Alby versions report both held and canceled invoices as expired
        // after BOLT11 expiry, retaining the deadline in either case.
        status = InvoiceStatus.UNKNOWN;
      } else if (nwcResponse.state == 'expired' ||
          nwcResponse.state == 'canceled') {
        status = InvoiceStatus.CANCELED;
      } else if (nwcResponse.settledAt != null && nwcResponse.settledAt! > 0) {
        status = InvoiceStatus.SETTLED;
      } else if (nwcResponse.state == 'accepted' ||
          (nwcResponse.state == 'pending' &&
              nwcResponse.settleDeadline != null &&
              nwcResponse.settleDeadline! > 0)) {
        // NIP-47 reports accepted holds explicitly. Keep pending + deadline
        // as a compatibility fallback.
        status = InvoiceStatus.ACCEPTED;
      } else {
        status = InvoiceStatus.OPEN; // Default to OPEN if not settled
      }
      // NWC `lookup_invoice` doesn't have a direct 'status' field like LND.
      // It's inferred. `type` ("incoming"/"outgoing") is more direct.

      return InvoiceDetails(
        paymentHash: nwcResponse.paymentHash,
        type: nwcResponse.type, // NDK should provide this from the NWC response
        invoice: nwcResponse.invoice,
        description: nwcResponse.description,
        descriptionHash: nwcResponse.descriptionHash,
        preimage: nwcResponse.preimage,
        amountMsat: nwcResponse.amount, // Assuming NDK returns it in msat
        feesPaidMsat: nwcResponse.feesPaid, // Assuming NDK returns it in msat
        createdAt: nwcResponse.createdAt,
        expiresAt: nwcResponse.expiresAt,
        settledAt: nwcResponse.settledAt,
        settleDeadline: nwcResponse.settleDeadline,
        // metadata: nwcResponse.metadata, // Removed as NWC response doesn't have this directly
        status: status, // Inferred status
        hasAmbiguousHoldExpiry: nwcResponse.state == 'expired' &&
            nwcResponse.settleDeadline != null &&
            (nwcResponse.settledAt == null || nwcResponse.settledAt! <= 0),
      );
    } catch (e) {
      AppLogger.info(
          'NWC Service: Exception in lookupInvoice for $paymentHashHex: $e');
      return InvoiceDetails(
        paymentHash: paymentHashHex,
        error: 'Exception during NWC lookupInvoice: ${e.toString()}',
        // NDK reports wallet error replies only as exception text.
        notFound: isNwcNotFoundError(e),
      );
    }
  }

  static final _nwcNotFound = RegExp(r'\bcode: NOT_FOUND\b');

  /// Whether [error] is the wallet's NIP-47 NOT_FOUND reply. NDK raises
  /// wallet error replies as `Exception('error <method> code: <CODE> ...')`.
  static bool isNwcNotFoundError(Object error) =>
      _nwcNotFound.hasMatch(error.toString());

  static final _nwcFeeLimitExceeded =
      RegExp(r'^Exception: error \S+ code: FEE_LIMIT_EXCEEDED\b');

  /// Whether [error] is the wallet's FEE_LIMIT_EXCEEDED reply: no route fit
  /// `max_fee` and nothing was sent. Anchored, so that the text of another
  /// error can never make a payment count as failed.
  static bool isNwcFeeLimitError(Object error) =>
      _nwcFeeLimitExceeded.hasMatch(error.toString());

  @override
  Future<PayInvoiceResult?> reconcileOutgoingPayment(
      {required String invoice}) async {
    if (_nwcConnection == null) {
      AppLogger.info('NWC Service: reconcileOutgoingPayment: not connected.');
      return null;
    }
    AppLogger.info('NWC Service: Reconciling outgoing payment via lookup...');
    try {
      // Look up by the BOLT11 invoice itself. Settlement can resolve an
      // ambiguous pay_invoice error, as can an explicit outgoing failure.
      final response = await _ndk.nwc.lookupInvoice(
        _nwcConnection!,
        invoice: invoice,
      );

      if (response.errorCode != null) {
        AppLogger.info(
            'NWC Service: reconcileOutgoingPayment lookup error: ${response.errorCode} - ${response.errorMessage}');
        if (response.errorCode == 'NOT_FOUND') {
          return _failedIfExpiredUnsent(invoice);
        }
        // Other errors do not prove whether an outgoing payment completed.
        return null;
      }

      final settled = response.settledAt != null && response.settledAt! > 0;
      if (settled) {
        AppLogger.info('NWC Service: reconciliation found SETTLED payment.');
        return PayInvoiceResult(
          status: PaymentStatus.SUCCEEDED,
          paymentId: response.paymentHash,
          paymentPreimage:
              (response.preimage?.isEmpty ?? true) ? null : response.preimage,
          // NWC reports fees in msats; PayInvoiceResult.feeSat is in sats.
          feeSat: (response.feesPaid / 1000).round(),
        );
      }

      // A missing settlement timestamp alone does not prove failure. In
      // particular, incoming invoice expiry must not authorize another payout.
      if (response.type == 'outgoing' && response.state == 'failed') {
        AppLogger.info('NWC Service: reconciliation found FAILED outgoing '
            'payment ${response.paymentHash}.');
        return PayInvoiceResult(
          status: PaymentStatus.FAILED,
          paymentId: response.paymentHash,
          paymentError: 'Wallet confirmed outgoing payment failed',
        );
      }

      AppLogger.info('NWC Service: reconciliation: payment unresolved '
          '(type=${response.type}, state=${response.state}, '
          'settledAt=${response.settledAt}).');
      return null;
    } catch (e) {
      AppLogger.info('NWC Service: Exception in reconcileOutgoingPayment: $e');
      // NDK raises the wallet's NOT_FOUND reply as an exception.
      if (isNwcNotFoundError(e)) return _failedIfExpiredUnsent(invoice);
      return null;
    }
  }

  /// The wallet has no record of paying [invoice]. While the invoice is
  /// still payable that proves nothing, but once it has expired (beyond a
  /// grace period) the wallet refuses to send it and nothing can be in
  /// flight, so the payout has definitively failed. Left unknown it was
  /// retried forever instead of asking the taker for a fresh invoice.
  PayInvoiceResult? _failedIfExpiredUnsent(String invoice) {
    final Bolt11PaymentRequest request;
    try {
      request = Bolt11PaymentRequest(invoice);
    } catch (_) {
      return null;
    }
    var expirySeconds = 3600; // BOLT 11 default
    String? paymentHash;
    for (final tag in request.tags) {
      if (tag.type == 'expiry' && tag.data is num) {
        expirySeconds = (tag.data as num).toInt();
      } else if (tag.type == 'payment_hash' && tag.data is String) {
        paymentHash = tag.data as String;
      }
    }
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(
        (request.timestamp.toInt() + expirySeconds) * 1000,
        isUtc: true);
    if (!_now().toUtc().isAfter(expiresAt.add(_expiredSendGrace))) {
      return null;
    }
    AppLogger.warning('NWC Service: wallet has no payment for expired invoice '
        '$paymentHash; marking the payout failed.');
    return PayInvoiceResult(
      status: PaymentStatus.FAILED,
      paymentId: paymentHash,
      paymentError: 'Invoice expired before the wallet sent the payment.',
    );
  }

  @override
  bool get isBolt12Available => _isBolt12Available;

  @override
  Future<Bolt12OfferInfo> decodeOffer({required String offer}) async {
    if (!_isBolt12Available) {
      throw StateError('NWC BOLT12 is not available for this wallet');
    }
    return Bolt12OfferParser(expectedNetwork: _network).decode(offer);
  }

  @override
  Future<PayOfferResult> payOffer({
    required String offer,
    required int amountSat,
    int? feeLimitSat,
    required String paymentAttemptId,
  }) async {
    final connection = _nwcConnection;
    if (amountSat <= 0) {
      return const PayOfferResult(
        status: PaymentStatus.FAILED,
        paymentError: 'BOLT12 payment amount must be positive',
      );
    }
    if (connection == null || !_isBolt12Available) {
      return const PayOfferResult(
        status: PaymentStatus.FAILED,
        paymentError: 'NWC BOLT12 is unavailable',
      );
    }
    final info = await decodeOffer(offer: offer);
    if (info.isExpired) {
      return const PayOfferResult(
        status: PaymentStatus.FAILED,
        paymentError: 'BOLT12 offer is expired',
      );
    }
    final expectedAmountMsat = amountSat * 1000;
    final paidAmountMsat = info.amountMsat ?? expectedAmountMsat;
    if (info.amountMsat != null &&
        (info.amountMsat! < (amountSat - 100) * 1000 ||
            info.amountMsat! > (amountSat + 10) * 1000)) {
      return PayOfferResult(
        status: PaymentStatus.FAILED,
        paymentError:
            'BOLT12 offer amount ${info.amountMsat} msat does not match $expectedAmountMsat msat',
      );
    }

    final token = paymentAttemptId.replaceAll('-', '');
    final shortToken = token.length <= 12 ? token : token.substring(0, 12);
    final createdAt = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    try {
      final response = await _nwc321.pay(
        connection,
        payment: bip321ForBolt12Offer(info.normalized),
        amountMsat: info.isVariableAmount ? expectedAmountMsat : null,
        maxFeeMsat: feeLimitSat == null ? null : feeLimitSat * 1000,
        payerNote: 'BitBlik payout $shortToken',
        metadata: {
          'bitblik_attempt': paymentAttemptId,
          'bitblik_offer_id': info.offerId,
          'bitblik_amount_msat': paidAmountMsat,
          'bitblik_created_at': createdAt,
        },
        timeout: _payInvoiceTimeout,
      );
      if (response.instructionType != 'bolt12' ||
          response.amountMsat != paidAmountMsat) {
        return PayOfferResult(
          status: PaymentStatus.UNKNOWN,
          paymentId: response.transactionId,
          paymentError: 'Wallet returned inconsistent NWC-321 payment details',
        );
      }
      return _mapNwc321Payment(
        state: response.state,
        paymentId: response.transactionId,
        preimage: response.preimage,
        payerProof: response.payerProof,
        feesPaidMsat: response.feesPaidMsat,
        failureReason: response.failureReason,
      );
    } on Nwc321Exception catch (e) {
      const definitiveCodes = {
        'BAD_REQUEST',
        'UNSUPPORTED_PAYMENT_INSTRUCTION',
        'UNSUPPORTED_NETWORK',
        'PAYMENT_FAILED',
        'FEE_LIMIT_EXCEEDED',
        'NOT_IMPLEMENTED',
      };
      return PayOfferResult(
        status: definitiveCodes.contains(e.code)
            ? PaymentStatus.FAILED
            : PaymentStatus.UNKNOWN,
        paymentError: e.toString(),
      );
    } catch (e) {
      // A timeout is indeterminate: the wallet may have paid after receiving
      // the request. The durable attempt must reconcile and must not resend.
      return PayOfferResult(
        status: PaymentStatus.UNKNOWN,
        paymentError: e.toString(),
      );
    }
  }

  @override
  Future<PayOfferResult?> reconcileOutgoingOffer({
    required String offer,
    required String paymentAttemptId,
    String? paymentId,
  }) async {
    final connection = _nwcConnection;
    if (connection == null || !_isBolt12Available) return null;
    try {
      final info = await decodeOffer(offer: offer);
      final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      final earliest = now - const Duration(days: 30).inSeconds;
      final token = paymentAttemptId.replaceAll('-', '');
      final shortToken = token.length <= 12 ? token : token.substring(0, 12);
      final expectedNote = 'BitBlik payout $shortToken';
      final transactions = <Map<String, dynamic>>[];
      for (var offset = 0; offset < 1000; offset += 100) {
        final page = await _nwc321.listTransactions(
          connection,
          from: earliest,
          limit: 100,
          offset: offset,
        );
        transactions.addAll(page);
        if (page.length < 100) break;
      }
      final matches = transactions.where((transaction) {
        if (transaction['type'] != 'outgoing') return false;
        // Payment records name it payment_type; only the reply to pay is sure to
        // have instruction_type.
        final paymentType =
            transaction['instruction_type'] ?? transaction['payment_type'];
        if (paymentType != 'bolt12') return false;
        final id = transaction['transaction_id']?.toString();
        final metadata = transaction['metadata'];
        final attempt =
            metadata is Map ? metadata['bitblik_attempt']?.toString() : null;
        final idMatches = paymentId != null && id == paymentId;
        final attemptMatches = attempt == paymentAttemptId;
        if (!idMatches && !attemptMatches) return false;

        if (metadata is Map) {
          final metadataOfferId = metadata['bitblik_offer_id']?.toString();
          if (metadataOfferId != null && metadataOfferId != info.offerId) {
            return false;
          }
          final metadataAmount = metadata['bitblik_amount_msat'];
          final transactionAmount = transaction['amount'];
          if (metadataAmount is num &&
              transactionAmount is num &&
              metadataAmount.toInt() != transactionAmount.toInt()) {
            return false;
          }
        }
        final transactionAmount = (transaction['amount'] as num?)?.toInt();
        if (transactionAmount == null || transactionAmount <= 0) return false;
        if (info.amountMsat != null && transactionAmount != info.amountMsat) {
          return false;
        }
        final createdAt = (transaction['created_at'] as num?)?.toInt();
        if (createdAt == null ||
            createdAt < earliest ||
            createdAt > now + 300) {
          return false;
        }
        final payerNote = transaction['payer_note']?.toString();
        if (payerNote != null && payerNote != expectedNote) return false;
        return true;
      }).toList();
      if (matches.length != 1) return null;
      final transaction = matches.single;
      return _mapNwc321Payment(
        state: transaction['state']?.toString() ?? 'pending',
        paymentId: transaction['transaction_id']?.toString() ?? paymentId,
        preimage: transaction['preimage']?.toString(),
        payerProof: transaction['payer_proof']?.toString(),
        feesPaidMsat: (transaction['fees_paid'] as num?)?.toInt(),
        failureReason: transaction['failure_reason']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  PayOfferResult _mapNwc321Payment({
    required String state,
    String? paymentId,
    String? preimage,
    String? payerProof,
    int? feesPaidMsat,
    String? failureReason,
  }) {
    final status = switch (state) {
      'settled' => PaymentStatus.SUCCEEDED,
      'failed' => PaymentStatus.FAILED,
      'pending' => PaymentStatus.PENDING,
      _ => PaymentStatus.UNKNOWN,
    };
    return PayOfferResult(
      status: status,
      paymentId: paymentId,
      paymentPreimage: preimage,
      payerProof: payerProof,
      feeSat: feesPaidMsat == null ? null : (feesPaidMsat / 1000).round(),
      paymentError: status == PaymentStatus.FAILED ? failureReason : null,
    );
  }
}
