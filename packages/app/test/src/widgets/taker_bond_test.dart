import 'dart:async';
import 'dart:convert';

import 'package:bitblik/i18n/gen/strings.g.dart';
import 'package:bitblik/src/providers/providers.dart';
import 'package:bitblik/src/screens/local_offer_details_screen.dart';
import 'package:bitblik/src/screens/my_offers_screen.dart';
import 'package:bitblik/src/screens/taker_bond_review_screen.dart';
import 'package:bitblik/src/screens/taker_bond_settings_screen.dart';
import 'package:bitblik/src/screens/taker_flow/taker_bond_screen.dart';
import 'package:bitblik/src/services/api_service_nostr.dart';
import 'package:bitblik/src/services/nostr_service.dart';
import 'package:bitblik/src/services/taker_bond.dart';
import 'package:bitblik/src/widgets/dispute_conversation_card.dart';
import 'package:bitblik/src/widgets/offer_list_tile.dart';
import 'package:bitblik/src/widgets/taker_bond_notices.dart';
import 'package:bitblik_core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ndk/entities.dart';
import 'package:ndk/ndk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/test/support/funding_invoices.dart';

final _offer = Offer(
  id: 'o1',
  amountSats: 30000,
  makerFees: 0,
  status: OfferStatus.funded,
  fiatAmount: 100,
  fiatCurrency: 'PLN',
  createdAt: DateTime.utc(2026),
  makerPubkey: 'coordinator',
  coordinatorPubkey: 'coordinator',
);
final _reserved = _offer.copyWith(
  status: OfferStatus.reserved,
  takerPubkey: 'taker',
);

/// 5% of the offer: 1500 sats.
TakerBondInfo _bond({
  int sats = 1500,
  String state = 'pending',
  DateTime? reviewUntil,
  String hrp = 'lnbc15u',
  String? reason,
  DateTime? heldAt,
  DateTime? reviewDecidedAt,
}) => TakerBondInfo(
  reviewDecidedAt: reviewDecidedAt,
  reason: reason,
  heldAt: heldAt,
  reviewUntil: reviewUntil,
  state: state,
  amountSats: sats,
  paymentHash: fundingHash,
  invoice: fundingInvoice(hrp: hrp, createdAt: DateTime.now()),
  expiresAt: DateTime.now().toUtc().add(const Duration(minutes: 3)),
);

class _Api extends Fake implements ApiServiceNostr {
  TakerBondInfo? demanded = _bond();
  TakerBondStatus status = (bond: _bond(), offer: null);
  int cancels = 0;
  final claims = <ReceivingPayment>[];
  final reviews = <(String, String)>[];

  @override
  Stream<bool> get relayConnectionState => const Stream.empty();

  /// What the coordinator answers when asked again; null if unreachable.
  CoordinatorInfo? currentInfo;
  CoordinatorInfo? _info;

  @override
  CoordinatorInfo? getCoordinatorInfoByPubkey(String pubkey) => _info;

  @override
  Future<void> checkCoordinatorHealth(String pubKey) async =>
      _info = currentInfo;

  @override
  Future<ReserveOfferResult> reserveOffer(
    String offerId,
    String takerId,
    String coordinatorPubkey, {
    String? takerLightningAddress,
    String? takerInvoice,
    String? takerOffer,
    String? bank,
  }) async => demanded == null
      ? (reservedAt: null, offer: _reserved, bond: null)
      : (reservedAt: null, offer: null, bond: demanded);

  @override
  Future<TakerBondStatus> getTakerBond(
    String o,
    String c, {
    String? paymentHash,
  }) async => status;

  /// Deposits that only the coordinator remembers.
  List<({TakerBondInfo bond, Offer offer})>? stored;
  int listed = 0;

  @override
  List<CoordinatorRecord> get discoveredCoordinators => [
    if (stored != null)
      CoordinatorRecord(
        pubkeyHex: 'coordinator',
        info: CoordinatorInfo.fromJson(const {
          'name': 'c',
          'maker_fee': 0.5,
          'taker_fee': 0.5,
          'min_amount_sats': 1000,
          'max_amount_sats': 250000,
          'reservation_seconds': 30,
          'currencies': ['PLN'],
          'taker_bond_percent': 5,
        }),
      ),
  ];

  @override
  Future<List<({TakerBondInfo bond, Offer offer})>> listTakerBonds(
    String coordinatorPubkey,
  ) async {
    listed++;
    return stored!;
  }

