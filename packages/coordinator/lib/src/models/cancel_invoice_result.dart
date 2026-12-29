enum CancelInvoiceDisposition {
  cancelled,
  alreadyMissing,
}

/// The wallet accepted the cancellation but has not completed it yet, for
/// example because nobody paid the invoice and it can still be paid until it
/// expires. Cancel again later.
class InvoiceCancelPending implements Exception {
  final String paymentHash;

  const InvoiceCancelPending(this.paymentHash);

  @override
  String toString() => 'the wallet has not confirmed yet that invoice '
      '$paymentHash is canceled';
}

class CancelInvoiceResult {
  final CancelInvoiceDisposition disposition;

  const CancelInvoiceResult._(this.disposition);

  const CancelInvoiceResult.cancelled()
      : this._(CancelInvoiceDisposition.cancelled);

  const CancelInvoiceResult.alreadyMissing()
      : this._(CancelInvoiceDisposition.alreadyMissing);

  bool get isCancelled => disposition == CancelInvoiceDisposition.cancelled;

  bool get isAlreadyMissing =>
      disposition == CancelInvoiceDisposition.alreadyMissing;
}
