import 'dart:async';

import 'package:bitblik_coordinator/src/models/cancel_invoice_result.dart';
import 'package:bitblik_coordinator/src/models/invoice_status.dart';
import 'package:bitblik_coordinator/src/models/payment_status.dart';
import 'package:bitblik_coordinator/src/services/nwc_service.dart';
import 'package:bitblik_coordinator/src/services/relay_reachability.dart';
import 'package:bolt11_decoder/bolt11_decoder.dart';
import 'package:mockito/mockito.dart';
import 'package:ndk/domain_layer/usecases/nwc/nwc_notification.dart';
import 'package:ndk/ndk.dart';
import 'package:ndk_core/domain_layer/usecases/nwc/responses/nwc_response.dart';
import 'package:test/test.dart';

const _invoice = 'lnbc1test';
const _paymentHash =
    '1f68b05c0c5d7cd1bb356de77f38a18a4ceff4a48c51c30460e71bb9be1ed2a7';

LookupInvoiceResponse _lookup({
  String type = 'outgoing',
  String? state,
  int? settledAt,
  int? settleDeadline,
  String preimage = '',
  int feesPaid = 0,
}) =>
    LookupInvoiceResponse.deserialize({
      'result_type': 'lookup_invoice',
      'result': {
        'type': type,
        'invoice': _invoice,
        'state': state,
        'description': '',
        'description_hash': '',
        'preimage': preimage,
        'payment_hash': _paymentHash,
        'amount': 61073000,
        'fees_paid': feesPaid,
        'created_at': 1789652559,
        'expires_at': 1792244559,
        'settled_at': settledAt,
        'settle_deadline': settleDeadline,
      },
    });

class _StubConnection extends Fake implements NwcConnection {
  @override
  Set<String> get permissions => {
        'make_hold_invoice',
        'settle_hold_invoice',
        'cancel_hold_invoice',
        'pay_invoice',
        'lookup_invoice',
      };

  @override
  GetInfoResponse? get info => null;

  @override
  NostrWalletConnectUri get uri => NostrWalletConnectUri.parseConnectionUri(
      'nostr+walletconnect://$_paymentHash?relay=wss://example.com&secret=$_paymentHash');

  @override
  Stream<NwcNotification> get holdInvoiceStateStream => const Stream.empty();
}

class _StubNwc extends Fake implements Nwc {
  LookupInvoiceResponse response = _lookup();
  Object? lookupError;
  PayInvoiceResponse? paymentResponse;
  Object? paymentError;
  int? maxFeeMsat;
  String? lookedUpInvoice;
  int? holdInvoiceExpiry;
  final List<String> connectedTo = [];
  Object? connectError;
  NwcResponse cancelResponse = NwcResponse(resultType: 'cancel_hold_invoice');
  int? holdInvoiceCltvDelta;

  @override
  Future<NwcConnection> connect(
    String uri, {
    bool doGetInfoMethod = false,
    bool requireGetInfoResponse = false,
    bool useETagForEachRequest = false,
    bool ignoreCapabilitiesCheck = false,
    Function(String?)? onError,
    Duration? timeout,
  }) async {
    connectedTo.add(uri);
    if (connectError != null) throw connectError!;
    return _StubConnection();
  }

  @override
  Future<NwcResponse> cancelHoldInvoice(
    NwcConnection connection, {
    required String paymentHash,
    Duration? timeout,
  }) async =>
      cancelResponse;

  @override
  Future<PayInvoiceResponse> payInvoice(
    NwcConnection connection, {
    required String invoice,
    int? maxFeeMsat,
    Duration? timeout,
  }) async {
    this.maxFeeMsat = maxFeeMsat;
    if (paymentResponse != null) return paymentResponse!;
    if (paymentError != null) throw paymentError!;
    throw Exception(
        'error pay_invoice code: INTERNAL ldk-server reported payment failure');
  }

  @override
  Future<MakeInvoiceResponse> makeHoldInvoice(
    NwcConnection connection, {
    required int amountSats,
    String? description,
    String? descriptionHash,
    int? expiry,
    required String paymentHash,
    int? minCltvExpiryDelta,
    Duration? timeout,
  }) async {
    holdInvoiceExpiry = expiry;
    holdInvoiceCltvDelta = minCltvExpiryDelta;
    return MakeInvoiceResponse(
      type: 'incoming',
      invoice: _invoice,
      description: description ?? '',
      descriptionHash: '',
      preimage: '',
      paymentHash: paymentHash,
      amountMsat: amountSats * 1000,
      feesPaid: 0,
      createdAt: 0,
      resultType: 'make_hold_invoice',
    );
  }

