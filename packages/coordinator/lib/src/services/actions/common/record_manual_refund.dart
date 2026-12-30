part of '../../coordinator_service.dart';

/// Records that the operator refunded the maker outside the coordinator, and
/// refuses while a refund payment of the coordinator may still go through: the
/// maker would be paid twice. A refund that starts at the same time changes the
/// offer's state first, and then this transition is not applied.
class RecordManualRefundAction extends FlowAction {
  static const int maxNoteLength = 500;

  @override
  String get name => 'record_manual_refund';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async {
    final attempts =
        await flow._c._dbService.getOutgoingPaymentAttempts(ctx.offer.id);
    for (final attempt in attempts) {
      if (attempt.purpose == RefundMakerAction.purpose &&
          attempt.state != OutgoingPaymentAttemptState.failed) {
        throw StateError('The coordinator already started a refund payment '
            '(${attempt.state.name}). Check it with "Retry maker refund" '
            'instead; marking it as refunded could pay the maker twice.');
      }
    }
    final note = _cleanParam(ctx.params['note']);
    ctx.write.audit.addAll({
      'maker_refund_amount_sats':
          flow._c.disputeDecisionAmounts(ctx.offer).makerRefundSats,
      if (note != null)
        'operator_note': note.length > maxNoteLength
            ? note.substring(0, maxNoteLength)
            : note,
    });
  }
}
