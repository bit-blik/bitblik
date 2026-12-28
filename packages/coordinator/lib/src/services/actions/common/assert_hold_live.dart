part of '../../coordinator_service.dart';

/// Last check before the taker can be charged: the maker's payment must be held
/// by the wallet now, with enough blocks left to finish the trade. Fails closed
/// when the wallet cannot confirm it.
class AssertHoldLiveAction extends FlowAction {
  @override
  String get name => 'assert_hold_live';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) =>
      flow.assertHoldLive(ctx.offer);
}
