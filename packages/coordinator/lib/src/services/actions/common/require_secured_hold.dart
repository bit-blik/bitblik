part of '../../coordinator_service.dart';

/// Guards a ruling for the maker: only a hold the coordinator settled can be
/// refunded. If the wallet already returned it, the maker has their funds and a
/// refund would pay them twice, so the transition takes its `on_fail` route.
class RequireSecuredHoldAction extends FlowAction {
  @override
  String get name => 'require_secured_hold';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async {
    if (ctx.offer.settledAt != null) return;
    final hold = await flow._readHold(ctx.offer);
    if (hold.invoice.status == InvoiceStatus.SETTLED) return;
    if (hold.invoice.status == InvoiceStatus.CANCELED) {
      throw const FlowTransitionFailure(
          'Hold invoice was already returned to the maker; nothing to refund');
    }
    throw StateError('Cannot rule for the maker: the hold invoice is '
        '${hold.invoice.status?.name ?? 'unknown'}, not settled.');
  }

  @override
  List<String> validate(
          FlowEngine engine, FlowState state, FlowTransition edge) =>
      [
        if (edge.onFailTarget == null)
          'state "${state.name}": require_secured_hold needs on_fail',
      ];
}
