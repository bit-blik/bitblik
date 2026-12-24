import 'package:bitblik/i18n/gen/strings.g.dart';
import 'package:bitblik/src/providers/providers.dart';
import 'package:bitblik/src/screens/coordinator_details_screen.dart';
import 'package:bitblik/src/settings/app_preferences.dart';
import 'package:bitblik_core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Connectivity extends StateNotifier<Map<String, RelayStatus>>
    implements RelayConnectivityNotifier {
  _Connectivity() : super(const {});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DisplayUnit extends StateNotifier<BitcoinDisplayUnit>
    implements BitcoinDisplayUnitNotifier {
  _DisplayUnit() : super(BitcoinDisplayUnit.sats);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final pubkey = '01' * 32;

  Future<void> pump(WidgetTester tester, CoordinatorRecord record) async {
    await LocaleSettings.setLocale(AppLocale.en);
    await tester.pumpWidget(
      TranslationProvider(
        child: ProviderScope(
          overrides: [
            coordinatorRecordByPubkeyProvider(pubkey).overrideWithValue(record),
            coordinatorInfoEventSourcesProvider(
              pubkey,
            ).overrideWith((ref) async => const []),
            relayConnectivityProvider.overrideWith((ref) => _Connectivity()),
            bitcoinDisplayUnitProvider.overrideWith((ref) => _DisplayUnit()),
          ],
          child: MaterialApp(home: CoordinatorDetailsScreen(pubkey: pubkey)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the taker deposit only when there is one', (tester) async {
    CoordinatorRecord asking(double percent) => CoordinatorRecord(
      pubkeyHex: pubkey,
      info: CoordinatorInfo.fromJson({
        'name': 'c',
        'maker_fee': 0.5,
        'taker_fee': 0.5,
        'min_amount_sats': 1000,
        'max_amount_sats': 250000,
        'reservation_seconds': 30,
        'currencies': ['PLN'],
        'taker_bond_percent': percent,
      }),
    );
    await pump(tester, asking(2.5));
    expect(find.text('Taker deposit'), findsOneWidget);
    expect(find.text('2.5%'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await pump(tester, asking(0));
    expect(find.text('Taker deposit'), findsNothing);
  });

  testWidgets('shows Nostr profile button without coordinator info metadata', (
    tester,
  ) async {
    await pump(tester, CoordinatorRecord(pubkeyHex: pubkey));
    final profileButton = find.text('Open Nostr profile');
    await tester.scrollUntilVisible(profileButton, 300);
    expect(profileButton, findsOneWidget);
  });
}
