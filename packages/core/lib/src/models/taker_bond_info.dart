/// Values of [TakerBondInfo.reason], and codes of a refused reservation, that
/// apps explain in their own words. Others are only meant for logs.
const String kOfferTaken = 'OFFER_TAKEN';
const String kOfferClosed = 'OFFER_CLOSED';
const String kBondNotPaidInTime = 'NOT_PAID_IN_TIME';

/// Deposit for an offer of [amountSats]: [percent] of it, rounded up.
int takerBondSats(int amountSats, double percent) {
  final sats = (amountSats * percent / 100).ceil();
  return sats < 1 ? 1 : sats;
}

/// A taker's deposit as the coordinator reports it to that taker.
class TakerBondInfo {
  /// `pending` (unpaid), `held`, then one of `released` (returned), `forfeited`
  /// (kept), `inReview` (kept, but the operator looks at it again), or `secured` (collected for a dispute) and, when the taker wins,
  /// `refundDue`, `refunding`, `refunded`. `releasing`, `forfeiting` and
  /// `securing` are the same outcomes, not yet completed.
  final String state;
  final int amountSats;
  final String paymentHash;

  /// When an unpaid deposit can no longer be paid.
  final DateTime? expiresAt;

  /// Only while `pending`.
  final String? invoice;
  final String? reason;

  /// Until when the taker may ask the operator to review a kept deposit; null
  /// when that is not possible.
  final DateTime? reviewUntil;

  /// When an open review ends without a ruling; the deposit then stays kept.
  final DateTime? reviewEndsAt;

  /// When the operator ruled, or the review ended.
  final DateTime? reviewDecidedAt;

  const TakerBondInfo({
    required this.state,
    required this.amountSats,
    required this.paymentHash,
    this.expiresAt,
    this.invoice,
    this.reason,
    this.reviewUntil,
    this.reviewEndsAt,
    this.reviewDecidedAt,
    this.heldAt,
  });

  /// When it reserved the offer; null if it never did. Older coordinators do
  /// not say.
  final DateTime? heldAt;

  bool get isPending => state == 'pending';

  /// It reserved the offer, whatever happened to it later.
  bool get wasHeld =>
      heldAt != null ||
      !const {'pending', 'releasing', 'released'}.contains(state);
  bool get isRefundDue => state == 'refundDue';

  bool get isInReview => state == 'inReview';

  /// The taker's trade is still running with this deposit.
  bool get isAtStake => isPending || state == 'held';

  bool canRequestReview([DateTime? now]) =>
      reviewUntil?.isAfter((now ?? DateTime.now()).toUtc()) ?? false;

  /// Nothing more will happen to this deposit.
  bool isFinal([DateTime? now]) =>
      const {'released', 'refunded'}.contains(state) ||
      state == 'forfeited' && !canRequestReview(now);

  static TakerBondInfo? tryParse(Object? json) {
    if (json is! Map) return null;
    final state = json['state'];
    final amount = json['amount_sats'];
    final hash = json['payment_hash'];
    if (state is! String || amount is! int || hash is! String) return null;
    DateTime? time(String key) => DateTime.tryParse('${json[key]}')?.toUtc();
    return TakerBondInfo(
      state: state,
      amountSats: amount,
      paymentHash: hash,
      expiresAt: time('expires_at'),
      invoice: json['invoice'] as String?,
      reason: json['reason'] as String?,
      reviewUntil: time('review_until'),
      reviewEndsAt: time('review_ends_at'),
      reviewDecidedAt: time('review_decided_at'),
      heldAt: time('held_at'),
    );
  }

  /// The inverse of [tryParse].
  Map<String, dynamic> toJson() => {
        'state': state,
        'amount_sats': amountSats,
        'payment_hash': paymentHash,
        for (final (key, time) in [
          ('expires_at', expiresAt),
          ('review_until', reviewUntil),
          ('review_ends_at', reviewEndsAt),
          ('review_decided_at', reviewDecidedAt),
          ('held_at', heldAt),
        ])
          if (time != null) key: time.toUtc().toIso8601String(),
        if (invoice != null) 'invoice': invoice,
        if (reason != null) 'reason': reason,
      };
}
