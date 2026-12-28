/// Life of a taker bond: a hold invoice an unproven taker pays before their
/// reservation counts.
///
/// `releasing`, `securing`, `forfeiting` and `refunding` are decisions already
/// committed to the database whose wallet call may still have to be (re)tried.
enum TakerBondState {
  /// Invoice handed out, not paid. Does not block the offer.
  pending,

  /// Paid and held by the wallet; the taker has the offer.
  held,

  /// Give the held payment back.
  releasing,
  released,

  /// Collect the payment because of a dispute, so it cannot expire meanwhile.
  securing,
  secured,

  /// Keep the payment.
  forfeiting,
  forfeited,

  /// Kept, but the taker asked the operator to look at it again.
  inReview,

  /// Collected, but owed back to the taker, who must supply an invoice.
  refundDue,
  refunding,
  refunded;

  /// States with a wallet call to make or to watch.
  static const List<TakerBondState> open = [
    pending,
    releasing,
    securing,
    forfeiting,
    refunding,
  ];
}

/// What an offer transition does to the bond of the offer's current taker.
enum TakerBondDecision {
  /// Return it: cancels the hold, or owes a refund if already collected.
  release,

  /// Keep it.
  forfeit,

  /// Collect it now, decide later (dispute).
  secure,
}

class TakerBond {
  final String paymentHash;
  final String offerId;
  final String takerPubkey;
  final String paymentSystem;
  final String backendType;
  final int amountSats;
  final String preimage;
  final String? invoice;
  final TakerBondState state;

  /// The `reserve_offer` parameters, replayed once the bond is held.
  final Map<String, dynamic> reserveParams;
  final String? clientVersion;
  final String? refundInvoice;
  final String? refundOffer;
  final String? reason;
  final DateTime expiresAt;

  /// When the taker got the offer, and when the bond's outcome was decided.
  final DateTime? heldAt;
  final DateTime? decidedAt;

  /// The taker's explanation. A bond is reviewed at most once.
  final String? reviewNote;
  final DateTime? reviewRequestedAt;
  final DateTime? reviewDecidedAt;

  /// Time of the last state change; null before the bond is stored.
  final DateTime? updatedAt;

  const TakerBond({
    required this.paymentHash,
    required this.offerId,
    required this.takerPubkey,
    required this.paymentSystem,
    required this.backendType,
    required this.amountSats,
    required this.preimage,
    this.invoice,
    this.state = TakerBondState.pending,
    this.reserveParams = const {},
    this.clientVersion,
    this.refundInvoice,
    this.refundOffer,
    this.reason,
    required this.expiresAt,
    this.heldAt,
    this.decidedAt,
    this.reviewNote,
    this.reviewRequestedAt,
    this.reviewDecidedAt,
    this.updatedAt,
  });

  /// What the taker and the coordinator operator may see. Never the preimage.
  Map<String, dynamic> toRpcJson() => {
        'state': state.name,
        'amount_sats': amountSats,
        'payment_hash': paymentHash,
        'expires_at': expiresAt.toUtc().toIso8601String(),
        if (state == TakerBondState.pending) 'invoice': invoice,
        if (reason != null) 'reason': reason,
        if (heldAt != null) 'held_at': heldAt!.toUtc().toIso8601String(),
        if (reviewRequestedAt != null)
          'review_requested_at': reviewRequestedAt!.toUtc().toIso8601String(),
        if (reviewDecidedAt != null)
          'review_decided_at': reviewDecidedAt!.toUtc().toIso8601String(),
      };
}
