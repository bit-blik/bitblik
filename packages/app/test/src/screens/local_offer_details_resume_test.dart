import 'package:bitblik/i18n/gen/strings.g.dart';
import 'package:bitblik/src/providers/providers.dart';
import 'package:bitblik/src/screens/local_offer_details_screen.dart';
import 'package:bitblik/src/services/api_service_nostr.dart';
import 'package:bitblik/src/services/key_service.dart';
import 'package:bitblik_core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _coordinator =
    'c6047f9441ed7d6d3045406e95c07cd85c778e4b8cef3ca7abac09b95c709ee5';

Offer _offer(String id, OfferStatus status) => Offer(
  id: id,
  amountSats: 1000,
  makerFees: 10,
  status: status,
  fiatAmount: 100,
  fiatCurrency: 'PLN',
  createdAt: DateTime.utc(2026, 9, 14),
  makerPubkey: 'maker',
  takerPubkey: 'taker',
  coordinatorPubkey: _coordinator,
);

class _Keys extends Fake implements KeyService {
  @override
  String get publicKeyHex => 'maker';
}

class _Api extends Fake implements ApiServiceNostr {
  @override
  CoordinatorInfo? getCoordinatorInfoByPubkey(String pubkey) => null;
}

class _ActiveOffer extends StateNotifier<Offer?>
    implements ActiveOfferNotifier {
  _ActiveOffer(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(initializeDateFormatting);

  for (final (status, resumable) in [
    (OfferStatus.dispute, true),
    (OfferStatus.refundingMaker, true),
    (OfferStatus.reserved, true),
    (OfferStatus.refundedMaker, false),
    (OfferStatus.created, false),
  ]) {
    testWidgets('inactive ${status.name} offer resumable: $resumable', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await LocaleSettings.setLocale(AppLocale.en);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 4000);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        TranslationProvider(
          child: ProviderScope(
            overrides: [
              myOffersProvider.overrideWith(
                (ref) async => [_offer('mine', status)],
              ),
              activeOfferProvider.overrideWith(
                (ref) => _ActiveOffer(_offer('newer', OfferStatus.funded)),
              ),
              keyServiceProvider.overrideWithValue(_Keys()),
              publicKeyProvider.overrideWith((ref) async => 'maker'),
              apiServiceProvider.overrideWithValue(_Api()),
              initializedApiServiceProvider.overrideWith(
                (ref) async => throw StateError('offline'),
              ),
              coordinatorRecordByPubkeyProvider(
                _coordinator,
              ).overrideWithValue(null),
            ],
            child: const MaterialApp(
              home: LocalOfferDetailsScreen(offerId: 'mine'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.text(t.myOffers.details.continueActiveOffer),
        resumable ? findsOneWidget : findsNothing,
      );
    });
  }
}
