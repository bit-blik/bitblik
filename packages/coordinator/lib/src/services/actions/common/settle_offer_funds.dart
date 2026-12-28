part of '../../coordinator_service.dart';

/// Composite: stamp settlement time and settle the maker's hold invoice.
class SettleOfferFundsAction extends FlowAction {
  @override
  String get name => 'settle_offer_funds';

  @override
  bool get requiresCommittedState => true;

  /// A hold that is gone can never be settled, so the state needs a way out.
  @override
  List<String> validateState(FlowState state) => [
        if (state.transitions.any((t) => t.onFailTarget == null))
          'state "${state.name}": settle_offer_funds needs on_fail',
      ];

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async {
    ctx.write.settledAt = ctx.now;
    final offer = ctx.offer;
    final backend = flow._c._paymentBackend;
    final preimage = offer.holdInvoicePreimage;
    final paymentHash = offer.holdInvoicePaymentHash;
    if (backend == null || preimage == null || paymentHash == null) {
      throw StateError('Cannot settle offer ${offer.id}: missing payment '
          'backend, preimage, or payment hash.');
    }
    for (var attempt = 1;; attempt++) {
      try {
        await backend.settleInvoice(preimageHex: preimage);
        return;
      } catch (_) {
        // Settlement is idempotent at the flow level: if the backend applied it
        // before a crash/transport error, finalize without issuing it again.
        final invoice =
            await backend.lookupInvoice(paymentHashHex: paymentHash);
        if (invoice.status == InvoiceStatus.SETTLED) return;
        if (invoice.error != null || invoice.status != InvoiceStatus.CANCELED) {
          rethrow;
        }
        // Some wallets report a hold past its BOLT11 expiry as canceled while
        // they still have it, so believe it only after a second refusal.
        if (attempt == 2) {
          AppLogger.severe(
              'HOLD LOST: offer ${offer.id} (${offer.amountSats} sats) cannot '
              'be settled, the wallet returned the payment to the maker.',
              offerId: offer.id);
          throw const FlowTransitionFailure(
              'Hold invoice was returned to the maker before settlement');
        }
      }
    }
  }
}