  @override
  Future<TakerBondInfo?> requestBondReview(
    String o,
    String c, {
    required String paymentHash,
    required String note,
  }) async {
    reviews.add((paymentHash, note));
    return null;
  }

  @override
  Future<TakerBondStatus> cancelTakerBond(
    String o,
    String c, {
    String? paymentHash,
  }) async {
    cancels++;
    return status;
  }

  @override
  Future<TakerBondInfo?> claimTakerBond(
    String o,
    String c,
    ReceivingPayment payout, {
    String? paymentHash,
  }) async {
    claims.add(payout);
    return _bond(state: 'refunded');
  }
}

class _Wallet extends Fake implements Wallet {
  @override
  String get id => 'w1';
  @override
  String get name => 'My wallet';
  @override
  bool get canSend => true;
  @override
  bool get canReceive => true;
  @override
  Set<String> get supportedUnits => {'sat'};
  @override
  bool get supportsBolt11InvoiceReceive => true;
  @override
  bool get supportsBip321Receive => false;
}

class _Wallets extends Fake implements Wallets {
  _Wallets(this.onSend);
  final Future<PayInvoiceResponse> Function(String invoice) onSend;
  final _wallet = _Wallet();
  final received = <int>[];

  @override
  List<Wallet> getWalletsForUnit(String unit) => [_wallet];
  @override
  Wallet? get defaultWalletForSending => _wallet;
  @override
  Wallet? get defaultWalletForReceiving => _wallet;
  @override
  Future<PayInvoiceResponse> send({
    String? walletId,
    required String invoice,
    Duration? timeout,
  }) => onSend(invoice);
  @override
  Future<String> receive({String? walletId, required int amountSats}) async {
    received.add(amountSats);
    return 'lnbc15u1refund';
  }
}

class _Ndk extends Fake implements Ndk {
  _Ndk(this.wallets);
  @override
  final Wallets wallets;
}

