import 'package:bitblik/src/coordinator_console/coordinator_session.dart';
import 'package:bitblik/src/coordinator_console/dispute_queue_screen.dart';
import 'package:bitblik/src/services/taker_bond.dart';
import 'package:bitblik_core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ndk/ndk.dart';
import 'package:ndk_flutter/ndk_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _coordinator = 'c' * 64;
final _maker = 'a' * 64;
final _taker = 'b' * 64;

class _Rpc extends Fake implements BitblikRpcClient {
  final calls = <NostrRequest>[];
  bool oldCoordinator = false;

  /// Adds an open dispute of a taker who did not need a deposit.
  bool withDispute = false;

  String disputeState = 'dispute';

  /// The deposit the operator chose; null for the default of 5%.
  num? percent;
  int revision = 0;

  Map<String, dynamic> get _dispute => {
    'id': 'offer-2',
    'amount_sats': 30000,
    'fiat_amount': 100,
    'fiat_currency': 'PLN',
    'status': disputeState,
    'created_at': '2026-12-24T00:00:00Z',
    'dispute_at': '2026-12-24T00:30:00Z',
    'maker_pubkey': _maker,
    'taker_pubkey': _taker,
    if (!oldCoordinator) 'no_fault_ruling': true,
    if (!oldCoordinator) 'manual_refund': true,
    'decision_amounts': {'maker_refund_sats': 30011},
  };

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #send) return super.noSuchMethod(invocation);
    final request = invocation.positionalArguments.first as NostrRequest;
    calls.add(request);
    return Future.value(_answer(request));
  }

  Map<String, dynamic> get _settings => {
    'percent': percent ?? 5,
    'default_percent': 5,
    'uses_default': percent == null,
    'revision': revision,
  };

  NostrResponse _answer(NostrRequest request) {
    if (oldCoordinator &&
        const {
          kRpcListBondReviews,
          kRpcGetBondSettings,
        }.contains(request.method)) {
      return NostrResponse(
        id: request.id,
        error: {'code': 'ERROR', 'message': 'Exception: Unknown method: x'},
      );
    }
    final reviewed = calls.any((c) => c.method == kRpcResolveBondReview);
    return NostrResponse(
      id: request.id,
      result: switch (request.method) {
        kRpcListDisputes => {
          'offers': [if (withDispute) _dispute],
        },
        kRpcGetOfferDetails => _dispute,
        kRpcGetBondSettings => _settings,
        kRpcSetBondPercent => () {
          percent = request.params['percent'] as num?;
          revision++;
          return _settings;
        }(),
        kRpcListBondReviews => {
          'total': reviewed ? 0 : 1,
          'reviews': [
            if (!reviewed)
              {
                'taker_bond': {
                  'state': 'inReview',
                  'amount_sats': 1500,
                  'payment_hash': 'd' * 64,
                  'review_ends_at': '2026-12-31T00:00:00Z',
                },
                'taker_pubkey': _taker,
                'note': 'The terminal froze.',
                'record': {'completed_trades': 2, 'deposits_kept': 1},
                'offer': {
                  'id': 'offer-1',
                  'amount_sats': 30000,
                  'fiat_amount': 100,
                  'fiat_currency': 'PLN',
                  'status': 'funded',
                  'created_at': '2026-12-24T00:00:00Z',
                  'maker_pubkey': _maker,
                },
                'history': [
                  {
                    'from_state': 'blikSentToMaker',
                    'to_state': 'invalidBlik',
                    'event': 'mark_blik_invalid',
                    'created_at': '2026-12-24T00:01:00Z',
                    'maker_note': 'Declined by the shop',
                  },
                ],
              },
          ],
        },
        _ => <String, dynamic>{},
      },
    );
  }
}

class _Session extends Fake with ChangeNotifier implements CoordinatorSession {
  _Session(this.ndk) : ndkFlutter = NdkFlutter(ndk: ndk);
  @override
  final Ndk ndk;
  @override
  final NdkFlutter ndkFlutter;
  @override
  final _Rpc rpc = _Rpc();
  @override
  String? get expectedCoordinatorPubkey => _coordinator;
  @override
  List<String> get coordinatorRelays => const [];
  @override
  List<String> get dmRelayDiscoveryRelays => const [];
  @override
  Stream<Nip17Message> get dmInboxEvents => const Stream.empty();
  @override
  Stream<LegacyNip04Message> get legacyInboxEvents => const Stream.empty();
  @override
  List<Nip17Message> get dmInboxSnapshot => const [];
  @override
  List<LegacyNip04Message> get legacyInboxSnapshot => const [];
}

