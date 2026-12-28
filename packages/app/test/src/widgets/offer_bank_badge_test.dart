import 'package:bitblik/src/widgets/offer_bank_badge.dart';
import 'package:bitblik_core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Offer skOffer({
  String? bankId,
  List<String> bankIds = const [],
  String? takerPubkey,
}) =>
    Offer(
      id: 'o1',
      amountSats: 90000,
      makerFees: 0,
      status: OfferStatus.funded,
      fiatAmount: 50,
      fiatCurrency: 'EUR',
      category: OfferCategory.atm,
      createdAt: DateTime.utc(2026),
      makerPubkey: 'm',
      coordinatorPubkey: 'c',
      paymentSystemId: 'sk',
      bankId: bankId,
      bankIds: bankIds,
      takerPubkey: takerPubkey,
    );

Future<void> pump(WidgetTester tester, Offer offer) async {
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: OfferBankBadge(offer: offer))),
  );
}

void main() {
  testWidgets('renders nothing for a bank-agnostic offer', (tester) async {
    await pump(tester, skOffer(bankId: null));
    expect(find.byType(SizedBox), findsWidgets); // the shrink sentinel
    expect(find.textContaining('banka'), findsNothing);
  });

  testWidgets('shows the bank label for a bank-scoped offer', (tester) async {
    await pump(tester, skOffer(bankId: 'tatrabanka'));
    expect(find.textContaining('Tatra banka'), findsOneWidget);
  });

  testWidgets('VÚB (10 min) shows a short-validity warning with minutes',
      (tester) async {
    await pump(tester, skOffer(bankId: 'vub'));
    // Short-validity banks surface the window inline.
    expect(find.textContaining('10 min'), findsOneWidget);
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
  });

  testWidgets('a roomier bank keeps the plain label, no timer accent',
      (tester) async {
    await pump(tester, skOffer(bankId: 'slsp'));
    expect(find.textContaining('min'), findsNothing);
    expect(find.byIcon(Icons.timer_outlined), findsNothing);
    expect(find.byIcon(Icons.account_balance), findsOneWidget);
  });

  // An open multi-bank offer shows every bank, so a VÚB taker spots it even
  // though Tatra banka is the maker's first choice.
  testWidgets('an open multi-bank offer shows a chip per accepted bank',
      (tester) async {
    await pump(
      tester,
      skOffer(bankId: 'tatrabanka', bankIds: ['tatrabanka', 'vub']),
    );
    expect(find.textContaining('Tatra banka'), findsOneWidget);
    expect(find.textContaining('VÚB banka · 10 min'), findsOneWidget);
    expect(find.byIcon(Icons.account_balance), findsOneWidget);
    expect(find.byIcon(Icons.timer_outlined), findsOneWidget);
  });

  // Once taken, only the bank the taker picked matters.
  testWidgets('a taken multi-bank offer shows only the bank it runs on',
      (tester) async {
    await pump(
      tester,
      skOffer(
        bankId: 'vub',
        bankIds: ['tatrabanka', 'vub'],
        takerPubkey: 'taker',
      ),
    );
    expect(find.textContaining('VÚB banka'), findsOneWidget);
    expect(find.textContaining('Tatra banka'), findsNothing);
  });
}