  @override
  Future<LookupInvoiceResponse> lookupInvoice(
    NwcConnection connection, {
    String? paymentHash,
    String? invoice,
  }) async {
    lookedUpInvoice = invoice;
    if (lookupError != null) throw lookupError!;
    return response;
  }

  @override
  Future<void> disconnect(NwcConnection connection) async {}
}

class _StubNdk extends Fake implements Ndk {
  _StubNdk(this.nwc);

  @override
  final Nwc nwc;
}

void main() {
  test('recognizes NDK NOT_FOUND wallet replies only', () {
    expect(
        NwcService.isNwcNotFoundError(Exception(
            'error lookup_invoice code: NOT_FOUND The transaction requested was not found')),
        isTrue);
    expect(
        NwcService.isNwcNotFoundError(
            Exception('error lookup_invoice code: INTERNAL timeout')),
        isFalse);
    expect(
        NwcService.isNwcNotFoundError(TimeoutException('NOT_FOUND')), isFalse);
  });

  late _StubNwc nwc;
  late NwcService service;

  setUp(() async {
    nwc = _StubNwc();
    service = NwcService(nwcUri: 'test', ndk: _StubNdk(nwc));
    await service.connect();
  });

  tearDown(() async => service.disconnect());

  group('fee limit of a BOLT11 payment', () {
    test('is sent to the wallet in msats', () async {
      nwc.paymentResponse = PayInvoiceResponse(
          preimage: _paymentHash, resultType: 'pay_invoice', feesPaid: 928000);
      final result =
          await service.payInvoice(invoice: _invoice, feeLimitSat: 928);
      expect(nwc.maxFeeMsat, 928000);
      expect(result.status, PaymentStatus.SUCCEEDED);
      expect(result.feeSat, 928);
    });

    test('is left out when there is none', () async {
      await service.payInvoice(invoice: _invoice);
      expect(nwc.maxFeeMsat, isNull);
    });

    test('a payment above it still counts as paid', () async {
      nwc.paymentResponse = PayInvoiceResponse(
          preimage: _paymentHash, resultType: 'pay_invoice', feesPaid: 1245000);
      final result =
          await service.payInvoice(invoice: _invoice, feeLimitSat: 928);
      expect(result.status, PaymentStatus.SUCCEEDED);
      expect(result.feeSat, 1245);
    });

    test('no route within it is a definite failure', () async {
      nwc.paymentError = Exception(
          'error pay_invoice code: FEE_LIMIT_EXCEEDED no route within max_fee');
      final result =
          await service.payInvoice(invoice: _invoice, feeLimitSat: 928);
      expect(result.status, PaymentStatus.FAILED);
    });

    for (final error in <Object>[
      Exception('error pay_invoice code: PAYMENT_FAILED RetriesExhausted'),
      Exception(
          'error pay_invoice code: INTERNAL error x code: FEE_LIMIT_EXCEEDED'),
      'Timed out while executing NWC request pay_invoice',
    ]) {
      test('leaves the outcome unknown after "$error"', () async {
        nwc.paymentError = error;
        final result =
            await service.payInvoice(invoice: _invoice, feeLimitSat: 928);
        expect(result.status, PaymentStatus.UNKNOWN);
      });
    }
  });

  test('new hold invoices expire after one hour', () async {
    await service.createHoldInvoice(
        amountSats: 1000, memo: 'test', paymentHashHex: _paymentHash);
    expect(nwc.holdInvoiceExpiry, 3600);
  });

  test('a hold invoice can expire sooner', () async {
    await service.createHoldInvoice(
        amountSats: 1000,
        memo: 'test',
        paymentHashHex: _paymentHash,
        expiry: const Duration(minutes: 4));
    expect(nwc.holdInvoiceExpiry, 240);
  });

  test('tells a cancellation in progress from a failed one', () async {
    nwc.cancelResponse
      ..errorCode = 'TEMPORARILY_UNAVAILABLE'
      ..errorMessage = 'awaits confirmation';
    await expectLater(service.cancelInvoice(paymentHashHex: _paymentHash),
        throwsA(isA<InvoiceCancelPending>()));
    nwc.cancelResponse.errorCode = 'INTERNAL';
    await expectLater(service.cancelInvoice(paymentHashHex: _paymentHash),
        throwsA(isNot(isA<InvoiceCancelPending>())));
  });

  group('wallet relays', () {
    const up = 'wss://up.example';
    const down = 'wss://down.example';
    const uri = 'nostr+walletconnect://$_paymentHash'
        '?relay=wss%3A%2F%2Fup.example&relay=wss%3A%2F%2Fdown.example'
        '&secret=$_paymentHash&lud16=me%40example.com';
    late Set<String> online;
    late NwcService wallet;

    setUp(() {
      online = {up};
      wallet = NwcService(
        nwcUri: uri,
        ndk: _StubNdk(nwc),
        reachability: RelayReachability(
          retryDelay: Duration.zero,
          canConnect: (url) async => online.contains(url),
        ),
      );
      nwc.connectedTo.clear();
    });

    test('an unreachable one is not used', () async {
      await wallet.connect();
      final used =
          NostrWalletConnectUri.parseConnectionUri(nwc.connectedTo.single);
      expect(used.relays, [up]);
      expect(used.walletPubkey, _paymentHash);
      expect(used.secret, _paymentHash);
      expect(used.lud16, 'me@example.com');
    });

    test('all stay when every one or none is reachable', () async {
      online = {};
      await wallet.connect();
      online = {up, down};
      await wallet.connect();
      expect(nwc.connectedTo, [uri, uri]);
    });

    test('are checked again after a failed connection', () async {
      nwc.connectError = StateError('no wallet');
      await expectLater(wallet.connect(), throwsStateError);
      nwc.connectError = null;
      online = {up, down};
      await wallet.connect();
      expect(nwc.connectedTo.last, uri);
    });
  });

  test('asks the wallet for a hold long enough for a trade', () async {
    await service.createHoldInvoice(
        amountSats: 1000, memo: 'test', paymentHashHex: _paymentHash);
    expect(nwc.holdInvoiceCltvDelta, 144);
  });

  test('reports the settle deadline of an accepted hold', () async {
    nwc.response =
        _lookup(type: 'incoming', state: 'accepted', settleDeadline: 980676);
    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);
    expect(result.status, InvoiceStatus.ACCEPTED);
    expect(result.settleDeadline, 980676);
  });

  test('does not treat an unpaid pending incoming invoice as accepted',
      () async {
    nwc.response = _lookup(type: 'incoming', state: 'pending');

    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

    expect(result.status, InvoiceStatus.OPEN);
  });

  test('recovers an accepted hold invoice from its settlement deadline',
      () async {
    nwc.response = _lookup(
      type: 'incoming',
      state: 'pending',
      settleDeadline: 1789652619,
    );

    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

    expect(result.status, InvoiceStatus.ACCEPTED);
  });

  for (final deadline in <int?>[null, 900000]) {
    test('recovers explicit accepted state with deadline $deadline', () async {
      nwc.response = _lookup(
        type: 'incoming',
        state: 'accepted',
        settleDeadline: deadline,
      );

      final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

      expect(result.status, InvoiceStatus.ACCEPTED);
    });
  }

  for (final deadline in [0, 900000]) {
    test('expired hold with deadline $deadline is not proof of cancellation',
        () async {
      // Affected Alby versions return this for both held and canceled invoices.
      nwc.response = _lookup(
        type: 'incoming',
        state: 'expired',
        settleDeadline: deadline,
      );

      final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

      expect(result.status, InvoiceStatus.UNKNOWN);
      expect(result.hasAmbiguousHoldExpiry, isTrue);
    });
  }

  test('expired invoice without a hold deadline remains canceled', () async {
    nwc.response = _lookup(type: 'incoming', state: 'expired');

    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

    expect(result.status, InvoiceStatus.CANCELED);
    expect(result.hasAmbiguousHoldExpiry, isFalse);
  });

  test('explicit cancellation remains terminal with a hold deadline', () async {
    nwc.response = _lookup(
      type: 'incoming',
      state: 'canceled',
      settleDeadline: 900000,
    );

    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

    expect(result.status, InvoiceStatus.CANCELED);
  });

  test('settlement evidence takes precedence over accepted state', () async {
    nwc.response = _lookup(
      type: 'incoming',
      state: 'accepted',
      settleDeadline: 900000,
      settledAt: 1789652606,
    );

    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

    expect(result.status, InvoiceStatus.SETTLED);
  });

  test('expiry with settlement evidence never authorizes hold cleanup',
      () async {
    nwc.response = _lookup(
      type: 'incoming',
      state: 'expired',
      settleDeadline: 900000,
      settledAt: 1789652606,
    );

    final result = await service.lookupInvoice(paymentHashHex: _paymentHash);

    expect(result.hasAmbiguousHoldExpiry, isFalse);
  });

  for (final code in ['INTERNAL', 'OTHER', 'NOT_FOUND', 'PAYMENT_FAILED']) {
    test('returned $code error cannot authorize replacement', () async {
      nwc.paymentResponse =
          PayInvoiceResponse(resultType: 'pay_invoice', feesPaid: 0)
            ..errorCode = code
            ..errorMessage = 'Wallet response lost';
      final result = await service.payInvoice(invoice: _invoice);
      expect(result.status, PaymentStatus.UNKNOWN);
      expect(result.paymentError, contains(code));
    });
  }

  test('reconciles an ambiguous NWC error as a confirmed outgoing failure',
      () async {
    final submitted = await service.payInvoice(invoice: _invoice);
    expect(submitted.status, PaymentStatus.UNKNOWN);

    nwc.response = _lookup(state: 'failed');
    final result = await service.reconcileOutgoingPayment(invoice: _invoice);

    expect(nwc.lookedUpInvoice, _invoice);
    expect(result?.status, PaymentStatus.FAILED);
    expect(result?.paymentId, _paymentHash);
    expect(result?.paymentError, contains('failed'));
  });

  for (final state in [null, 'pending', 'expired', 'unknown']) {
    test('does not infer failure from unsettled outgoing state $state',
        () async {
      nwc.response = _lookup(state: state);
      expect(await service.reconcileOutgoingPayment(invoice: _invoice), isNull);
    });
  }

  test('does not treat an incoming failed invoice as an outgoing failure',
      () async {
    nwc.response = _lookup(type: 'incoming', state: 'failed');
    expect(await service.reconcileOutgoingPayment(invoice: _invoice), isNull);
  });

  test('settlement evidence takes precedence and preserves fees and proof',
      () async {
    nwc.response = _lookup(
      state: 'failed',
      settledAt: 1789652606,
      preimage: 'proof',
      feesPaid: 18125,
    );
    final result = await service.reconcileOutgoingPayment(invoice: _invoice);
    expect(result?.status, PaymentStatus.SUCCEEDED);
    expect(result?.paymentPreimage, 'proof');
    expect(result?.feeSat, 18);
  });

  test('lookup errors remain ambiguous', () async {
    nwc.lookupError = TimeoutException('lookup timed out');
    expect(await service.reconcileOutgoingPayment(invoice: _invoice), isNull);
  });
  // 2026-12-08 on maralto: the taker's invoice expired before the payout ran.
  // Alby Hub refused it pre-flight ("this invoice has expired") and kept no
  // record, so every lookup said NOT_FOUND and the payout was retried forever
  // instead of failing over to a fresh invoice.
  group('wallet has no record of the payment', () {
    const realInvoice =
        'lnbc15u1p3xnhl2pp5jptserfk3zk4qy42tlucycrfwxhydvlemu9pqr93tuzlv9cc7g3sdqsvfhkcap3xyhx7un8cqzpgxqzjcsp5f8c52y2stc300gl6s4xswtjpc37hrnnr3c9wvtgjfuvqmpm35evq9qyyssqy4lgd8tj637qcjp05rdpxxykjenthxftej7a2zzmwrmrl70fyj9hvj0rewhzj7jfyuwkwcg9g2jpwtk3wkjtwnkdks84hsnu8xps5vsq4gj5hs';
    final req = Bolt11PaymentRequest(realInvoice);
    final createdAt = req.timestamp.toInt();
    final expirySeconds = req.tags
        .where((tag) => tag.type == 'expiry' && tag.data is num)
        .map((tag) => (tag.data as num).toInt())
        .followedBy([3600]).first;
    DateTime at(int seconds) =>
        DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    final longExpired = createdAt + expirySeconds + 600;
    final notFound = Exception(
        'error lookup_invoice code: NOT_FOUND The transaction requested was not found');

    Future<NwcService> serviceAt(int seconds) async {
      final s = NwcService(
          nwcUri: 'test', ndk: _StubNdk(nwc), now: () => at(seconds));
      await s.connect();
      return s;
    }

    test('an expired invoice can never be sent, so the payout failed',
        () async {
      nwc.lookupError = notFound;
      final s = await serviceAt(longExpired);
      final result = await s.reconcileOutgoingPayment(invoice: realInvoice);
      expect(result?.status, PaymentStatus.FAILED);
      expect(result?.paymentError, contains('expired'));
    });

    test('a returned NOT_FOUND error code fails an expired invoice too',
        () async {
      nwc.response = _lookup()
        ..errorCode = 'NOT_FOUND'
        ..errorMessage = 'not found';
      final s = await serviceAt(longExpired);
      final result = await s.reconcileOutgoingPayment(invoice: realInvoice);
      expect(result?.status, PaymentStatus.FAILED);
    });

    test('a live or just-expired invoice stays unresolved', () async {
      nwc.lookupError = notFound;
      for (final now in [createdAt + 60, createdAt + expirySeconds + 1]) {
        final s = await serviceAt(now);
        expect(await s.reconcileOutgoingPayment(invoice: realInvoice), isNull);
      }
    });

    test('other lookup errors never fail an expired invoice', () async {
      nwc.lookupError = TimeoutException('lookup timed out');
      final s = await serviceAt(longExpired);
      expect(await s.reconcileOutgoingPayment(invoice: realInvoice), isNull);
    });
  });
}