void main() {
  late Ndk ndk;
  late _Session session;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ndk = Ndk(
      NdkConfig(
        eventVerifier: Bip340EventVerifier(),
        cache: MemCacheManager(),
        bootstrapRelays: const [],
      ),
    );
    session = _Session(ndk);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpQueue(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: DisputeQueueScreen(session: session)),
    );
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }

  testWidgets('the operator sees the case and returns the bond', (
    tester,
  ) async {
    await pumpQueue(tester);
    expect(find.text('Bond reviews (1)'), findsOneWidget);
    await tester.tap(find.textContaining('The terminal froze.'));
    await settle(tester);

    expect(find.textContaining('Bond 1500 sats'), findsOneWidget);
    expect(find.textContaining('Offer is now: funded'), findsOneWidget);
    expect(find.textContaining('2 completed trades'), findsOneWidget);
    expect(find.textContaining('Declined by the shop'), findsOneWidget);

    await tester.tap(find.text('Return bond'));
    await settle(tester);
    // Nothing is sent before the confirmation.
    bool decided(NostrRequest c) => c.method == kRpcResolveBondReview;
    expect(session.rpc.calls.where(decided), isEmpty);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Return bond'),
      ),
    );
    await settle(tester);
    expect(session.rpc.calls.where(decided).single.params, {
      'payment_hash': 'd' * 64,
      'decision': 'return',
    });
    await close(tester);
  });

  testWidgets('the operator changes the bond with the slider', (
    tester,
  ) async {
    await pumpQueue(tester);
    await tester.tap(find.byTooltip('Taker bond'));
    await settle(tester);
    String shown() =>
        tester.widget<Text>(find.byKey(const Key('bond_percent'))).data!;
    Iterable<Map<String, dynamic>> changes() => session.rpc.calls
        .where((c) => c.method == kRpcSetBondPercent)
        .map((c) => c.params);
    expect(shown(), '5%');
    expect(find.textContaining('5000 sats'), findsOneWidget);
    expect(find.textContaining('Use default'), findsNothing);

    // Nothing is sent while sliding.
    await tester.drag(find.byType(Slider), const Offset(100, 0));
    await tester.pump();
    final raised = shown();
    expect(raised, isNot('5%'));
    expect(find.textContaining('confirm every bond'), findsOneWidget);
    expect(changes(), isEmpty);

    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(changes().single['revision'], 0);
    expect('${formatBondPercent(session.rpc.percent!.toDouble())}%', raised);

    await tester.tap(find.text('Use default (5%)'));
    await settle(tester);
    expect(changes().last, {'percent': null, 'revision': 1});
    expect(shown(), '5%');

    await tester.drag(find.byType(Slider), const Offset(-900, 0));
    await tester.pump();
    expect(shown(), 'Off');
    await close(tester);
  });

  testWidgets('an old coordinator has no bond to change', (tester) async {
    session.rpc.oldCoordinator = true;
    await pumpQueue(tester);
    await tester.tap(find.byTooltip('Taker bond'));
    await settle(tester);
    expect(find.byType(Slider), findsNothing);
    expect(find.textContaining('Update it first'), findsOneWidget);
    await close(tester);
  });

  testWidgets('no fault can be ruled without a bond', (tester) async {
    session.rpc.withDispute = true;
    await pumpQueue(tester);
    await tester.tap(find.textContaining('offer-2').first);
    await settle(tester);
    await tester.tap(find.text('No fault: refund maker'));
    await settle(tester);
    expect(find.text('Rule no fault?'), findsOneWidget);
    await tester.tap(find.text('Confirm ruling'));
    await settle(tester);
    expect(
      session.rpc.calls.map((c) => c.method),
      contains('resolve_dispute_no_fault'),
    );
    await close(tester);
  });

  testWidgets('an old coordinator is not offered the no-fault ruling', (
    tester,
  ) async {
    session.rpc
      ..withDispute = true
      ..oldCoordinator = true;
    await pumpQueue(tester);
    await tester.tap(find.textContaining('offer-2').first);
    await settle(tester);
    expect(find.text('Rule for maker'), findsOneWidget);
    expect(find.textContaining('No fault'), findsNothing);
    await close(tester);
  });

  testWidgets('the operator marks a refund they paid themselves', (
    tester,
  ) async {
    session.rpc
      ..withDispute = true
      ..disputeState = 'refundingMaker';
    await pumpQueue(tester);
    await tester.tap(find.textContaining('offer-2').first);
    await settle(tester);
    Iterable<NostrRequest> marked() =>
        session.rpc.calls.where((c) => c.method == kRpcMarkMakerRefunded);

    await tester.tap(find.text('Mark as refunded manually'));
    await settle(tester);
    expect(find.textContaining('30011 sats'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(marked(), isEmpty);

    await tester.tap(find.text('Mark as refunded manually'));
    await settle(tester);
    await tester.enterText(
      find.byKey(const Key('manual_refund_note')),
      ' from my phone ',
    );
    session.rpc.disputeState = 'refundedMaker';
    await tester.tap(find.text('I paid the maker'));
    await settle(tester);
    expect(marked().single.params, {
      'offer_id': 'offer-2',
      'note': 'from my phone',
    });
    expect(find.text('Mark as refunded manually'), findsNothing);
    expect(find.text('Refund payment: done'), findsOneWidget);
    await close(tester);
  });

  testWidgets('marking a refund needs the ruling and a new coordinator', (
    tester,
  ) async {
    session.rpc.withDispute = true;
    for (final (state, old) in [('dispute', false), ('refundingMaker', true)]) {
      session.rpc
        ..disputeState = state
        ..oldCoordinator = old;
      await pumpQueue(tester);
      await tester.tap(find.textContaining('offer-2').first);
      await settle(tester);
      expect(find.text('Rule for maker'), findsOneWidget);
      expect(find.text('Mark as refunded manually'), findsNothing);
      await close(tester);
    }
  });

  testWidgets('a coordinator from before bonds shows no error', (
    tester,
  ) async {
    session.rpc.oldCoordinator = true;
    await pumpQueue(tester);
    expect(find.textContaining('Bond reviews'), findsNothing);
    await close(tester);
  });
}
