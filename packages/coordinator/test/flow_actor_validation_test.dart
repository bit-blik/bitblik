import 'package:bitblik_coordinator/src/services/coordinator_service.dart';
import 'package:bitblik_core/core.dart';
import 'package:test/test.dart';

import 'test_mocks.mocks.dart';

void main() {
  CoordinatorService serviceFor(String transition) {
    final engine = FlowEngine.fromYaml('''
id: actor_validation
states:
  funded:
    initial: true
    transitions:
$transition
      - on: hold_deadline
        to: returning
  returning:
    do: [cancel_hold_invoice]
    transitions:
      - on: auto
        to: done
  done:
    terminal: true
''');
    return CoordinatorService(
      MockDatabaseService(),
      paymentServiceForTest: MockPaymentService(),
      paymentSystemIdForTest: 'blik',
      flowEngineForTest: engine,
    );
  }

  test('startup rejects a user action with no actor', () async {
    final service = serviceFor('''
      - on: unsafe_action
        to: done
''');

    await expectLater(
      service.init(),
      throwsA(isA<StateError>().having(
        (e) => e.toString(),
        'message',
        contains('by: maker|taker|coordinator'),
      )),
    );
  });

  test('startup rejects a user action declared by server', () async {
    final service = serviceFor('''
      - on: unsafe_action
        by: server
        to: done
''');

    await expectLater(
      service.init(),
      throwsA(isA<StateError>().having(
        (e) => e.toString(),
        'message',
        contains('by: maker|taker|coordinator'),
      )),
    );
  });

  test('startup accepts authenticated user actors', () async {
    for (final actor in ['maker', 'taker', 'coordinator']) {
      final service = serviceFor('''
      - on: safe_action
        by: $actor
        to: returning
''');
      await service.init();
    }
  });

  test('startup rejects a state that can hold funds with no deadline exit',
      () async {
    final service = CoordinatorService(
      MockDatabaseService(),
      paymentServiceForTest: MockPaymentService(),
      paymentSystemIdForTest: 'blik',
      flowEngineForTest: FlowEngine.fromYaml('''
id: no_deadline
states:
  funded:
    initial: true
    transitions:
      - on: safe_action
        by: maker
        to: done
  done:
    terminal: true
'''),
    );
    await expectLater(
      service.init(),
      throwsA(isA<StateError>().having((e) => e.toString(), 'message',
          contains('state "funded" can hold the maker\'s payment'))),
    );
  });

  test('startup rejects settling with no way out', () async {
    final service = CoordinatorService(
      MockDatabaseService(),
      paymentServiceForTest: MockPaymentService(),
      paymentSystemIdForTest: 'blik',
      flowEngineForTest: FlowEngine.fromYaml('''
id: no_on_fail
states:
  funded:
    initial: true
    transitions:
      - on: hold_deadline
        to: settling
  settling:
    do: [settle_offer_funds]
    transitions:
      - on: auto
        to: done
  done:
    terminal: true
'''),
    );
    await expectLater(
      service.init(),
      throwsA(isA<StateError>().having((e) => e.toString(), 'message',
          contains('settle_offer_funds needs on_fail'))),
    );
  });

  for (final system in ['blik', 'mbway', 'sk', 'twint']) {
    test('startup accepts the shipped $system flow', () async {
      await CoordinatorService(
        MockDatabaseService(),
        paymentServiceForTest: MockPaymentService(),
        paymentSystemIdForTest: system,
      ).init();
    });
  }
}
