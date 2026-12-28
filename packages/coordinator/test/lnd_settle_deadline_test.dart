import 'package:bitblik_coordinator/src/generated/lnd/lightning.pb.dart';
import 'package:bitblik_coordinator/src/services/lnd_service.dart';
import 'package:test/test.dart';

void main() {
  InvoiceHTLC htlc(int expiry, [InvoiceHTLCState? state]) => InvoiceHTLC(
      expiryHeight: expiry, state: state ?? InvoiceHTLCState.ACCEPTED);

  test('deadline is 12 blocks before the first held HTLC expires', () {
    final invoice = Invoice(htlcs: [
      htlc(1200),
      htlc(1150),
      htlc(1000, InvoiceHTLCState.CANCELED),
    ]);
    expect(LndService.settleDeadlineOf(invoice), 1138);
  });

  test('no deadline without a held HTLC', () {
    expect(LndService.settleDeadlineOf(Invoice()), isNull);
  });
}
