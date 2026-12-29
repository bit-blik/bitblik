import 'dart:async';
import 'dart:math';

import 'package:bitblik_coordinator/src/environment.dart';
import 'package:bitblik_coordinator/src/models/cancel_invoice_result.dart';
import 'package:bitblik_coordinator/src/models/create_hold_invoice_result.dart';
import 'package:bitblik_coordinator/src/models/invoice_details.dart';
import 'package:bitblik_coordinator/src/models/invoice_status.dart';
import 'package:bitblik_coordinator/src/models/invoice_update.dart';
import 'package:bitblik_coordinator/src/models/pay_invoice_result.dart';
import 'package:bitblik_coordinator/src/models/rpc_exception.dart';
import 'package:bitblik_coordinator/src/models/taker_bond.dart';
import 'package:bitblik_coordinator/src/models/taker_trust.dart';
import 'package:bitblik_coordinator/src/services/coordinator_service.dart';
import 'package:bitblik_coordinator/src/services/database_service.dart';
import 'package:bitblik_coordinator/src/services/payment_service.dart';
import 'package:bitblik_core/core.dart';
import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../test/hold_invoice_fixture.dart';

const _maker = 'maker-pub';
const _coordinator = 'coordinator-pub';
const _bondParams = {'taker_bond_v1': true, 'twint_shop_qr_v1': true};

/// Arbitrary, for these tests only.
const _trust = TakerTrust(trades: 4, makers: 3, days: 50);
const _trustedTrades = [('a', 1), ('b', 2), ('c', 3), ('a', 4)];

/// 5% of this is 1500 sats, the amount of a `lnbc15u` invoice.
const _offerSats = 30000;

/// A wallet with real hold-invoice rules: a hold ends either settled or
/// canceled, never both.
class _Wallet implements PaymentService {
  final Map<String, InvoiceStatus> holds = {};
  final Map<String, StreamController<InvoiceUpdate>> _updates = {};
  final List<String> paid = [];
  final Map<String, int> amounts = {};
  final Map<String, Duration?> expiries = {};
  bool cancelFails = false;
  bool cancelPending = false;
  bool settleFails = false;
  Future<void> Function()? beforeCreate;
  int _seed = 1;

  static String hashOf(String preimageHex) => sha256.convert([
        for (var i = 0; i < preimageHex.length; i += 2)
          int.parse(preimageHex.substring(i, i + 2), radix: 16)
      ]).toString();

  void pay(String hash) {
    expect(holds[hash], InvoiceStatus.OPEN);
    holds[hash] = InvoiceStatus.ACCEPTED;
    _updates[hash]
        ?.add(InvoiceUpdate(paymentHash: hash, status: InvoiceStatus.ACCEPTED));
  }

  @override
  Future<CreateHoldInvoiceResult> createHoldInvoice(
      {required int amountSats,
      required String memo,
      required String paymentHashHex,
      Duration? expiry}) async {
    final before = beforeCreate;
    beforeCreate = null;
    await before?.call();
    holds[paymentHashHex] = InvoiceStatus.OPEN;
    amounts[paymentHashHex] = amountSats;
    expiries[paymentHashHex] = expiry;
    return CreateHoldInvoiceResult(
        invoice: holdInvoice(seed: _seed++ % 31 + 1),
        paymentHash: paymentHashHex);
  }

  @override
  Future<CancelInvoiceResult> cancelInvoice(
      {required String paymentHashHex}) async {
    if (cancelFails) throw StateError('wallet offline');
    if (cancelPending) throw InvoiceCancelPending(paymentHashHex);
    if (holds[paymentHashHex] == InvoiceStatus.SETTLED) {
      throw StateError('already settled');
    }
    holds[paymentHashHex] = InvoiceStatus.CANCELED;
    return const CancelInvoiceResult.cancelled();
  }

  @override
  Future<void> settleInvoice({required String preimageHex}) async {
    if (settleFails) throw StateError('wallet offline');
    final hash = hashOf(preimageHex);
    if (holds[hash] != InvoiceStatus.ACCEPTED) throw StateError('not held');
    holds[hash] = InvoiceStatus.SETTLED;
  }

  @override
  Future<InvoiceDetails> lookupInvoice(
          {required String paymentHashHex}) async =>
      InvoiceDetails(
          paymentHash: paymentHashHex, status: holds[paymentHashHex]);

  @override
  Stream<InvoiceUpdate> subscribeToInvoiceUpdates(
          {required String paymentHashHex}) =>
      (_updates[paymentHashHex] ??= StreamController.broadcast()).stream;

  @override
  Future<PayInvoiceResult> payInvoice(
      {required String invoice, int? amountSat, int? feeLimitSat}) async {
    paid.add(invoice);
    return PayInvoiceResult(paymentPreimage: 'paid', feeSat: 1);
  }

  @override
  Future<PayInvoiceResult?> reconcileOutgoingPayment(
          {required String invoice}) async =>
      null;

  @override
  Future<int?> getBlockHeight() async => null;
  @override
  Future<void> connect() async {}
  @override
  Future<void> disconnect() async {}
}

