import 'package:bitblik_coordinator/src/flow/flow_loader.dart';
import 'package:bitblik_coordinator/src/models/taker_bond.dart';
import 'package:bitblik_coordinator/src/models/taker_trust.dart';
import 'package:bitblik_coordinator/src/services/coordinator_service.dart';
import 'package:bitblik_core/core.dart';
import 'package:test/test.dart';

void main() {
  for (final id in ['blik', 'mbway', 'sk_atm', 'twint']) {
    test('$id says what happens to the bond wherever a taker is removed',
        () async {
      final engine = await FlowLoader.load(id);
      expect(takerBondProblems(engine!.definition), isEmpty);
    });
  }

  test('states in which a taker still has to act', () async {
    Future<List<String>> open(String id) async =>
        openReservationStatesOf((await FlowLoader.load(id))!.definition)
          ..sort();
    expect(await open('twint'), ['expiredTwint', 'reserved']);
    expect(await open('blik'), [
      'blikReceived',
      'blikSentToMaker',
      'expiredBlik',
      'expiredSentBlik',
      'invalidBlik',
      'reserved',
    ]);
    for (final id in ['mbway', 'sk_atm']) {
      expect(await open(id), contains('reserved'));
    }
  });

  FlowDefinition flow({String cancel = '', String bond = 'secure'}) =>
      FlowDefinition.parse('''
id: test
states:
  open:
    initial: true
    transitions:
      - on: reserve_offer
        by: taker
        do: [reserve_taker]
        to: taken
      - on: timeout
        after: 1
        do: [clear_taker_fields]
        to: done
  taken:
    bond: $bond
    transitions:
      - on: cancel_reservation
        by: taker
        do: [cancel_reservation$cancel]
        to: open
  done:
    terminal: true
''');

  test('a flow that forgets the bond is rejected', () {
    expect(takerBondProblems(flow()).single, contains('removes the taker'));
    expect(takerBondProblems(flow(cancel: ', forfeit_bond')), isEmpty);
    expect(takerBondProblems(flow(cancel: ', forfeit_bond, release_bond')),
        hasLength(1));
    expect(
        takerBondProblems(flow(cancel: ', forfeit_bond', bond: 'typo')).single,
        contains('unknown bond decision'));
  });

  group('track record setting', () {
    ({TakerTrust? trust, String? problem}) parse(
            String? trades, String? makers, String? days) =>
        TakerTrust.parse((key) => {
              TakerTrust.tradesKey: trades,
              TakerTrust.makersKey: makers,
              TakerTrust.daysKey: days,
            }[key]);

    test('has no defaults', () {
      expect(parse(null, null, null).trust, isNull);
      expect(parse('', ' ', '').trust, isNull);
    });

    test('is used when complete', () {
      final trust = parse(' 7', '5', '11').trust!;
      expect([trust.trades, trust.makers, trust.days], [7, 5, 11]);
    });

    test('an incomplete or impossible one is not used, nor repeated in the log',
        () {
      for (final (trades, makers, days) in [
        ('77', '5', null),
        ('77', null, '11'),
        (null, '5', '11'),
        ('77', '0', '11'),
        ('77', '5', '-11'),
        ('77', '5', 'x'),
        ('77', '88', '11'),
        ('77', '5', '99999999999'),
      ]) {
        final result = parse(trades, makers, days);
        expect(result.trust, isNull);
        expect(result.problem, isNot(contains('77')));
        expect(result.problem, isNot(contains('88')));
      }
    });
  });

  test('the bond answer never carries the preimage', () {
    final bond = TakerBond(
      paymentHash: 'hash',
      offerId: 'o1',
      takerPubkey: 'taker',
      paymentSystem: 'blik',
      backendType: 'lnd',
      amountSats: 10,
      preimage: 'secret-preimage',
      invoice: 'lnbc1',
      expiresAt: DateTime.utc(2026),
    );
    expect('${bond.toRpcJson()}', isNot(contains('secret-preimage')));
  });
}