class _ActiveOffer extends StateNotifier<Offer?>
    implements ActiveOfferNotifier {
  _ActiveOffer() : super(null);
  @override
  Future<void> setActiveOffer(Offer? offer) async => state = offer;
  Offer? get current => state;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Api api;
  late _ActiveOffer activeOffer;
  setUp(() {
    api = _Api();
    activeOffer = _ActiveOffer();
    SharedPreferences.setMockInitialValues({});
  });

  group('invoice check', () {
    FundingInvoice check(TakerBondInfo bond, {double percent = 5}) =>
        validateTakerBond(
          offer: _offer,
          bond: bond,
          advertisedPercent: percent,
          network: 'mainnet',
        );

    test('accepts the advertised deposit', () {
      final bond = _bond();
      expect(check(bond).invoice, bond.invoice!.toLowerCase());
      expect(() => check(_bond(), percent: 0), returnsNormally);
    });

    test('rejects more than advertised, or an invoice for another amount', () {
      expect(() => check(_bond(), percent: 1), throwsFormatException);
      expect(() => check(_bond(sats: 1501)), throwsFormatException);
      expect(() => check(_bond(sats: 1000)), throwsFormatException);
    });
  });

  /// Pages inside bars that stay visible, like the app's shell.
  late GoRouter router;
  GoRouter appRouter(Widget home) => router = GoRouter(
    routes: [
      ShellRoute(
        builder: (_, _, child) => Column(
          children: [
            const Text('app bar'),
            Expanded(child: child),
          ],
        ),
        routes: [
          GoRoute(path: '/', builder: (_, _) => home),
          GoRoute(
            path: TakerBondScreen.routeName,
            builder: (_, state) =>
                TakerBondScreen(state.extra! as TakerBondRequest),
          ),
          GoRoute(
            path: TakerBondSettingsScreen.routeName,
            builder: (_, _) => const TakerBondSettingsScreen(),
          ),
          GoRoute(path: '/wallet', builder: (_, _) => const Text('wallets')),
          GoRoute(path: '/flow', builder: (_, _) => const Text('trade')),
        ],
      ),
    ],
  );

  /// Taps "take" and returns a getter for what came back.
  Future<({Object? Function() result, bool Function() finished})> take(
    WidgetTester tester, {
    Ndk? ndk,
  }) async {
    Object? result;
    var finished = false;
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            apiServiceProvider.overrideWithValue(api),
            ndkProvider.overrideWithValue(ndk),
            activeOfferProvider.overrideWith((ref) => activeOffer),
          ],
          child: MaterialApp.router(
            routerConfig: appRouter(
              Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () async {
                    try {
                      result = await reserveOfferWithBond(
                        context,
                        ref,
                        _offer,
                        'taker',
                      );
                    } catch (e) {
                      result = e;
                    }
                    finished = true;
                  },
                  child: const Text('take'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('take'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    return (result: () => result, finished: () => finished);
  }

  Offer? offerOf(Object? result) => (result as ReserveOfferResult?)?.offer;

  testWidgets('no deposit asked: reserves without a screen', (tester) async {
    api.demanded = null;
    final taken = await take(tester);
    expect(find.byType(TakerBondScreen), findsNothing);
    expect(offerOf(taken.result()), _reserved);
  });

  testWidgets('manual payment ends in the reservation', (tester) async {
    final taken = await take(tester);
    expect(find.byType(TakerBondScreen), findsOneWidget);
    expect(find.text('app bar'), findsOneWidget);
    expect(find.byKey(const Key('taker_bond_pay')), findsNothing);
    expect(taken.finished(), isFalse);

    api.status = (bond: _bond(state: 'held'), offer: _reserved);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(offerOf(taken.result()), _reserved);
    expect(find.byType(TakerBondScreen), findsNothing);
  });

  testWidgets('without a wallet, tells how to pay deposits automatically', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = appRouter(
      Consumer(
        builder: (context, ref, _) => TextButton(
          onPressed: () => reserveOfferWithBond(context, ref, _offer, 'taker'),
          child: const Text('take'),
        ),
      ),
    );
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            apiServiceProvider.overrideWithValue(api),
            ndkProvider.overrideWithValue(null),
            publicKeyProvider.overrideWith((ref) async => 'taker'),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    await tester.tap(find.text('take'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('taker_bond_set_up')));
    await tester.pumpAndSettle();
    // The invoice must not stay payable behind the settings.
    expect(api.cancels, 1);
    expect(find.byType(TakerBondScreen), findsNothing);
    await tester.tap(find.byKey(const Key('taker_bond_connect_wallet')));
    await tester.pumpAndSettle();
    expect(find.text('wallets'), findsOneWidget);
  });

  testWidgets('closing cancels the invoice', (tester) async {
    final taken = await take(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(api.cancels, 1);
    expect(taken.finished(), isTrue);
    expect(taken.result(), isNull);
  });

  testWidgets('closing just after paying keeps the reservation', (
    tester,
  ) async {
    final taken = await take(tester);
    api.status = (bond: _bond(state: 'held'), offer: _reserved);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(offerOf(taken.result()), _reserved);
  });

  testWidgets('leaving through the app bar cancels the invoice too', (
    tester,
  ) async {
    final taken = await take(tester);
    router.go('/wallet');
    await tester.pumpAndSettle();
    expect(find.byType(TakerBondScreen), findsNothing);
    expect(api.cancels, 1);
    expect(taken.finished(), isTrue);
    expect(taken.result(), isNull);
    expect(find.text('wallets'), findsOneWidget);
  });

  testWidgets('if it was paid by then, the trade opens', (tester) async {
    await take(tester);
    api.status = (bond: _bond(state: 'held'), offer: _reserved);
    router.go('/wallet');
    await tester.pumpAndSettle();
    expect(activeOffer.current?.id, _reserved.id);
    expect(activeOffer.current?.takerPubkey, 'taker');
    expect(find.text('trade'), findsOneWidget);
  });

  testWidgets('a payment is noticed below another page', (tester) async {
    final taken = await take(tester);
    unawaited(router.push('/wallet'));
    await tester.pumpAndSettle();
    expect(api.cancels, 0);
    api.status = (bond: _bond(state: 'held'), offer: _reserved);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(offerOf(taken.result()), _reserved);
    // Only the caller replaces the pages; nothing else was closed.
    expect(find.text('wallets'), findsOneWidget);
    router.go('/flow');
    await tester.pumpAndSettle();
    expect(api.cancels, 0);
  });

  testWidgets('says so when someone else was faster', (tester) async {
    await take(tester);
    api.status = (bond: _bond(state: 'released'), offer: null);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    // An older coordinator, which does not say why.
    expect(find.byKey(const Key('taker_bond_ended')), findsOneWidget);
    expect(find.byKey(const Key('taker_bond_ended_title')), findsNothing);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byType(TakerBondScreen), findsNothing);
  });

  final texts = AppLocale.en.buildSync().takerBond;

  for (final (reason, title, body, tip) in [
    (kOfferTaken, texts.takenTitle, texts.takenBody, true),
    (kBondNotPaidInTime, texts.timeUpTitle, texts.timeUpBody, false),
    (kOfferClosed, texts.closedTitle, texts.closedBody, false),
  ]) {
    testWidgets('explains the end of a deposit: $reason', (tester) async {
      await take(tester);
      api.status = (
        bond: _bond(state: 'releasing', reason: reason),
        offer: null,
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text(title), findsOneWidget);
      expect(find.text(body), findsOneWidget);
      expect(find.text(texts.ifPaid), findsOneWidget);
      expect(
        find.byKey(const Key('taker_bond_faster')),
        tip ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.byKey(const Key('taker_bond_back')));
      await tester.pumpAndSettle();
      expect(find.byType(TakerBondScreen), findsNothing);
      expect(api.cancels, 0);
    });
  }

  test('a refused reservation is explained', () {
    final t = AppLocale.en.buildSync();
    String text(String code) =>
        reservationErrorText(t, NostrException('raw', code: code));
    expect(text(kOfferTaken), contains(texts.takenBody));
    expect(text(kOfferClosed), texts.closedBody);
    expect(text('OTHER'), contains('raw'));
  });

  testWidgets('pays only on tap unless automatic payment is on', (
    tester,
  ) async {
    final sent = <String>[];
    final ndk = _Ndk(
      _Wallets((invoice) async {
        sent.add(invoice);
        throw TimeoutException('held');
      }),
    );
    await take(tester, ndk: ndk);
    expect(sent, isEmpty);
    expect(find.byKey(const Key('taker_bond_tip')), findsNothing);
    expect(find.byType(SwitchListTile), findsOneWidget);
    await tester.tap(find.byKey(const Key('taker_bond_pay')));
    await tester.pump();
    expect(sent, hasLength(1));
    // A held payment times out in the wallet; that is not an error.
    expect(find.byKey(const Key('taker_bond_error')), findsNothing);
  });

  testWidgets('automatic payment needs no tap', (tester) async {
    SharedPreferences.setMockInitialValues({'taker_bond_auto_pay': true});
    final ndk = _Ndk(
      _Wallets((_) async {
        api.status = (bond: _bond(state: 'held'), offer: _reserved);
        throw TimeoutException('held');
      }),
    );
    final taken = await take(tester, ndk: ndk);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(offerOf(taken.result()), _reserved);
  });

  testWidgets('failed automatic payment falls back to manual', (tester) async {
    SharedPreferences.setMockInitialValues({'taker_bond_auto_pay': true});
    await take(tester, ndk: _Ndk(_Wallets((_) async => throw 'no balance')));
    expect(find.byKey(const Key('taker_bond_error')), findsOneWidget);
    expect(find.byKey(const Key('taker_bond_pay')), findsOneWidget);
    expect(find.byType(TakerBondScreen), findsOneWidget);
  });

  testWidgets('an excessive deposit is refused before any payment', (
    tester,
  ) async {
    api.demanded = _bond(sats: 3000);
    final taken = await take(tester);
    expect(taken.result(), isFormatException);
    expect(find.byType(TakerBondScreen), findsNothing);
  });

  testWidgets('a deposit that was just raised is accepted, but not paid '
      'automatically', (tester) async {
    SharedPreferences.setMockInitialValues({'taker_bond_auto_pay': true});
    final sent = <String>[];
    api
      ..demanded = _bond(sats: 3000, hrp: 'lnbc30u')
      ..currentInfo = CoordinatorInfo.fromJson(const {
        'name': 'c',
        'maker_fee': 0.5,
        'taker_fee': 0.5,
        'min_amount_sats': 1000,
        'max_amount_sats': 250000,
        'reservation_seconds': 30,
        'currencies': ['PLN'],
        'taker_bond_percent': 10,
      });
    await take(
      tester,
      ndk: _Ndk(
        _Wallets((invoice) async {
          sent.add(invoice);
          throw TimeoutException('held');
        }),
      ),
    );
    expect(find.byType(TakerBondScreen), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('settings store the switch and the wallet', (tester) async {
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            ndkProvider.overrideWithValue(
              _Ndk(_Wallets((_) async => throw 'unused')),
            ),
          ],
          child: const MaterialApp(home: TakerBondSettingsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My wallet'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('taker_bond_auto_pay'), isTrue);
    expect(prefs.getString('taker_bond_wallet_id'), 'w1');
  });

  ProviderContainer container({List<Override> overrides = const []}) {
    final result = ProviderContainer(
      overrides: [
        initializedApiServiceProvider.overrideWith((ref) async => api),
        publicKeyProvider.overrideWith((ref) async => 'taker'),
        activeOfferProvider.overrideWith((ref) => _ActiveOffer()),
        ndkProvider.overrideWithValue(
          _Ndk(_Wallets((_) async => throw 'unused')),
        ),
        ...overrides,
      ],
    );
    addTearDown(result.dispose);
    return result;
  }

  test('a deposit that a ruling gave back is claimed once', () async {
    final refs = container();
    final bonds = refs.read(takerBondsProvider.notifier);
    await bonds.remember(_offer, 'taker', _bond());

    api.status = (bond: _bond(state: 'secured'), offer: null);
    await bonds.check();
    expect(api.claims, isEmpty);

    api.status = (bond: _bond(state: 'refundDue'), offer: null);
    await bonds.check();
    await bonds.check();
    expect(api.claims.single.bolt11, 'lnbc15u1refund');
    expect(refs.read(takerBondsProvider).single.bond!.state, 'refunded');
  });

  test('a reinstalled app finds and collects a deposit it is owed', () async {
    final owed = _bond(state: 'refundDue');
    api.stored = [(bond: owed, offer: _offer)];
    api.status = (bond: owed, offer: null);
    final refs = container();
    final bonds = refs.read(takerBondsProvider.notifier);
    await bonds.check();
    expect(api.claims, hasLength(1));
    expect(refs.read(takerBondsProvider).single.isFinal, isTrue);
    await bonds.check();
    expect(api.claims, hasLength(1));
    expect(api.listed, 1, reason: 'asked once per start');
  });

  test('another identity cannot ask about a deposit', () async {
    final refs = container();
    final bonds = refs.read(takerBondsProvider.notifier);
    await bonds.remember(_offer, 'other identity', _bond());
    api.status = (bond: _bond(state: 'refundDue'), offer: null);
    await bonds.check();
    expect(api.claims, isEmpty);
    expect(refs.read(takerBondsProvider), hasLength(1));
  });

  test('a deposit survives a restart, and a kept one stays known', () async {
    await container()
        .read(takerBondsProvider.notifier)
        .remember(_offer, 'taker', _bond());

    final refs = container();
    final bonds = refs.read(takerBondsProvider.notifier);
    await bonds.loaded;
    final entry = refs.read(takerBondsProvider).single;
    expect(entry.offer.coordinatorPubkey, 'coordinator');
    expect(entry.paymentHash, fundingHash);
    // Unknown until the coordinator answers, so rather warn.
    expect(bonds.atStake('o1'), isNotNull);

    final now = DateTime.now().toUtc();
    api.status = (
      bond: _bond(
        state: 'forfeited',
        reviewUntil: now.add(const Duration(hours: 1)),
      ),
      offer: null,
    );
    await bonds.check();
    expect(refs.read(takerBondsProvider), hasLength(1));
    expect(bonds.atStake('o1'), isNull);

    api.status = (
      bond: _bond(
        state: 'forfeited',
        reviewUntil: now.subtract(const Duration(hours: 1)),
      ),
      offer: null,
    );
    await bonds.check();
    final later = container();
    await later.read(takerBondsProvider.notifier).loaded;
    final kept = later.read(takerBondsProvider).single;
    expect(kept.bond!.state, 'forfeited');
    expect(kept.isFinal, isTrue);
    expect(kept.held, isTrue);
  });

  test('a deposit that never reserved the offer is forgotten', () async {
    final refs = container();
    final bonds = refs.read(takerBondsProvider.notifier);
    await bonds.remember(_offer, 'taker', _bond());
    api.status = (
      bond: _bond(state: 'released', reason: kOfferTaken),
      offer: null,
    );
    await bonds.check();
    expect(refs.read(takerBondsProvider), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('taker_bonds_open'), isEmpty);
  });

  test(
    'a returned deposit is remembered as held, and not asked for again',
    () async {
      final refs = container();
      final bonds = refs.read(takerBondsProvider.notifier);
      await bonds.remember(_offer, 'taker', _bond());
      // An older coordinator, which does not send the time it was held.
      api.status = (bond: _bond(state: 'held'), offer: null);
      await bonds.check();
      api.status = (bond: _bond(state: 'released'), offer: null);
      await bonds.check();
      final entry = refs.read(takerBondsProvider).single;
      expect((entry.held, entry.bond!.state), (true, 'released'));
      api.status = (bond: null, offer: null);
      await bonds.check();
      expect(refs.read(takerBondsProvider), hasLength(1));
    },
  );

  group('my offers', () {
    setUpAll(initializeDateFormatting);

    TakerBondEntry entry(TakerBondInfo bond, {String id = 'o1'}) =>
        TakerBondEntry(
          offer: _offer.copyWith(id: id),
          takerPubkey: 'taker',
          paymentHash: bond.paymentHash,
          amountSats: bond.amountSats,
          bond: bond,
        );
    final heldAt = DateTime.utc(2026, 1, 1, 0, 1);

    test('an offer lost with its deposit is added as ended', () {
      final offers = withDepositOffers(const [], [
        entry(_bond(state: 'forfeited')),
      ]);
      expect(offers.single.status, OfferStatus.cancelled);
      expect(offers.single.statusRaw, 'cancelled');
      expect(offers.single.takerPubkey, 'taker');
    });

    test('a running one is shown as reserved', () {
      final offers = withDepositOffers(const [], [entry(_bond(state: 'held'))]);
      expect(offers.single.statusRaw, 'reserved');
    });

    test('a stale reservation ends, a finished or newer one is kept', () {
      Offer shown(Offer local, TakerBondInfo bond) =>
          withDepositOffers([local], [entry(bond)]).single;
      final reserved = _reserved.copyWith(reservedAt: heldAt);
      final kept = _bond(state: 'forfeited', heldAt: heldAt);
      expect(shown(reserved, kept).status, OfferStatus.cancelled);
      expect(
        shown(reserved, _bond(state: 'released', heldAt: heldAt)).status,
        OfferStatus.cancelled,
      );
      for (final local in [
        reserved.copyWith(status: OfferStatus.takerPaid),
        reserved.copyWith(status: OfferStatus.dispute, disputeAt: heldAt),
        reserved.copyWith(reservedAt: heldAt.add(const Duration(hours: 1))),
      ]) {
        expect(shown(local, kept), local);
      }
    });

    for (final (state, reviewable) in [
      ('held', false),
      ('released', false),
      ('forfeited', true),
      ('inReview', true),
      ('secured', false),
      ('refunding', false),
    ]) {
      testWidgets('list and details show the result: $state', (tester) async {
        tester.view.physicalSize = const Size(800, 2000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final bond = _bond(
          state: state,
          heldAt: heldAt,
          reviewUntil: state == 'forfeited'
              ? DateTime.now().toUtc().add(const Duration(hours: 1))
              : null,
        );
        SharedPreferences.setMockInitialValues({
          'taker_bonds_open': [jsonEncode(entry(bond).toJson())],
        });
        api.status = (bond: bond, offer: null);
        final refs = container(
          overrides: [
            myOffersProvider.overrideWith((ref) async => <Offer>[]),
            apiServiceProvider.overrideWithValue(api),
            coordinatorRecordByPubkeyProvider(
              'coordinator',
            ).overrideWithValue(null),
          ],
        );
        await refs.read(publicKeyProvider.future);
        await refs.read(takerBondsProvider.notifier).loaded;
        final router = GoRouter(
          routes: [
            GoRoute(path: '/', builder: (_, _) => const MyOffersScreen()),
            GoRoute(
              path: '/my-offers/:id',
              builder: (_, state) =>
                  LocalOfferDetailsScreen(offerId: state.pathParameters['id']!),
            ),
          ],
        );
        await tester.pumpWidget(
          TranslationProvider(
            child: UncontrolledProviderScope(
              container: refs,
              child: MaterialApp.router(routerConfig: router),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(FilterChip).first);
        await tester.pumpAndSettle();
        final result = depositResult(AppLocale.en.buildSync(), bond);
        expect(find.textContaining(': ${result.label}'), findsOneWidget);
        await tester.tap(find.byType(OfferListTile));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('deposit_result')), findsOneWidget);
        expect(find.text(result.info), findsOneWidget);
        expect(
          find.byKey(const Key('deposit_review')),
          reviewable ? findsOneWidget : findsNothing,
        );
      });
    }
  });

  /// Pumps [child] with the deposit [bond] remembered.
  Future<ProviderContainer> pumpWithBond(
    WidgetTester tester,
    TakerBondInfo bond,
    Widget child, {
    Offer? offer,
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final refs = container();
    await refs.read(publicKeyProvider.future);
    await refs
        .read(takerBondsProvider.notifier)
        .remember(offer ?? _offer, 'taker', bond);
    await tester.pumpWidget(
      TranslationProvider(
        child: UncontrolledProviderScope(
          container: refs,
          child: MaterialApp(home: child),
        ),
      ),
    );
    return refs;
  }

  group('leaving an offer', () {
    Future<BondLossChoice? Function()> leave(
      WidgetTester tester,
      TakerBondInfo bond, {
      bool reviewable = true,
    }) async {
      BondLossChoice? choice;
      await pumpWithBond(
        tester,
        bond,
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () async => choice = await confirmBondLoss(
              context,
              ref,
              _offer,
              reviewable: reviewable,
            ),
            child: const Text('leave'),
          ),
        ),
      );
      await tester.tap(find.text('leave'));
      await tester.pumpAndSettle();
      return () => choice;
    }

    testWidgets('names the amount and offers a review', (tester) async {
      final choice = await leave(tester, _bond(state: 'held'));
      expect(find.textContaining(RegExp(r'1.?500')), findsOneWidget);
      await tester.tap(find.byKey(const Key('bond_loss_review')));
      await tester.pumpAndSettle();
      expect(choice(), BondLossChoice.cancelAndReview);
    });

    testWidgets('no review without a failed code; dismissing stays', (
      tester,
    ) async {
      final choice = await leave(
        tester,
        _bond(state: 'held'),
        reviewable: false,
      );
      expect(find.byKey(const Key('bond_loss_review')), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(choice(), BondLossChoice.stay);
    });

    testWidgets('does not ask when no deposit is at stake', (tester) async {
      final choice = await leave(tester, _bond(state: 'released'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(choice(), BondLossChoice.cancel);
    });
  });

  testWidgets('a kept deposit is shown and its review can be requested', (
    tester,
  ) async {
    final kept = _bond(
      state: 'forfeited',
      reviewUntil: DateTime.now().toUtc().add(const Duration(hours: 1)),
    );
    api.status = (bond: kept, offer: null);
    await pumpWithBond(tester, kept, const Scaffold(body: TakerBondNotices()));
    await tester.pump();
    expect(find.byType(ListTile), findsOneWidget);

    await pumpWithBond(
      tester,
      kept,
      TakerBondReviewScreen(paymentHash: kept.paymentHash),
    );
    await tester.pump();
    FilledButton send() =>
        tester.widget(find.byKey(const Key('bond_review_send')));
    expect(send().onPressed, isNull);
    await tester.enterText(
      find.byKey(const Key('bond_review_note')),
      ' The terminal froze. ',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('bond_review_send')));
    await tester.pump();
    expect(api.reviews, [(kept.paymentHash, 'The terminal froze.')]);
    await tester.pumpWidget(const SizedBox());
  });

  for (final decided in [false, true]) {
    testWidgets(
      'the review conversation is ${decided ? 'read-only after '
                'the ruling' : 'open during the review'}',
      (tester) async {
        final bond = _bond(
          state: decided ? 'forfeited' : 'inReview',
          reviewDecidedAt: decided ? DateTime.utc(2026, 1, 2) : null,
        );
        api.status = (bond: bond, offer: null);
        await pumpWithBond(
          tester,
          bond,
          TakerBondReviewScreen(paymentHash: bond.paymentHash),
          offer: _offer.copyWith(coordinatorPubkey: '01' * 32),
        );
        await tester.pump();
        final card = tester.widget<DisputeConversationCard>(
          find.byType(DisputeConversationCard),
        );
        expect(card.offer.status == OfferStatus.dispute, !decided);
        if (decided) {
          expect(
            find.text(
              AppLocale.en.buildSync().takerBond.result.keptAfterReviewInfo,
            ),
            findsOneWidget,
          );
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
