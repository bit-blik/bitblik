import 'package:bitblik_core/core.dart';
import 'package:bitblik_coordinator/src/services/coordinator_service.dart';
import 'package:mockito/mockito.dart';
import 'package:test/test.dart';

import 'test_mocks.mocks.dart';

void main() {
  late MockDatabaseService db;
  late CoordinatorService service;

  Offer offer(String id, OfferStatus status) => Offer(
        id: id,
        amountSats: 10000,
        makerFees: 50,
        status: status,
        fiatAmount: 100,
        fiatCurrency: 'PLN',
        createdAt: DateTime.utc(2026),
        makerPubkey: 'maker',
        coordinatorPubkey: 'coordinator',
      );

  setUp(() async {
    db = MockDatabaseService();
    service = CoordinatorService(
      db,
      paymentServiceForTest: MockPaymentService(),
      paymentSystemIdForTest: 'blik',
    );
    await service.init();
    addTearDown(service.shutdown);
  });

  // The database returns the newest offer first.
  Future<String?> current(List<Offer> offers) async {
    when(db.getMyActiveOffers('maker')).thenAnswer((_) async => offers);
    return (await service.getMyCurrentOffer('maker'))?.id;
  }

  test('a later completed trade does not hide an open dispute', () async {
    for (final status in [OfferStatus.dispute, OfferStatus.refundingMaker]) {
      expect(
        await current([
          offer('completed', OfferStatus.takerPaid),
          offer('contested', status),
        ]),
        'contested',
      );
    }
  });

  test('a running trade comes first and completed ones remain a fallback',
      () async {
    expect(
      await current([
        offer('running', OfferStatus.reserved),
        offer('contested', OfferStatus.dispute),
      ]),
      'running',
    );
    expect(await current([offer('completed', OfferStatus.takerPaid)]),
        'completed');
    expect(await current([]), isNull);
  });
}