/// Only a disposable local database; no wallet, relay or production services.
void main() {
  late DatabaseService db;
  late _Wallet wallet;
  late CoordinatorService service;
  late DateTime Function() now;

  Future<void> start(
      {String system = 'blik', TakerTrust? trust = _trust}) async {
    service = CoordinatorService(db,
        paymentServiceForTest: wallet,
        paymentSystemIdForTest: system,
        takerTrustForTest: trust,
        coordinatorPubkeyForTest: _coordinator,
        clock: Clock(() => now()));
    await service.init();
    addTearDown(service.shutdown);
  }

  setUp(() async {
    final env = loadEnvironment();
    expect(env['DB_HOST'], '127.0.0.1');
    expect(env['DB'], 'payment_safety_test');
    db = DatabaseService();
    await db.connect();
    db.recordStateHistory = true;
    addTearDown(db.disconnect);
    wallet = _Wallet();
    now = DateTime.now;
  });

  Future<Offer> fund(
      {String maker = _maker, String? code, OfferCategory? category}) async {
    final preimage = [
      for (var i = 0; i < 32; i++)
        Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')
    ].join();
    final hash = _Wallet.hashOf(preimage);
    wallet.holds[hash] = InvoiceStatus.ACCEPTED;
    final offer = Offer(
      id: const Uuid().v4(),
      amountSats: _offerSats,
      makerFees: 0,
      takerFees: 0,
      status: OfferStatus.funded,
      statusRaw: 'funded',
      fiatAmount: 100,
      fiatCurrency: 'PLN',
      createdAt: now().toUtc(),
      makerPubkey: maker,
      coordinatorPubkey: _coordinator,
      holdInvoicePaymentHash: hash,
      holdInvoicePreimage: preimage,
      blikCode: code,
      blikReceivedAt: code == null ? null : now().toUtc(),
      category: category,
    );
    await db.createOffer(offer);
    return offer;
  }

  Future<void> completeTrades(String taker, List<(String, int)> trades) async {
    for (final (maker, daysAgo) in trades) {
      final offer = await fund(maker: maker);
      expect(
          await db.updateOfferRawStatusIfCurrent(offer.id, 'takerPaid',
              takerPubkey: taker,
              takerPaidAt:
                  DateTime.now().toUtc().subtract(Duration(days: daysAgo))),
          isTrue);
    }
  }

  Future<bool> needsBond(String taker) => db.takerNeedsBond(taker, _trust);

  Future<Map<String, dynamic>> rpc(String method, Offer offer, String who,
          [Map<String, dynamic> params = const {}]) =>
      service.flow.handleRpc(method, {'offer_id': offer.id, ...params}, who);

  Future<String> requestBond(Offer offer, String taker) async {
    final answer = await rpc(kRpcReserveOffer, offer, taker, _bondParams);
    expect(answer['bond_required'], isTrue);
    return (answer['taker_bond'] as Map)['payment_hash'] as String;
  }

  Future<String> status(Offer offer) async =>
      (await db.getOfferById(offer.id))!.statusRaw;

  Future<void> eventually(Future<Object?> Function() read, Object? expected) =>
      Future.doWhile(() async {
        if (await read() == expected) return false;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return true;
      }).timeout(const Duration(seconds: 5),
          onTimeout: () async => expect(await read(), expected));

  Future<void> bondBecomes(String hash, TakerBondState state) =>
      eventually(() async => (await db.getTakerBond(hash))!.state, state);

  /// Reserve with a paid bond.
  Future<String> reserve(Offer offer, String taker) async {
    final hash = await requestBond(offer, taker);
    wallet.pay(hash);
    await eventually(() => status(offer), 'reserved');
    expect((await db.getTakerBond(hash))!.state, TakerBondState.held);
    return hash;
  }

  /// Let the current state's timeout pass.
  Future<void> timeout(Duration elapsed) async {
    final base = DateTime.now().add(elapsed);
    now = () => base;
    await service.flow.recoverTimers();
  }

  Future<void> submitCode(Offer offer, String taker) =>
      rpc(kRpcSubmitBlik, offer, taker, {
        'blik_code': '${100000 + Random().nextInt(899999)}',
        'taker_invoice': holdInvoice(hrp: 'lnbc300u', seed: 7),
      });

  Future<(Offer, String, String)> disputed({bool holdLost = false}) async {
    final taker = const Uuid().v4();
    final offer = await fund();
    final hash = await reserve(offer, taker);
    await submitCode(offer, taker);
    await rpc(kRpcGetBlik, offer, _maker);
    await rpc(kRpcMarkBlikInvalid, offer, _maker);
    if (holdLost) {
      wallet.holds[offer.holdInvoicePaymentHash!] = InvoiceStatus.CANCELED;
    }
    await timeout(const Duration(minutes: 31));
    await eventually(() => status(offer), 'dispute');
    return (offer, taker, hash);
  }

  group('who needs a bond', () {
    test('takers with the configured track record do not', () async {
      final taker = const Uuid().v4();
      expect(await needsBond(taker), isTrue);
      await completeTrades(taker, [('a', 45), ('b', 40), ('c', 20)]);
      expect(await needsBond(taker), isTrue);
      await completeTrades(taker, [('a', 1)]);
      expect(await needsBond(taker), isFalse);

      await start();
      final offer = await fund();
      final answer = await rpc(kRpcReserveOffer, offer, taker);
      expect(answer['status'], 'reserved');
      expect(answer.containsKey('bond_required'), isFalse);
    });

    test('without a complete setting everybody needs one', () async {
      await start(trust: null);
      final taker = const Uuid().v4();
      await completeTrades(taker, _trustedTrades);
      final answer =
          await rpc(kRpcReserveOffer, await fund(), taker, _bondParams);
      expect(answer['bond_required'], isTrue);
    });

    test('too few makers, or trades that are too old, do not count', () async {
      final fewMakers = const Uuid().v4();
      await completeTrades(
          fewMakers, [('a', 1), ('a', 2), ('b', 30), ('b', 3)]);
      expect(await needsBond(fewMakers), isTrue);
      final old = const Uuid().v4();
      await completeTrades(old, [('a', 1), ('b', 2), ('c', 3), ('b', 60)]);
      expect(await needsBond(old), isTrue);
    });

    test('a recent dispute requires a bond again, unless the taker won',
        () async {
      Future<String> experienced() async {
        final taker = const Uuid().v4();
        await completeTrades(taker, [('a', 1), ('b', 2), ('c', 3), ('d', 4)]);
        expect(await needsBond(taker), isFalse);
        return taker;
      }

      Future<void> dispute(String taker, String outcome, int daysAgo) async {
        final offer = await fund();
        expect(
            await db.updateOfferRawStatusIfCurrent(offer.id, outcome,
                takerPubkey: taker,
                takerPaidAt:
                    outcome == 'takerPaid' ? DateTime.now().toUtc() : null,
                disputeAt:
                    DateTime.now().toUtc().subtract(Duration(days: daysAgo))),
            isTrue);
      }

      for (final (outcome, expected) in [
        ('dispute', true),
        ('refundingMaker', true),
        ('refundedMaker', true),
        ('cancelled', true),
        ('payingTaker', false),
        ('takerPaymentFailed', false),
        ('takerPaid', false),
      ]) {
        final taker = await experienced();
        await dispute(taker, outcome, 45);
        expect(await needsBond(taker), expected, reason: outcome);
      }
      // Winning one does not make up for another.
      final both = await experienced();
      await dispute(both, 'refundedMaker', 10);
      await dispute(both, 'takerPaid', 5);
      expect(await needsBond(both), isTrue);
      final longAgo = await experienced();
      await dispute(longAgo, 'refundedMaker', 60);
      expect(await needsBond(longAgo), isFalse);
    });

    test('an app without bond support is told to update', () async {
      await start();
      final offer = await fund();
      await expectLater(
          rpc(kRpcReserveOffer, offer, 'old-app'),
          throwsA(isA<RpcException>().having((e) => e.message, 'message',
              'Please update the app. You now need a 5% bond.')));
      expect(await status(offer), 'funded');
    });
  });

  group('abandoned reservations', () {
    Future<String> trusted() async {
      final taker = const Uuid().v4();
      await completeTrades(taker, _trustedTrades);
      expect(await needsBond(taker), isFalse);
      return taker;
    }

    Future<void> tradeAfterwards(String taker) async {
      for (final (maker, _) in _trustedTrades) {
        final offer = await fund(maker: maker);
        await db.updateOfferRawStatusIfCurrent(offer.id, 'takerPaid',
            takerPubkey: taker,
            takerPaidAt:
                DateTime.now().toUtc().add(const Duration(minutes: 1)));
      }
    }

    test('canceling costs a trusted taker their exemption', () async {
      await start(system: 'twint');
      final taker = await trusted();
      final offer = await fund(code: '54321', category: OfferCategory.online);
      final params = {
        ..._bondParams,
        'taker_invoice': holdInvoice(hrp: 'lnbc300u', seed: 9),
      };
      final first = await rpc(kRpcReserveOffer, offer, taker, params);
      expect(first['status'], 'reserved');
      await rpc(kRpcCancelReservation, offer, taker);
      final again = await rpc(kRpcReserveOffer, offer, taker, params);
      expect(again['bond_required'], isTrue);
      expect(await status(offer), 'funded');

      await tradeAfterwards(taker);
      expect(await needsBond(taker), isFalse);
    });

    test('so does letting the time run out', () async {
      await start();
      final taker = await trusted();
      final offer = await fund();
      await rpc(kRpcReserveOffer, offer, taker);
      await timeout(const Duration(seconds: 70));
      await eventually(() => status(offer), 'funded');
      expect(await needsBond(taker), isTrue);
    });

    test('not when the maker never fetched the code', () async {
      await start();
      final taker = await trusted();
      final offer = await fund();
      await rpc(kRpcReserveOffer, offer, taker);
      await submitCode(offer, taker);
      await timeout(const Duration(minutes: 3));
      await eventually(() => status(offer), 'funded');
      expect(await needsBond(taker), isFalse);
    });

    test('not when the operator returns the bond in a review', () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await reserve(offer, taker);
      await submitCode(offer, taker);
      await rpc(kRpcGetBlik, offer, _maker);
      await rpc(kRpcMarkBlikInvalid, offer, _maker);
      await rpc(kRpcCancelReservation, offer, taker);
      await completeTrades(taker, _trustedTrades);
      expect(await needsBond(taker), isTrue);
      await service.flow.bonds.requestReview(
          offer.id, taker, {'payment_hash': hash, 'note': 'old code'});
      expect(await needsBond(taker), isTrue);
      await service.flow.bonds
          .resolveReview({'payment_hash': hash, 'decision': 'return'});
      expect(await needsBond(taker), isFalse);
    });
  });

  group('TWINT: the maker does not answer', () {
    Future<Offer> reported(String taker, {bool deposit = false}) async {
      final offer = await fund(code: '54321', category: OfferCategory.online);
      final answer = await rpc(kRpcReserveOffer, offer, taker, {
        ..._bondParams,
        'taker_invoice': holdInvoice(
            hrp: 'lnbc300u',
            seed: 32 + Random().nextInt(1 << 29),
            createdAt: now()),
      });
      if (deposit) {
        wallet.pay((answer['taker_bond'] as Map)['payment_hash'] as String);
        await eventually(() => status(offer), 'reserved');
      }
      await rpc('mark_twint_charged', offer, taker);
      expect(await status(offer), 'takerCharged');
      return offer;
    }

    test('with a bond the coordinator decides', () async {
      await start(system: 'twint');
      final taker = const Uuid().v4();
      final offer = await reported(taker, deposit: true);
      await timeout(const Duration(hours: 2));
      await eventually(() => status(offer), 'dispute');
      final bond = (await db.getTakerBondsForOffer(offer.id)).single;
      await bondBecomes(bond.paymentHash, TakerBondState.secured);
      expect(wallet.holds[offer.holdInvoicePaymentHash], InvoiceStatus.SETTLED);
      expect((await db.getOfferById(offer.id))!.makerConfirmedAt, isNull);
      expect(wallet.paid, isEmpty);
    });

    test('without a bond the taker is paid', () async {
      await start(system: 'twint');
      final taker = const Uuid().v4();
      await completeTrades(taker, _trustedTrades);
      final offer = await reported(taker);
      await timeout(const Duration(hours: 2));
      await eventually(() => status(offer), 'takerPaid');
    });
  });

  group('list of unsettled bonds', () {
    Future<List<Map<String, dynamic>>> own(String taker) async =>
        ((await service.flow.bonds.listOwn(taker))['bonds'] as List)
            .cast<Map<String, dynamic>>();

    test('shows a bond until it is settled, and only to its taker',
        () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      await requestBond(offer, taker);
      expect(await own(taker), isEmpty, reason: 'nothing paid yet');
      final hash = await reserve(offer, taker);
      final item = (await own(taker)).single;
      expect((item['taker_bond'] as Map)['payment_hash'], hash);
      expect((item['offer'] as Map)['id'], offer.id);
      expect('$item', isNot(contains(_maker)));
      expect('$item', isNot(contains((await db.getTakerBond(hash))!.preimage)));
      expect(await own(const Uuid().v4()), isEmpty);

      await submitCode(offer, taker);
      await rpc(kRpcGetBlik, offer, _maker);
      await rpc(kRpcConfirmPayment, offer, _maker);
      await bondBecomes(hash, TakerBondState.released);
      expect(await own(taker), isEmpty);
    });

    test('names a bond that is owed, without the next taker', () async {
      await start();
      final (offer, taker, hash) = await disputed();
      await bondBecomes(hash, TakerBondState.secured);
      expect(await own(taker), hasLength(1));
      await rpc('resolve_dispute_no_fault', offer, _coordinator);
      final item = (await own(taker)).single;
      expect((item['taker_bond'] as Map)['state'], 'refundDue');
      await service.flow.bonds
          .claim(offer.id, taker, {'taker_invoice': holdInvoice(seed: 12)});
      expect(await own(taker), isEmpty);
    });

    test('a kept one only while a review is possible', () async {
      await start();
      final quitter = const Uuid().v4();
      final offer = await fund();
      final hash = await reserve(offer, quitter);
      await rpc(kRpcCancelReservation, offer, quitter);
      await bondBecomes(hash, TakerBondState.forfeited);
      expect(await own(quitter), isEmpty);

      final taker = const Uuid().v4();
      final other = await fund();
      final kept = await reserve(other, taker);
      await submitCode(other, taker);
      await rpc(kRpcGetBlik, other, _maker);
      await rpc(kRpcMarkBlikInvalid, other, _maker);
      await rpc(kRpcCancelReservation, other, taker);
      await bondBecomes(kept, TakerBondState.forfeited);
      await reserve(other, const Uuid().v4());
      final item = (await own(taker)).single;
      expect((item['offer'] as Map)['taker_pubkey'], taker);
      final late = DateTime.now().add(const Duration(hours: 25));
      now = () => late;
      expect(await own(taker), isEmpty);
    });
  });

  test('a flood of unpaid bonds is refused; paid ones do not count',
      () async {
    await start(system: 'mbway');
    // Away from the unpaid deposits that other tests and runs left behind.
    final base =
        DateTime.now().add(Duration(hours: 1 + Random().nextInt(1 << 16)));
    now = () => base;
    service.flow.bonds.maxInvoicesPerMinute = 2;
    final offer = await fund();
    final paid = await requestBond(offer, const Uuid().v4());
    wallet.pay(paid);
    await eventually(
        () async => (await db.getTakerBond(paid))!.heldAt != null, true);

    final open = await fund();
    final canceled = const Uuid().v4();
    await requestBond(open, canceled);
    // Giving up does not make room for more.
    await service.flow.bonds.cancel(open.id, canceled);
    await requestBond(open, const Uuid().v4());
    final invoices = wallet.holds.length;
    await expectLater(
        requestBond(open, const Uuid().v4()),
        throwsA(isA<RpcException>()
            .having((e) => e.code, 'code', 'TOO_MANY_DEPOSITS')));
    expect(wallet.holds, hasLength(invoices));

    now = () => base.add(const Duration(seconds: 61));
    await requestBond(open, const Uuid().v4());
  });

  group('one reservation at a time', () {
    final refused = throwsA(
        isA<RpcException>().having((e) => e.code, 'code', 'OTHER_RESERVATION'));

    test('also when two requests arrive together', () async {
      await start();
      final taker = const Uuid().v4();
      await completeTrades(taker, _trustedTrades);
      final offers = [await fund(), await fund(), await fund()];
      final results = await Future.wait([
        for (final offer in offers)
          rpc(kRpcReserveOffer, offer, taker).then((_) => true,
              onError: (Object e) {
            expect(e, isA<RpcException>());
            return false;
          }),
      ]);
      expect(results.where((ok) => ok), hasLength(1));

      // Free again once the payment is reported or confirmed.
      final mine = offers[results.indexOf(true)];
      final other = offers[results.indexOf(false)];
      await submitCode(mine, taker);
      await expectLater(rpc(kRpcReserveOffer, other, taker), refused);
      await rpc(kRpcGetBlik, mine, _maker);
      await rpc(kRpcConfirmPayment, mine, _maker);
      final next = await rpc(kRpcReserveOffer, other, taker);
      expect(next['status'], 'reserved');
    });

    test('no bond is asked for a second one', () async {
      await start();
      final taker = const Uuid().v4();
      await reserve(await fund(), taker);
      final second = await fund();
      await expectLater(
          rpc(kRpcReserveOffer, second, taker, _bondParams), refused);
      expect(await db.getPendingTakerBonds('blik', taker), isEmpty);
    });

    test('a bond paid for a second one is returned', () async {
      await start();
      final taker = const Uuid().v4();
      final second = await fund();
      final hash = await requestBond(second, taker);
      // The first one was reserved meanwhile, e.g. while deposits were off.
      final first = await fund();
      expect(
          await db.updateOfferRawStatusIfCurrent(first.id, 'reserved',
              takerPubkey: taker),
          isTrue);
      wallet.pay(hash);
      await bondBecomes(hash, TakerBondState.released);
      expect(await status(second), 'funded');
    });
  });

  group('changing the percentage while running', () {
    // Unlike tearDown(), this runs before the database is disconnected.
    setUp(() => addTearDown(() async {
          final stored = await db.getSetting('blik', 'taker_bond_percent');
          if (stored != null) {
            await db.saveSetting('blik', 'taker_bond_percent', null,
                expectedRevision: stored.revision);
          }
        }));

    Future<Map<String, dynamic>> change(num? percent) =>
        service.setBondPercent({
          'percent': percent,
          'revision': service.bondSettings()['revision'],
        });
    Future<double> announced() async =>
        (await service.getCoordinatorInfo()).takerBondPercent;

    test('applies to the next reservation and to the coordinator info',
        () async {
      await start();
      expect(await announced(), 5);
      final asked = await requestBond(await fund(), 'early');
      expect(await change(10), containsPair('uses_default', false));
      expect(await announced(), 10);
      final hash = await requestBond(await fund(), 'later');
      expect(wallet.amounts[hash], 3000);
      expect(wallet.amounts[asked], 1500);

      await change(0);
      final free = await fund();
      final answer = await rpc(kRpcReserveOffer, free, 'nobody', _bondParams);
      expect(answer['status'], 'reserved');
    });

    test('survives a restart, until the default is restored', () async {
      await start();
      await change(2.5);
      await start();
      expect(service.takerBondPercent, 2.5);
      final settings = await change(null);
      expect(settings['percent'], 5);
      expect(settings['uses_default'], isTrue);
      await start();
      expect(service.takerBondPercent, 5);
    });

    test('an outdated or replayed request changes nothing', () async {
      await start();
      final old = {
        'percent': 0,
        'revision': service.bondSettings()['revision'],
      };
      await service.setBondPercent(old);
      await change(7);
      await expectLater(
          service.setBondPercent(old),
          throwsA(isA<RpcException>()
              .having((e) => e.code, 'code', 'CHANGED_MEANWHILE')));
      expect(service.takerBondPercent, 7);
    });

    test('rejects impossible values', () async {
      await start();
      final revision = service.bondSettings()['revision'];
      for (final params in [
        {'percent': -1, 'revision': revision},
        {'percent': 101, 'revision': revision},
        {'percent': double.nan, 'revision': revision},
        {'percent': '5', 'revision': revision},
        {'revision': revision},
        {'percent': 5},
      ]) {
        await expectLater(
            service.setBondPercent(params), throwsA(isA<RpcException>()),
            reason: '$params');
      }
      expect(service.takerBondPercent, 5);
    });
  });

  group('payment', () {
    test('5% is asked, and an unpaid bond does not block the offer', () async {
      await start();
      final offer = await fund();
      final slow = const Uuid().v4();
      final squatter = await requestBond(offer, slow);
      expect(wallet.amounts[squatter], 1500);
      expect(await status(offer), 'funded');

      final taker = const Uuid().v4();
      final winner = await reserve(offer, taker);
      expect((await db.getOfferById(offer.id))!.takerPubkey, taker);

      // The other invoice can no longer be paid, and its taker learns why.
      await bondBecomes(squatter, TakerBondState.released);
      expect(wallet.holds[squatter], InvoiceStatus.CANCELED);
      expect(wallet.holds[winner], InvoiceStatus.ACCEPTED);
      final lost = await service.flow.bonds.status(offer.id, slow);
      expect((lost['taker_bond'] as Map)['reason'], kOfferTaken);
      expect((lost['taker_bond'] as Map).containsKey('held_at'), isFalse);
      expect(lost.containsKey('offer'), isFalse);
      final won = await service.flow.bonds.status(offer.id, taker);
      expect((won['taker_bond'] as Map)['held_at'], isNotNull);
      await expectLater(
          rpc(kRpcReserveOffer, offer, slow, _bondParams),
          throwsA(isA<RpcException>()
              .having((e) => e.code, 'code', kOfferTaken)));
    });

    test('a taker without a bond also ends the race', () async {
      await start();
      final offer = await fund();
      final losers = [
        for (var i = 0; i < 3; i++)
          await requestBond(offer, const Uuid().v4())
      ];
      final trusted = const Uuid().v4();
      await completeTrades(trusted, _trustedTrades);
      expect((await rpc(kRpcReserveOffer, offer, trusted))['status'],
          'reserved');
      for (final hash in losers) {
        await bondBecomes(hash, TakerBondState.released);
        expect(wallet.holds[hash], InvoiceStatus.CANCELED);
        expect((await db.getTakerBond(hash))!.reason, kOfferTaken);
      }
    });

    test('an offer canceled by its maker cancels the unpaid bonds',
        () async {
      await start();
      final offer = await fund();
      final hash = await requestBond(offer, const Uuid().v4());
      await rpc(kRpcCancelOffer, offer, _maker);
      await bondBecomes(hash, TakerBondState.released);
      expect((await db.getTakerBond(hash))!.reason, kOfferClosed);
    });

    test('losing while the invoice is created leaves nothing payable',
        () async {
      await start();
      final offer = await fund();
      final taker = const Uuid().v4();
      final slow = const Uuid().v4();
      final winner = await requestBond(offer, taker);
      late String lost;
      wallet.beforeCreate = () async {
        lost = (await db.getTakerBondsForOffer(offer.id, takerPubkey: slow))
            .single
            .paymentHash;
        wallet.pay(winner);
        await eventually(() => status(offer), 'reserved');
        await bondBecomes(lost, TakerBondState.released);
      };
      await expectLater(
          rpc(kRpcReserveOffer, offer, slow, _bondParams),
          throwsA(isA<RpcException>()
              .having((e) => e.code, 'code', kOfferTaken)));
      expect(wallet.holds[lost], InvoiceStatus.CANCELED);
      expect((await db.getTakerBond(lost))!.state, TakerBondState.released);
    });

    test('a wallet outage only delays canceling the losers', () async {
      await start();
      final offer = await fund();
      final loser = const Uuid().v4();
      final lost = await requestBond(offer, loser);
      final winner = await requestBond(offer, const Uuid().v4());
      wallet.cancelFails = true;
      wallet.pay(winner);
      await bondBecomes(lost, TakerBondState.releasing);
      // Paid in the meantime: too late, and it is given back.
      wallet.pay(lost);
      wallet.cancelFails = false;
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(lost))!.state, TakerBondState.released);
      expect(wallet.holds[lost], InvoiceStatus.CANCELED);
      expect(wallet.holds[winner], InvoiceStatus.ACCEPTED);
    });

    test('waits for a wallet that cancels only once the invoice expired',
        () async {
      await start();
      final offer = await fund();
      final taker = const Uuid().v4();
      final hash = await requestBond(offer, taker);
      expect(wallet.expiries[hash], greaterThan(TakerBonds.paymentWindow));
      expect(wallet.expiries[hash], lessThan(const Duration(minutes: 10)));
      final logged = <LogRecord>[];
      final logs = Logger.root.onRecord.listen(logged.add);
      addTearDown(logs.cancel);
      wallet.cancelPending = true;
      await service.flow.bonds.cancel(offer.id, taker, hash: hash);
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.releasing);
      final about = logged.where((r) => r.message.contains(hash)).toList();
      expect(about, isNotEmpty);
      expect(about.map((r) => r.level).toSet(), {Level.INFO});
      expect(about.map((r) => r.stackTrace).nonNulls, isEmpty);
      wallet.cancelPending = false;
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.released);
    });

    test('two bonds paid at once: one reservation, one returned', () async {
      await start();
      final offer = await fund();
      final a = await requestBond(offer, 'a');
      final b = await requestBond(offer, 'b');
      wallet.pay(a);
      wallet.pay(b);
      await eventually(() async {
        final states = [
          (await db.getTakerBond(a))!.state.name,
          (await db.getTakerBond(b))!.state.name,
        ]..sort();
        return states.join(',');
      }, 'held,released');
    });

    test('asking again returns the same invoice; another offer replaces it',
        () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await requestBond(offer, taker);
      expect(await requestBond(offer, taker), hash);
      final other = await requestBond(await fund(), taker);
      expect(other, isNot(hash));
      await bondBecomes(hash, TakerBondState.released);
      expect((await db.getTakerBond(other))!.state, TakerBondState.pending);
    });

    test('canceling makes an unpaid bond unpayable, but not a paid one',
        () async {
      await start();
      final taker = const Uuid().v4();
      final unpaidOffer = await fund();
      final unpaid = await requestBond(unpaidOffer, taker);
      await service.flow.bonds.cancel(unpaidOffer.id, taker);
      await bondBecomes(unpaid, TakerBondState.released);
      expect(wallet.holds[unpaid], InvoiceStatus.CANCELED);

      final offer = await fund();
      final hash = await requestBond(offer, taker);
      wallet.holds[hash] = InvoiceStatus.ACCEPTED; // paid, not yet noticed
      final answer = await service.flow.bonds.cancel(offer.id, taker);
      expect((answer['taker_bond'] as Map)['state'], 'held');
      expect((answer['offer'] as Map)['status'], 'reserved');
    });

    test('canceling finds the unpaid bond next to one that is owed', () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final old = await reserve(offer, taker);
      await submitCode(offer, taker);
      await rpc(kRpcGetBlik, offer, _maker);
      await rpc(kRpcMarkBlikInvalid, offer, _maker);
      await rpc(kRpcCancelReservation, offer, taker);
      await service.flow.bonds.requestReview(
          offer.id, taker, {'payment_hash': old, 'note': 'old code'});
      await service.flow.bonds
          .resolveReview({'payment_hash': old, 'decision': 'return'});
      final unpaid = await requestBond(offer, taker);
      final answer = await service.flow.bonds.cancel(offer.id, taker);
      expect((answer['taker_bond'] as Map)['payment_hash'], unpaid);
      await bondBecomes(unpaid, TakerBondState.released);
      expect((await db.getTakerBond(old))!.state, TakerBondState.refundDue);
    });

    test('an unpaid bond expires', () async {
      await start();
      final hash = await requestBond(await fund(), const Uuid().v4());
      final late = DateTime.now().add(const Duration(minutes: 4));
      now = () => late;
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.released);
      expect(wallet.holds[hash], InvoiceStatus.CANCELED);
    });

    test('a payment missed while down still reserves after restart', () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await requestBond(offer, taker);
      await service.shutdown();
      wallet.holds[hash] = InvoiceStatus.ACCEPTED;
      await start();
      final answer = await service.flow.bonds.status(offer.id, taker);
      expect((answer['taker_bond'] as Map)['state'], 'held');
      expect((answer['offer'] as Map)['status'], 'reserved');
      expect((answer['offer'] as Map).containsKey('maker_pubkey'), isFalse);
    });

    test('a payment noticed too late is returned and reserves nothing',
        () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await requestBond(offer, taker);
      final late = DateTime.now().add(const Duration(minutes: 4));
      now = () => late;
      wallet.holds[hash] = InvoiceStatus.ACCEPTED;
      final answer = await service.flow.bonds.status(offer.id, taker);
      expect((answer['taker_bond'] as Map)['state'], 'released');
      expect(answer.containsKey('offer'), isFalse);
      expect(wallet.holds[hash], InvoiceStatus.CANCELED);
      expect(await status(offer), 'funded');
      final history = await db.getOfferStateHistory(offer.id);
      expect(
          history.map((row) => row['to_state']), isNot(contains('reserved')));
    });

    test('repeating a request with several parameters keeps the invoice',
        () async {
      await start(system: 'twint');
      final taker = const Uuid().v4();
      final offer = await fund(code: '54321', category: OfferCategory.online);
      Future<String> request(int seed) async {
        final answer = await rpc(kRpcReserveOffer, offer, taker, {
          ..._bondParams,
          'taker_invoice': holdInvoice(hrp: 'lnbc300u', seed: seed),
        });
        return (answer['taker_bond'] as Map)['payment_hash'] as String;
      }

      final hash = await request(9);
      expect(await request(9), hash);
      expect(await request(10), isNot(hash));
    });

    test('a TWINT code is shown only once the bond is held', () async {
      await start(system: 'twint');
      final taker = const Uuid().v4();
      final offer = await fund(code: '54321', category: OfferCategory.online);
      final answer = await rpc(kRpcReserveOffer, offer, taker, {
        ..._bondParams,
        'taker_invoice': holdInvoice(hrp: 'lnbc300u', seed: 9),
      });
      expect('$answer', isNot(contains('54321')));
      final hash = (answer['taker_bond'] as Map)['payment_hash'] as String;
      wallet.pay(hash);
      await eventually(() => status(offer), 'reserved');
      final held = await service.flow.bonds.status(offer.id, taker);
      expect((held['offer'] as Map)['blik_code'], '54321');
    });
  });

  group('outcome', () {
    test('success returns the bond', () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await reserve(offer, taker);
      await submitCode(offer, taker);
      await rpc(kRpcGetBlik, offer, _maker);
      expect((await db.getTakerBond(hash))!.state, TakerBondState.held);
      await rpc(kRpcConfirmPayment, offer, _maker);
      await eventually(() => status(offer), 'takerPaid');
      await bondBecomes(hash, TakerBondState.released);
      expect(wallet.holds[hash], InvoiceStatus.CANCELED);
    });

    test('taker cancels: kept', () async {
      await start();
      final offer = await fund();
      final hash = await reserve(offer, 'quitter');
      await rpc(kRpcCancelReservation, offer, 'quitter');
      expect(await status(offer), 'funded');
      await bondBecomes(hash, TakerBondState.forfeited);
      expect(wallet.holds[hash], InvoiceStatus.SETTLED);
    });

    test('taker sends no code in time: kept', () async {
      await start();
      final offer = await fund();
      final hash = await reserve(offer, const Uuid().v4());
      await timeout(const Duration(seconds: 70));
      await eventually(() => status(offer), 'funded');
      await bondBecomes(hash, TakerBondState.forfeited);
    });

    test('maker never fetches the code: returned', () async {
      await start();
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await reserve(offer, taker);
      await submitCode(offer, taker);
      await timeout(const Duration(minutes: 3));
      await eventually(() => status(offer), 'funded');
      await bondBecomes(hash, TakerBondState.released);
      expect(wallet.holds[hash], InvoiceStatus.CANCELED);
    });

    test('dispute collects it at once; the taker wins and is refunded once',
        () async {
      await start();
      final (offer, taker, hash) = await disputed();
      await bondBecomes(hash, TakerBondState.secured);
      expect(wallet.holds[hash], InvoiceStatus.SETTLED);

      final claim = {'taker_invoice': holdInvoice(seed: 5)};
      await expectLater(
          service.flow.bonds.claim(offer.id, taker, claim), throwsException);
      await rpc('resolve_dispute_pay_taker', offer, _coordinator);
      await eventually(() => status(offer), 'takerPaid');
      await bondBecomes(hash, TakerBondState.refundDue);

      await expectLater(
          service.flow.bonds.claim(offer.id, 'thief', claim), throwsException);
      // Wrong amount.
      await expectLater(
          service.flow.bonds.claim(offer.id, taker,
              {'taker_invoice': holdInvoice(hrp: 'lnbc300u', seed: 6)}),
          throwsException);
      final result = await service.flow.bonds.claim(offer.id, taker, claim);
      expect((result['taker_bond'] as Map)['state'], 'refunded');
      await expectLater(
          service.flow.bonds.claim(offer.id, taker, claim), throwsException);
      expect(
          wallet.paid.where((i) => i == claim['taker_invoice']), hasLength(1));
    });

    test('dispute won by the maker: kept', () async {
      await start();
      final (offer, _, hash) = await disputed();
      await bondBecomes(hash, TakerBondState.secured);
      await rpc('resolve_dispute_refund_maker', offer, _coordinator);
      expect(await status(offer), 'refundingMaker');
      await bondBecomes(hash, TakerBondState.forfeited);
    });

    for (final holdLost in [false, true]) {
      test(
          'no-fault ruling refunds the maker and owes the bond back'
          '${holdLost ? ' (hold already returned)' : ''}', () async {
        await start();
        final (offer, taker, hash) = await disputed(holdLost: holdLost);
        await bondBecomes(hash, TakerBondState.secured);
        await completeTrades(taker, _trustedTrades);
        expect(await needsBond(taker), isTrue);
        await rpc('resolve_dispute_no_fault', offer, _coordinator);
        await bondBecomes(hash, TakerBondState.refundDue);
        // Nobody was at fault, so it does not count against the taker.
        expect(await needsBond(taker), isFalse);
        // Does not wait for the maker to collect their own refund.
        final result = await service.flow.bonds
            .claim(offer.id, taker, {'taker_invoice': holdInvoice(seed: 12)});
        expect((result['taker_bond'] as Map)['state'], 'refunded');
        if (holdLost) {
          expect(await status(offer), 'cancelled');
        } else {
          expect(await status(offer), 'refundingMaker');
          await rpc(kRpcSubmitMakerRefundInvoice, offer, _maker, {
            'maker_invoice': holdInvoice(
                hrp: 'lnbc300u',
                seed: 32 + Random().nextInt(1 << 29),
                createdAt: now())
          });
          await eventually(() => status(offer), 'refundedMaker');
        }
      });
    }

    test('no-fault ruling for a taker who had no bond', () async {
      await start();
      final taker = const Uuid().v4();
      await completeTrades(taker, _trustedTrades);
      final offer = await fund();
      await rpc(kRpcReserveOffer, offer, taker);
      await submitCode(offer, taker);
      await rpc(kRpcGetBlik, offer, _maker);
      await rpc(kRpcMarkBlikInvalid, offer, _maker);
      await timeout(const Duration(minutes: 31));
      await eventually(() => status(offer), 'dispute');
      expect(await needsBond(taker), isTrue);
      await rpc('resolve_dispute_no_fault', offer, _coordinator);
      expect(await status(offer), 'refundingMaker');
      expect(await needsBond(taker), isFalse);
    });

    test('a wallet outage delays the outcome but does not change it', () async {
      await start();
      final offer = await fund();
      final hash = await reserve(offer, 'quitter');
      wallet.settleFails = true;
      await rpc(kRpcCancelReservation, offer, 'quitter');
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.forfeiting);
      // Another taker is not held up meanwhile.
      await reserve(offer, const Uuid().v4());
      wallet.settleFails = false;
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.forfeited);
    });

    test('a lost offer race leaves offer and bond unchanged', () async {
      await start();
      final offer = await fund();
      final hash = await reserve(offer, const Uuid().v4());
      expect(
          await db.updateOfferRawStatusIfCurrent(offer.id, 'funded',
              expectedCurrentStatuses: ['funded'],
              clearTakerFields: true,
              bondDecision: TakerBondDecision.forfeit),
          isFalse);
      expect((await db.getTakerBond(hash))!.state, TakerBondState.held);
    });
  });

  group('review of a kept bond', () {
    /// A taker whose code the maker rejected, and who then cancelled.
    Future<(Offer, String, String)> rejectedAndCancelled() async {
      final taker = const Uuid().v4();
      final offer = await fund();
      final hash = await reserve(offer, taker);
      await submitCode(offer, taker);
      await rpc(kRpcGetBlik, offer, _maker);
      await rpc(kRpcMarkBlikInvalid, offer, _maker,
          {'maker_note': 'ATM said: code expired'});
      await rpc(kRpcCancelReservation, offer, taker);
      expect(await status(offer), 'funded');
      return (offer, taker, hash);
    }

    Map<String, dynamic> note(String hash) =>
        {'payment_hash': hash, 'note': 'My bank app gave me an old code'};

    Future<Map<String, dynamic>?> listed(String hash) async =>
        ((await service.flow.bonds.listReviews())['reviews'] as List)
            .cast<Map<String, dynamic>>()
            .where((r) => (r['taker_bond'] as Map)['payment_hash'] == hash)
            .firstOrNull;

    test('returned: offer and maker are not affected, taker is paid once',
        () async {
      await start();
      final (offer, taker, hash) = await rejectedAndCancelled();
      final before = await service.flow.bonds.status(offer.id, taker);
      expect((before['taker_bond'] as Map)['review_until'], isNotNull);

      await service.flow.bonds.requestReview(offer.id, taker, note(hash));
      expect((await db.getTakerBond(hash))!.state, TakerBondState.inReview);
      expect(wallet.holds[hash], InvoiceStatus.SETTLED);
      expect(await status(offer), 'funded');
      expect(
          wallet.holds[offer.holdInvoicePaymentHash], InvoiceStatus.ACCEPTED);
      // Another taker can take the offer during the review, and their outcome
      // does not touch the reviewed bond.
      final other = const Uuid().v4();
      final next = await reserve(offer, other);

      final review = (await listed(hash))!;
      expect(review['note'], 'My bank app gave me an old code');
      expect(review['taker_pubkey'], taker);
      expect((review['record'] as Map)['deposits'], 1);
      final history = (review['history'] as List).cast<Map>();
      expect(history.map((r) => r['event']), [
        kRpcReserveOffer,
        kRpcSubmitBlik,
        kRpcGetBlik,
        kRpcMarkBlikInvalid,
        kRpcCancelReservation,
      ]);
      expect(history[3]['maker_note'], 'ATM said: code expired');

      await service.flow.bonds
          .resolveReview({'payment_hash': hash, 'decision': 'return'});
      expect((await db.getTakerBond(hash))!.state, TakerBondState.refundDue);
      expect(await listed(hash), isNull);

      final claim = {
        'payment_hash': hash,
        'taker_invoice': holdInvoice(seed: 21)
      };
      // Paid while another taker has the offer, and only once.
      expect(await status(offer), 'reserved');
      final result = await service.flow.bonds.claim(offer.id, taker, claim);
      expect((result['taker_bond'] as Map)['state'], 'refunded');
      await expectLater(
          service.flow.bonds.claim(offer.id, taker, claim), throwsException);
      expect(wallet.paid, [claim['taker_invoice']]);
      expect(await status(offer), 'reserved');
      expect((await db.getTakerBond(next))!.state, TakerBondState.held);
      await rpc(kRpcCancelReservation, offer, other);
      await bondBecomes(next, TakerBondState.forfeited);
    });

    test('kept: final, and cannot be asked for again', () async {
      await start();
      final (offer, taker, hash) = await rejectedAndCancelled();
      await service.flow.bonds.requestReview(offer.id, taker, note(hash));
      await service.flow.bonds
          .resolveReview({'payment_hash': hash, 'decision': 'keep'});
      expect((await db.getTakerBond(hash))!.state, TakerBondState.forfeited);
      await expectLater(
          service.flow.bonds
              .resolveReview({'payment_hash': hash, 'decision': 'return'}),
          throwsA(isA<RpcException>()));
      await expectLater(
          service.flow.bonds.requestReview(offer.id, taker, note(hash)),
          throwsA(isA<RpcException>()));
    });

    test('ends as kept without a ruling after 7 days', () async {
      await start();
      final (offer, taker, hash) = await rejectedAndCancelled();
      await service.flow.bonds.requestReview(offer.id, taker, note(hash));
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.inReview);
      final late = DateTime.now().add(const Duration(days: 7, minutes: 1));
      now = () => late;
      await service.flow.bonds.sweep();
      expect((await db.getTakerBond(hash))!.state, TakerBondState.forfeited);
    });

    test('not for a taker who never sent a code', () async {
      await start();
      final offer = await fund();
      final hash = await reserve(offer, 'quitter');
      await rpc(kRpcCancelReservation, offer, 'quitter');
      await bondBecomes(hash, TakerBondState.forfeited);
      await expectLater(
          service.flow.bonds.requestReview(offer.id, 'quitter', note(hash)),
          throwsA(isA<RpcException>()));
    });

    test('not after 24 hours, not by others, not without a reason', () async {
      await start();
      final (offer, taker, hash) = await rejectedAndCancelled();
      await expectLater(
          service.flow.bonds.requestReview(offer.id, 'thief', note(hash)),
          throwsException);
      await expectLater(
          service.flow.bonds.requestReview(
              offer.id, taker, {'payment_hash': hash, 'note': '  '}),
          throwsA(isA<RpcException>()));
      final late = DateTime.now().add(const Duration(hours: 25));
      now = () => late;
      await expectLater(
          service.flow.bonds.requestReview(offer.id, taker, note(hash)),
          throwsA(isA<RpcException>()));
    });

    test('not when the operator already ruled on it in a dispute', () async {
      await start();
      final (offer, taker, hash) = await disputed();
      await bondBecomes(hash, TakerBondState.secured);
      await rpc('resolve_dispute_refund_maker', offer, _coordinator);
      await bondBecomes(hash, TakerBondState.forfeited);
      await expectLater(
          service.flow.bonds.requestReview(offer.id, taker, note(hash)),
          throwsA(isA<RpcException>()));
    });

    test('collects a bond still held because of an outage first', () async {
      await start();
      wallet.settleFails = true;
      final (offer, taker, hash) = await rejectedAndCancelled();
      await expectLater(
          service.flow.bonds.requestReview(offer.id, taker, note(hash)),
          throwsA(isA<RpcException>()));
      expect((await db.getTakerBond(hash))!.state, TakerBondState.forfeiting);
      wallet.settleFails = false;
      await service.flow.bonds.requestReview(offer.id, taker, note(hash));
      expect((await db.getTakerBond(hash))!.state, TakerBondState.inReview);
    });

    test('TWINT: a shown code that did not work can be reviewed', () async {
      await start(system: 'twint');
      final taker = const Uuid().v4();
      final offer = await fund(code: '54321', category: OfferCategory.online);
      final answer = await rpc(kRpcReserveOffer, offer, taker, {
        ..._bondParams,
        'taker_invoice': holdInvoice(hrp: 'lnbc300u', seed: 9),
      });
      final hash = (answer['taker_bond'] as Map)['payment_hash'] as String;
      wallet.pay(hash);
      await eventually(() => status(offer), 'reserved');
      await rpc(kRpcCancelReservation, offer, taker);
      await service.flow.bonds.requestReview(offer.id, taker, note(hash));
      expect((await db.getTakerBond(hash))!.state, TakerBondState.inReview);
    });
  });
}
