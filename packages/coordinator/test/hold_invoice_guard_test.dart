import 'package:bitblik_core/core.dart';
import 'package:bitblik_coordinator/src/models/cancel_invoice_result.dart';
import 'package:bitblik_coordinator/src/models/create_hold_invoice_result.dart';
import 'package:bitblik_coordinator/src/models/invoice_status.dart';
import 'package:bitblik_coordinator/src/models/pay_invoice_result.dart';
import 'package:bitblik_coordinator/src/services/coordinator_service.dart';
import 'package:bitblik_coordinator/src/services/database_service.dart';
import 'package:bitblik_coordinator/src/services/hold_invoice_policy.dart';
import 'package:clock/clock.dart';
import 'package:mockito/mockito.dart';
import 'package:test/test.dart';

import 'hold_invoice_fixture.dart';
import 'outgoing_payment_attempt_stub.dart';
import 'test_mocks.mocks.dart';

const _maker = 'maker-pub';
const _taker = 'taker-pub';
const _coordinator = 'coordinator-pub';

void main() {
  late MockDatabaseService db;
  late MockCombinedPaymentService wallet;
  late CoordinatorService service;
  late String status;
  late int revision;
  late DateTime createdAt;
  late DateTime? settledAt;
  late List<String> path;
  late List<StateTransitionMeta> metas;
  String? failureReason;

  Offer offer() => Offer(
        stateRevision: revision,
        id: 'o1',
        amountSats: 1550,
        makerFees: 0,
        takerFees: 50,
        status: OfferStatus.unknown,
        statusRaw: status,
        fiatAmount: 10,
        fiatCurrency: 'PLN',
        createdAt: createdAt,
        makerPubkey: _maker,
        coordinatorPubkey: _coordinator,
        takerPubkey: _taker,
        takerInvoice: 'taker-invoice',
        blikCode: '123456',
        holdInvoicePaymentHash: 'hash',
        holdInvoicePreimage: 'preimage',
        settledAt: settledAt,
      );

  Future<void> start(String state, {String system = 'blik'}) async {
    status = state;
    service = CoordinatorService(
      db,
      paymentServiceForTest: wallet,
      paymentSystemIdForTest: system,
      coordinatorPubkeyForTest: _coordinator,
      clock: const Clock(),
    );
    await service.init();
    addTearDown(service.shutdown);
  }

  Future<void> sweep() async {
    await service.flow.checkHolds();
    await pumpEventQueue(times: 100);
  }

  setUp(() {
    db = MockDatabaseService();
    wallet = MockCombinedPaymentService();
    stubOutgoingPaymentAttempts(db);
    revision = 1;
    createdAt = DateTime.now().toUtc();
    settledAt = null;
    failureReason = null;
    path = [];
    metas = [];
    when(db.getOfferById('o1')).thenAnswer((_) async => offer());
    when(db.getOffersNotInRawStatuses(any)).thenAnswer((call) async =>
        (call.positionalArguments.single as List).contains(status)
            ? []
            : [offer()]);
    when(db.updateOfferRawStatusIfCurrent(
      any,
      any,
      expectedCurrentStatuses: anyNamed('expectedCurrentStatuses'),
      expectedStateRevision: anyNamed('expectedStateRevision'),
      expectedPaymentAttempt: anyNamed('expectedPaymentAttempt'),
      expectedTakerPubkey: anyNamed('expectedTakerPubkey'),
      takerPubkey: anyNamed('takerPubkey'),
      code: anyNamed('code'),
      takerInvoice: anyNamed('takerInvoice'),
      makerRefundInvoice: anyNamed('makerRefundInvoice'),
      makerRefundOffer: anyNamed('makerRefundOffer'),
      makerRefundPaymentHash: anyNamed('makerRefundPaymentHash'),
      reservedAt: anyNamed('reservedAt'),
      codeReceivedAt: anyNamed('codeReceivedAt'),
      takerChargedAt: anyNamed('takerChargedAt'),
      makerConfirmedAt: anyNamed('makerConfirmedAt'),
      settledAt: anyNamed('settledAt'),
      takerPaidAt: anyNamed('takerPaidAt'),
      disputeAt: anyNamed('disputeAt'),
      takerFees: anyNamed('takerFees'),
      takerInvoiceFees: anyNamed('takerInvoiceFees'),
      failureReason: anyNamed('failureReason'),
      clearTakerFields: anyNamed('clearTakerFields'),
      preserveCodeOnClear: anyNamed('preserveCodeOnClear'),
      bondDecision: anyNamed('bondDecision'),
      abandoned: anyNamed('abandoned'),
      transitionMeta: anyNamed('transitionMeta'),
    )).thenAnswer((call) async {
      final expected =
          call.namedArguments[#expectedCurrentStatuses] as List<String>?;
      if (expected != null && !expected.contains(status)) return false;
      revision++;
      status = call.positionalArguments[1] as String;
      path.add(status);
      settledAt = call.namedArguments[#settledAt] as DateTime? ?? settledAt;
      failureReason =
          call.namedArguments[#failureReason] as String? ?? failureReason;
      final meta = call.namedArguments[#transitionMeta] as StateTransitionMeta?;
      if (meta != null) metas.add(meta);
      return true;
    });
    when(wallet.settleInvoice(preimageHex: anyNamed('preimageHex')))
        .thenAnswer((_) async {});
    when(wallet.cancelInvoice(paymentHashHex: anyNamed('paymentHashHex')))
        .thenAnswer((_) async => const CancelInvoiceResult.cancelled());
    when(wallet.payInvoice(
      invoice: anyNamed('invoice'),
      amountSat: anyNamed('amountSat'),
      feeLimitSat: anyNamed('feeLimitSat'),
    )).thenAnswer(
        (_) async => PayInvoiceResult(paymentPreimage: 'paid', feeSat: 1));
  });

  void refuseSettle() =>
      when(wallet.settleInvoice(preimageHex: anyNamed('preimageHex')))
          .thenThrow(StateError('no held HTLC'));

  group('policy', () {
    test('reads the final CLTV delta of an invoice', () {
      expect(holdInvoiceCltvDelta(holdInvoice(cltv: 144)), 144);
      expect(holdInvoiceCltvDelta(holdInvoice(cltv: 42)), 42);
      expect(holdInvoiceCltvDelta(holdInvoice(cltv: null)), 18);
      expect(holdInvoiceCltvDelta('not-an-invoice'), isNull);
    });

    test('limits', () {
      const young = Duration.zero;
      expect(holdMustBeSecured(blocksLeft: 37, age: young), isNull);
      expect(holdMustBeSecured(blocksLeft: 36, age: young), isNotNull);
      expect(holdMustBeSecured(blocksLeft: null, age: young), isNull);
      expect(holdMustBeSecured(blocksLeft: null, age: kHoldMaxAge), isNotNull);
      expect(holdTooShortToStart(blocksLeft: 60, age: young), isNull);
      expect(holdTooShortToStart(blocksLeft: 59, age: young), isNotNull);
      expect(holdTooShortToStart(blocksLeft: null, age: kHoldMaxAgeToStart),
          isNotNull);
    });
  });

  group('offer creation', () {
    Future<Map<String, dynamic>> initiate() => service.initiateOfferFiat(
        fiatAmount: 10, makerId: _maker, fiatCurrency: 'PLN');

    for (final (name, invoice) in [
      ('42 blocks, the LDK default', holdInvoice(cltv: 42)),
      ('no delta', holdInvoice(cltv: null)),
      ('an unreadable invoice', 'lnbc_garbage'),
    ]) {
      test('refuses a wallet invoice with $name', () async {
        when(wallet.createHoldInvoice(
          amountSats: anyNamed('amountSats'),
          memo: anyNamed('memo'),
          paymentHashHex: anyNamed('paymentHashHex'),
        )).thenAnswer((call) async => CreateHoldInvoiceResult(
            invoice: invoice,
            paymentHash: call.namedArguments[#paymentHashHex] as String));
        await start('funded');
        await expectLater(
            initiate(),
            throwsA(isA<StateError>().having((e) => e.message, 'message',
                contains('cannot hold payments long enough'))));
        verify(wallet.cancelInvoice(paymentHashHex: anyNamed('paymentHashHex')))
            .called(1);
      });
    }
  });

  group('before the code is shown', () {
    for (final (name, stub) in <(String, void Function())>[
      ('canceled', () => stubHold(wallet, status: InvoiceStatus.CANCELED)),
      ('not paid', () => stubHold(wallet, status: InvoiceStatus.OPEN)),
      ('unreadable', () => stubHold(wallet, error: 'timeout')),
      (
        'near its deadline',
        () => stubHold(wallet, settleDeadline: 1059, height: 1000)
      ),
      (
        'old with no deadline',
        () {
          stubHold(wallet);
          createdAt = createdAt.subtract(kHoldMaxAgeToStart);
        }
      ),
    ]) {
      test('get_blik is refused when the hold is $name', () async {
        stub();
        await start('blikReceived');
        await expectLater(
            service.flow.handleRpc('get_blik', {'offer_id': 'o1'}, _maker),
            throwsA(isA<StateError>()));
        expect(status, 'blikReceived');
      });
    }

    test('get_blik works while enough blocks are left', () async {
      stubHold(wallet, settleDeadline: 1060, height: 1000);
      await start('blikReceived');
      final result =
          await service.flow.handleRpc('get_blik', {'offer_id': 'o1'}, _maker);
      expect(result['blik_code'], '123456');
    });
  });

  group('deadline check', () {
    test('leaves a hold with time left alone', () async {
      stubHold(wallet, settleDeadline: 1037, height: 1000);
      await start('takerCharged');
      await sweep();
      expect(path, isEmpty);
    });

    for (final state in [
      'blikSentToMaker',
      'takerCharged',
      'invalidBlik',
      'expiredSentBlik',
      'conflict',
    ]) {
      test('settles into dispute from $state', () async {
        stubHold(wallet, settleDeadline: 1036, height: 1000);
        await start(state);
        await sweep();
        expect(path, ['securingDispute', 'dispute']);
        expect(settledAt, isNotNull);
        verify(wallet.settleInvoice(preimageHex: 'preimage')).called(1);
        verifyNever(
            wallet.cancelInvoice(paymentHashHex: anyNamed('paymentHashHex')));
        expect(metas.first.extra?['hold_reason'], contains('36 blocks left'));
      });
    }

    for (final state in ['funded', 'reserved', 'blikReceived', 'expiredBlik']) {
      test('returns the unused hold from $state', () async {
        stubHold(wallet, settleDeadline: 1036, height: 1000);
        await start(state);
        await sweep();
        expect(path.first, 'expiring');
        verify(wallet.cancelInvoice(paymentHashHex: 'hash')).called(1);
        verifyNever(wallet.settleInvoice(preimageHex: anyNamed('preimageHex')));
      });
    }

    for (final (state, settles) in [
      ('reserved', true),
      ('expiredTwint', true),
      ('takerCharged', true),
      ('funded', false),
      ('invalidTwint', false),
    ]) {
      test('twint $state is ${settles ? 'settled' : 'returned'}', () async {
        stubHold(wallet, settleDeadline: 1036, height: 1000);
        await start(state, system: 'twint');
        await sweep();
        expect(path.first, settles ? 'securingDispute' : 'cancelling');
      });
    }

    test('falls back to the age when the wallet cannot be read', () async {
      when(wallet.lookupInvoice(paymentHashHex: anyNamed('paymentHashHex')))
          .thenThrow(StateError('offline'));
      await start('takerCharged');
      await sweep();
      expect(path, isEmpty);
      createdAt = createdAt.subtract(kHoldMaxAge);
      await sweep();
      expect(path, ['securingDispute', 'dispute']);
    });
  });

  group('hold already lost', () {
    test('confirming goes to dispute instead of retrying forever', () async {
      stubHold(wallet, status: InvoiceStatus.CANCELED);
      refuseSettle();
      await start('takerCharged');
      await service.flow
          .handleRpc('confirm_payment', {'offer_id': 'o1'}, _maker);
      await pumpEventQueue(times: 100);
      expect(path, ['makerConfirmed', 'dispute']);
      expect(settledAt, isNull);
      expect(failureReason, contains('returned to the maker'));
      verify(wallet.settleInvoice(preimageHex: 'preimage')).called(2);
      verifyNever(wallet.payInvoice(
        invoice: anyNamed('invoice'),
        amountSat: anyNamed('amountSat'),
        feeLimitSat: anyNamed('feeLimitSat'),
      ));
    });

    test('is noticed by the check without anyone confirming', () async {
      stubHold(wallet, status: InvoiceStatus.CANCELED);
      refuseSettle();
      await start('takerCharged');
      await sweep();
      expect(path, ['securingDispute', 'dispute']);
      expect(settledAt, isNull);
    });

    test('a wrong "canceled" does not lose a hold that still settles',
        () async {
      stubHold(wallet, status: InvoiceStatus.CANCELED);
      await start('takerCharged');
      await sweep();
      expect(path, ['securingDispute', 'dispute']);
      expect(settledAt, isNotNull);
    });

    test('an unreachable wallet is retried, not given up', () async {
      stubHold(wallet, error: 'timeout');
      refuseSettle();
      await start('takerCharged');
      await service.flow
          .handleRpc('confirm_payment', {'offer_id': 'o1'}, _maker);
      await pumpEventQueue(times: 100);
      expect(path, ['makerConfirmed']);
    });

    test('a ruling for the maker pays nothing', () async {
      stubHold(wallet, status: InvoiceStatus.CANCELED);
      await start('dispute');
      await service.flow.handleRpc(
          'resolve_dispute_refund_maker', {'offer_id': 'o1'}, _coordinator);
      await pumpEventQueue(times: 100);
      expect(path, ['cancelled']);
      expect(metas.single.extra?['decision_amount_sats'], 0);
    });

    test('a ruling for the maker waits while the hold state is unknown',
        () async {
      stubHold(wallet, error: 'timeout');
      await start('dispute');
      await expectLater(
          service.flow.handleRpc(
              'resolve_dispute_refund_maker', {'offer_id': 'o1'}, _coordinator),
          throwsA(isA<StateError>()));
      expect(path, isEmpty);
    });
  });
}
