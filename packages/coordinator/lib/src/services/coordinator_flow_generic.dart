part of 'coordinator_service.dart';

/// Mutable accumulator for the atomic status-update write. Pre-commit actions
/// populate it; the executor folds it into a single
/// `updateOfferRawStatusIfCurrent` compare-and-set.
class OfferWriteSpec {
  String? takerPubkey;
  String? expectedTakerPubkey;
  DateTime? reservedAt;
  DateTime? codeReceivedAt;
  DateTime? takerChargedAt;
  DateTime? makerConfirmedAt;
  DateTime? settledAt;
  DateTime? takerPaidAt;
  DateTime? disputeAt;
  String? code;
  String? takerInvoice;
  String? takerOffer;
  String? makerRefundInvoice;
  String? makerRefundOffer;
  String? makerRefundPaymentHash;
  int? takerFees;

  /// Lightning routing fee (sats) charged when paying the taker's invoice —
  /// persisted to `taker_invoice_fees`.
  int? takerInvoiceFees;
  String? failureReason;

  /// Bank the taker picked when reserving a multi-bank offer (`taker_bank`).
  String? takerBank;
  OutgoingPaymentAttempt? paymentAttempt;
  bool clearTakerFields = false;
  bool preserveCodeOnClear = false;

  /// What happens to the current taker's bond.
  TakerBondDecision? bondDecision;
  final Map<String, dynamic> audit = {};
}

/// Definitive transition failure: the attempt itself completed and determined
/// it cannot reach its normal target. The executor routes to `on_fail` when the
/// transition declares one; otherwise the offer remains in its current state.
class FlowTransitionFailure implements Exception {
  final String reason;
  final Map<String, dynamic>? auditExtra;

  final OutgoingPaymentAttempt? paymentAttempt;

  const FlowTransitionFailure(this.reason,
      {this.auditExtra, this.paymentAttempt});
}

/// One yaml action keyword (`do:` entry), implemented as a self-describing
/// class: it declares its own [name] (== the yaml keyword == its filename under
/// `services/actions/`). Instances are listed once in `actions/all_actions.dart`
/// (the compile-time anchor — Dart AOT has no reflection to discover
/// subclasses); everything else derives from that list, and flow validation
/// exits the coordinator when a yml references an action with no
/// implementation.
abstract class FlowAction {
  /// The yml keyword this action implements.
  String get name;

  /// Irreversible escrow/payment actions must only run after a state-changing
  /// CAS has durably claimed the work. Flow validation rejects these actions
  /// on transition edges; they belong on an intermediate state's `do:` list.
  bool get requiresCommittedState => false;

  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx);

  /// Optional startup wiring checks for each yml occurrence of this action
  /// (`do:` on [edge]). Returned problems abort coordinator startup.
  List<String> validate(
          FlowEngine engine, FlowState fromState, FlowTransition edge) =>
      const [];

  /// Same, for an action listed in [state]'s own `do:`.
  List<String> validateState(FlowState state) => const [];
}

/// Registry built from [allFlowActions]; throws on duplicate names.
final Map<String, FlowAction> _flowActionRegistry = () {
  final m = <String, FlowAction>{};
  for (final a in allFlowActions) {
    if (m.containsKey(a.name)) {
      throw StateError('Duplicate flow action registered: "${a.name}".');
    }
    m[a.name] = a;
  }
  return m;
}();

String? _cleanParam(Object? v) {
  final s = (v as String?)?.trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// Context handed to each action. `offer` is the pre-write snapshot; `write`
/// is shared across all actions of one transition attempt.
class FlowEffectContext {
  final Offer offer;
  final FlowTransition? transition;
  final Map<String, dynamic> params;
  final String userPubkey;
  final bool isNewTaker;
  final OfferWriteSpec write;
  final DateTime now;

  FlowEffectContext({
    required this.offer,
    required this.transition,
    required this.params,
    required this.userPubkey,
    required this.isNewTaker,
    required this.write,
    required this.now,
  });
}

/// Generic, yaml-driven offer flow. The executor is state-name agnostic: every
/// state-specific behaviour comes from the flow definition (transition `do:`
/// action keywords, resolved against [_flowActionRegistry]) — no `OfferStatus`
/// constants.
///
/// `part of` the coordinator library so it reaches shared services via `_c`.
class GenericOfferFlow {
  final CoordinatorService _c;
  GenericOfferFlow(this._c);

  final Map<String, Timer> _stateTimers = {};
  final Set<(String, String)> _runningPaymentStates = {};
  final Set<String> _manualPaymentRetries = {};
  final Map<String, Map<String, dynamic>> _paymentErrors = {};
  Future<void>? _holdCheck;
  late final TakerBonds bonds = TakerBonds(this);
  static const Duration _timeoutRetryBackoff = Duration(seconds: 30);

  static const Set<String> _validNip69 = {
    'pending',
    'in-progress',
    'success',
    'canceled',
    'dispute',
  };

  FlowEngine get _engine => _c._flowEngine;

  /// Events (== RPC method names) the loaded flow declares as user actions.
  /// Derived from the flow so ANY flow's events (e.g. TWINT's
  /// `mark_twint_charged`, `start_dispute`, `enter_new_twint`) route to this
  /// controller without a hardcoded per-flow list.
  late final Set<String> _handledEvents = {
    for (final s in _engine.definition.states.values)
      for (final t in s.transitions)
        if (t.trigger == FlowTriggerType.userAction && t.event != null)
          t.event!,
  };

  bool handlesRpc(String method) =>
      method == kRpcRetryCoordinatorPayment || _handledEvents.contains(method);

  /// Deep startup validation of the loaded flow (beyond [FlowDefinition.parse]'s
  /// structural checks). Throws [StateError] listing every problem found.
  void validateDefinition() {
    final def = _engine.definition;
    final problems = <String>[];

    // Every yaml action must have a registered [FlowAction] implementation;
    // each action may also contribute its own wiring checks. A missing
    // implementation aborts coordinator startup.
    void checkTransitionActions(String label, Iterable<String> names,
        FlowState state, FlowTransition edge) {
      for (final a in names) {
        final impl = _flowActionRegistry[a];
        if (impl == null) {
          problems.add('$label: unknown action "$a"');
        } else {
          if (impl.requiresCommittedState) {
            problems.add('$label: action "$a" must be a post-commit state '
                'action, not a transition action');
          }
          problems.addAll(impl.validate(_engine, state, edge));
        }
      }
    }

    for (final s in def.states.values) {
      if (s.nip69 != null && !_validNip69.contains(s.nip69)) {
        problems.add('state "${s.name}": invalid nip69 "${s.nip69}" '
            '(expected one of $_validNip69)');
      }
      final autoCount =
          s.transitions.where((t) => t.trigger == FlowTriggerType.auto).length;
      final committedActions = <String>[];
      for (final a in s.actions) {
        final impl = _flowActionRegistry[a];
        if (impl == null) {
          problems.add('state "${s.name}" do: unknown action "$a"');
        } else {
          if (impl.requiresCommittedState) committedActions.add(a);
          problems.addAll(impl.validateState(s));
        }
      }
      if (committedActions.isNotEmpty &&
          (autoCount != 1 || s.transitions.length != 1)) {
        problems.add('state "${s.name}": post-commit action(s) '
            '${committedActions.join(', ')} require exactly one auto '
            'completion transition and no competing edges');
      }
      if (autoCount > 1) {
        problems.add(
            'state "${s.name}": schema v2 allows at most one auto transition');
      }
      for (final t in s.transitions) {
        final label = '${s.name} -[${t.event ?? t.trigger.name}]-> ${t.target}';
        if (t.trigger == FlowTriggerType.userAction &&
            t.actor != FlowActor.maker &&
            t.actor != FlowActor.taker &&
            t.actor != FlowActor.coordinator) {
          problems.add('$label: every user action must declare '
              'by: maker|taker|coordinator');
        }
        checkTransitionActions(label, t.actions, s, t);
        if (t.trigger == FlowTriggerType.timeout &&
            t.durationSeconds == null &&
            t.durationParam == null) {
          problems.add('$label: timeout transition has no after');
        }
        if (t.durationParam != null &&
            !CoordinatorService._knownFlowDurationParams
                .contains(t.durationParam)) {
          problems.add('$label: unknown timeout parameter '
              '"\$${t.durationParam}" (known: '
              '${CoordinatorService._knownFlowDurationParams.join(', ')})');
        }
      }
    }

    problems.addAll(_holdProblems());
    problems.addAll(takerBondProblems(def));

    if (problems.isNotEmpty) {
      throw StateError('Generic flow "${def.id}" is invalid:\n - '
          '${problems.join('\n - ')}');
    }
  }

  // ─── RPC entry ────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> handleRpc(
      String method, Map<String, dynamic> params, String userPubkey,
      {String? clientVersion}) async {
    final offerId = params['offer_id'] as String?;
    if (offerId == null)
      throw Exception('Missing required parameter: offer_id');
    final offer = await _c._dbService.getOfferById(offerId);
    if (offer == null) throw Exception('Offer not found');
    if (method == kRpcRetryCoordinatorPayment) {
      return _retryCoordinatorPayment(offer, userPubkey, params);
    }

    // Older takers cannot render the shop artifact. Reject their reservation
    // before claiming the offer or returning its private payment payload.
    if (method == kRpcReserveOffer &&
        _c._paymentSystem.id == 'twint' &&
        offer.category == OfferCategory.shop &&
        params['twint_shop_qr_v1'] != true) {
      throw Exception('Update your app to reserve TWINT shop QR offers.');
    }

    final t = _engine.transitionFor(offer.statusRaw, method);
    if (t == null) {
      // get_blik may be a data-only re-fetch from the code-sent state.
      if (method == kRpcGetBlik) return _getBlikRefetch(offer, userPubkey);
      if (method == kRpcReserveOffer) bonds.checkAvailable(offer, userPubkey);
      throw Exception('Action $method not allowed from "${offer.statusRaw}".');
    }

    // Identity: yaml actor role + pubkey ownership.
    final isNewTaker = offer.takerPubkey == null;
    if (!_identityOk(offer, userPubkey, t.actor, isNewTaker)) {
      throw Exception('Actor not permitted for $method on offer $offerId');
    }
    if (t.actor == FlowActor.taker &&
        isNewTaker &&
        userPubkey == offer.makerPubkey) {
      throw Exception('Maker cannot take their own offer');
    }

    // A taker without a track record gets a bond invoice instead; paying it
    // makes the reservation.
    if (method == kRpcReserveOffer && isNewTaker) {
      final bond =
          await bonds.demand(offer, t, params, userPubkey, clientVersion);
      if (bond != null) return bond;
    }

    // get_blik returns the code; guard its availability before advancing.
    if (method == kRpcGetBlik && offer.blikCode == null) {
      throw Exception('No code available for offer $offerId');
    }

    final ok = await _applyTransition(offer, t, params,
        trigger: 'user_action',
        actorName: t.actor?.name,
        actorPubkey: userPubkey,
        clientVersion: clientVersion);
    if (!ok) {
      if (isNewTaker && method == kRpcReserveOffer) {
        await bonds.checkNoOpenReservation(userPubkey);
        bonds.checkAvailable(
            await _c._dbService.getOfferById(offerId), userPubkey);
      }
      throw Exception('Failed to apply $method (offer state changed).');
    }

    final updated = await _c._dbService.getOfferById(offerId);
    if (updated == null) return {'message': 'ok', 'status': t.target};

    // Transitions that return data (e.g. get_blik -> blik_code) answer with that
    // field instead of the full offer json.
    if (t.returns != null) {
      return {t.returns!: _returnableField(updated, t.returns!)};
    }

    return _actorOfferJson(updated, userPubkey,
        forTaker: t.actor == FlowActor.taker);
  }

  /// The answer to a successful reservation.
  Map<String, dynamic> _takerOfferJson(Offer offer, String taker) =>
      _actorOfferJson(offer, taker, forTaker: true);

  Map<String, dynamic> _actorOfferJson(Offer updated, String userPubkey,
      {required bool forTaker}) {
    // Taker-facing responses omit maker-private fields (maker pubkey, hold
    // invoice, maker fees) — takers must not be able to harvest maker
    // identities by reserving offers. The code itself goes to the ASSIGNED
    // taker in maker-provides-code flows (TWINT): reserving entitles them to
    // it (it's what they must pay), same gate as get_offer_details.
    final revealCodeToTaker = forTaker &&
        _c._instrumentForCategory(updated.category).makerProvidesCode &&
        updated.takerPubkey == userPubkey;
    final json = updated.toRpcJson(
      includeBlikCode: revealCodeToTaker,
      forTaker: forTaker,
    );
    // toRpcJson serializes the enum status (unknown for generic-only states);
    // broadcast the raw state instead, matching _publishStatusUpdate.
    json['status'] = updated.statusRaw;
    // The market id isn't a DB column, so a re-fetched offer serializes it null;
    // stamp this coordinator's market so the taker resolves the right method
    // (EUR alone is ambiguous — SK vs MB WAY).
    json['payment_system'] = _c._paymentSystem.id;
    // Back-compat: legacy reserve returned reserved_at as epoch ms (int); old
    // clients parse it as int. toRpcJson emits ISO; echo the int form too.
    if (updated.reservedAt != null) {
      json['reserved_at'] = updated.reservedAt!.toUtc().millisecondsSinceEpoch;
    }
    return json;
  }

  Object? _returnableField(Offer offer, String field) {
    switch (field) {
      case 'blik_code':
        return offer.blikCode;
      default:
        return null;
    }
  }

  /// Re-fetch of a returnable field from the state that already produced it
  /// (e.g. maker re-pulls the code after it was sent), with no state change.
  Future<Map<String, dynamic>> _getBlikRefetch(
      Offer offer, String userPubkey) async {
    if (offer.makerPubkey != userPubkey) {
      throw Exception('Maker mismatch for get_blik on offer ${offer.id}');
    }
    final code = offer.blikCode;
    if (code == null)
      throw Exception('No code available for offer ${offer.id}');
    final dst = _eventTargetState(kRpcGetBlik);
    if (dst == null || offer.statusRaw != dst) {
      throw Exception(
          'Offer ${offer.id} not in a state to provide the code (${offer.statusRaw}).');
    }
    return {'blik_code': code};
  }

  /// Destination state of the (single) transition whose event is [event], or
  /// null if no state declares it. Lets the executor reason about the "after"
  /// state without naming it.
  String? _eventTargetState(String event) {
    for (final s in _engine.definition.states.values) {
      for (final tr in s.transitions) {
        if (tr.event == event) return tr.target;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>> _retryCoordinatorPayment(
      Offer offer, String actor, Map<String, dynamic> params) async {
    if (!_identityOk(offer, actor, FlowActor.coordinator, false)) {
      throw StateError('Only the coordinator can retry payments.');
    }
    if (!const {
      'payingTaker',
      'takerPaymentFailed',
      'refundingMaker',
      'payingMaker'
    }.contains(offer.statusRaw)) {
      throw StateError('Payment retry is not allowed from ${offer.statusRaw}.');
    }
    if (params['expected_state'] != offer.statusRaw) {
      throw StateError(
          'Offer changed state. Refresh payment details before retrying.');
    }
    if (_runningPaymentStates.any((entry) => entry.$1 == offer.id) ||
        !_manualPaymentRetries.add(offer.id)) {
      return {
        'status': offer.statusRaw,
        'message': 'A payment check is already running. Refresh for its result.'
      };
    }
    try {
      if (_c._paymentBackend == null)
        throw StateError('Payment backend unavailable.');
      final refund = offer.statusRaw == 'refundingMaker' ||
          offer.statusRaw == 'payingMaker';
      final invoice = refund ? offer.makerRefundInvoice : offer.takerInvoice;
      final bolt12 = refund ? offer.makerRefundOffer : offer.takerOffer;
      if ((invoice == null) == (bolt12 == null)) {
        throw StateError(refund
            ? 'Maker must submit a refund invoice or BOLT12 offer before retrying.'
            : 'Taker must submit a payout invoice or BOLT12 offer before retrying.');
      }
      final target = refund ? 'payingMaker' : 'payingTaker';
      final state = _engine.definition.state(target);
      if (state == null ||
          !state.actions.contains(refund ? 'refund_maker' : 'send_payment')) {
        throw StateError(
            'This flow does not support the requested payment retry.');
      }
      if (offer.statusRaw == target) {
        await _c._dbService.recordOfferTransition(
          offerId: offer.id,
          fromState: target,
          toState: target,
          meta: StateTransitionMeta(
              trigger: 'user_action',
              event: kRpcRetryCoordinatorPayment,
              actor: 'coordinator',
              actorPubkey: actor,
              extra: {'payment_backend': _c._paymentBackendType}),
        );
        _cancelTimer(offer.id);
        await _enterState(offer);
      } else {
        final applied = await _applyTransition(
            offer,
            FlowTransition(
              trigger: FlowTriggerType.userAction,
              event: kRpcRetryCoordinatorPayment,
              actor: FlowActor.coordinator,
              target: target,
              actions: const [],
            ),
            const {},
            trigger: 'user_action',
            actorName: 'coordinator',
            actorPubkey: actor);
        if (!applied)
          throw StateError('Offer changed state. Refresh before retrying.');
      }
      final updated = await _c._dbService.getOfferById(offer.id);
      return {
        'status': updated?.statusRaw,
        'message':
            'Payment check completed. Current state: ${updated?.statusRaw}.',
      };
    } catch (error, stack) {
      await _recordPaymentError(offer, error, stack);
      rethrow;
    } finally {
      _manualPaymentRetries.remove(offer.id);
    }
  }

  Future<void> _recordPaymentError(
      Offer offer, Object error, StackTrace stack) async {
    final message = redactPaymentDiagnostic(
        error is FlowTransitionFailure ? error.reason : error.toString(),
        secrets: [
          offer.holdInvoicePreimage,
          offer.takerInvoice,
          offer.takerOffer,
          offer.makerRefundInvoice,
          offer.makerRefundOffer,
        ]);
    if (_paymentErrors[offer.id]?['message'] == message) return;
    final detail = <String, dynamic>{
      'message': message,
      'stack_trace': redactPaymentDiagnostic(stack.toString()),
      'at': _c._clock.now().toUtc().toIso8601String(),
      'state': offer.statusRaw
    };
    _paymentErrors[offer.id] = detail;
    try {
      await _c._dbService.recordOfferTransition(
          offerId: offer.id,
          fromState: offer.statusRaw,
          toState: offer.statusRaw,
          meta: StateTransitionMeta(
              trigger: 'payment_error',
              actor: 'coordinator',
              extra: {'payment_error': detail}));
    } catch (e) {
      AppLogger.warning('Could not persist payment error for ${offer.id}: $e');
    }
  }

  bool _identityOk(
      Offer offer, String userPubkey, FlowActor? actor, bool isNewTaker) {
    switch (actor) {
      case FlowActor.maker:
        return userPubkey == offer.makerPubkey;
      case FlowActor.taker:
        return isNewTaker
            ? userPubkey != offer.makerPubkey
            : userPubkey == offer.takerPubkey;
      case FlowActor.coordinator:
        // Coordinator-actor RPCs (e.g. dispute resolutions) must be signed by
        // the coordinator's own key — otherwise any client could fire them.
        final coordinatorPubkey =
            _c._coordinatorPubkeyForTest ?? _c._nostrService?.coordinatorPubkey;
        return coordinatorPubkey != null &&
            userPubkey.toLowerCase() == coordinatorPubkey.toLowerCase();
      case FlowActor.server:
      case null:
        // Internal actors are never valid for an RPC-backed user transition.
        // Startup validation rejects such definitions; keep the runtime guard
        // fail-closed as defense in depth.
        return false;
    }
  }

  // ─── transition application (shared by user-action + timeout + auto) ─────

  Future<bool> _applyTransition(
    Offer offer,
    FlowTransition t,
    Map<String, dynamic> params, {
    required String trigger,
    String? actorName,
    String actorPubkey = '',
    String? clientVersion,
    OfferWriteSpec? initialWrite,
    FlowTransitionFailure? initialFailure,
    String? holdBondHash,
  }) async {
    final ctx = FlowEffectContext(
      offer: offer,
      transition: t,
      params: params,
      userPubkey: actorPubkey,
      isNewTaker: offer.takerPubkey == null,
      write: initialWrite ?? OfferWriteSpec(),
      now: _c._clock.now().toUtc(),
    );

    var targetState = t.target;
    try {
      if (initialFailure != null) throw initialFailure;
      for (final a in t.actions) {
        await _runAction(a, ctx);
      }
    } on FlowTransitionFailure catch (e) {
      if (t.onFailTarget == null) rethrow;
      targetState = t.onFailTarget!;
      ctx.write.failureReason ??= e.reason;
      ctx.write.paymentAttempt ??= e.paymentAttempt;
      if (e.auditExtra != null) {
        ctx.write.audit.addAll(e.auditExtra!);
      }
    }

    final w = ctx.write;
    if (offer.disputeAt == null &&
        (targetState == 'securingDispute' || targetState == 'dispute')) {
      w.disputeAt = ctx.now;
    }
    // Record facts about sensitive values, never the values themselves.
    final auditCtx = <String, dynamic>{
      'client': clientVersion,
      'taker_fees': w.takerFees,
      'code_updated': w.code != null,
      'code_returned': t.returns == 'blik_code',
      'taker_payout_updated': w.takerInvoice != null || w.takerOffer != null,
      'maker_refund_payout_updated':
          w.makerRefundInvoice != null || w.makerRefundOffer != null,
      'failure_reason': w.failureReason,
      ...w.audit,
    };
    if (t.actor == FlowActor.coordinator &&
        const {
          'resolve_dispute_refund_maker',
          'resolve_dispute_no_fault',
          'resolve_dispute_pay_taker',
        }.contains(t.event)) {
      final amounts = _c.disputeDecisionAmounts(offer);
      // Without fault the maker is refunded too; only the bond differs.
      final makerWins = t.event != 'resolve_dispute_pay_taker';
      auditCtx.addAll({
        'decision': t.event,
        'decision_recipient': makerWins ? 'maker' : 'taker',
        // A maker ruling without a secured hold pays nothing: they have it back.
        'decision_amount_sats': targetState != t.target
            ? 0
            : makerWins
                ? amounts.makerRefundSats
                : amounts.takerPayoutSats,
      });
    }
    // Only an offer with a taker can have a bond to decide on.
    final stateBond = _engine.definition.state(targetState)?.bond;
    final bondDecision = offer.takerPubkey == null
        ? null
        : w.bondDecision ??
            (stateBond == null
                ? null
                : TakerBondDecision.values.byName(stateBond));
    final applied = await _c._dbService.updateOfferRawStatusIfCurrent(
      offer.id,
      targetState,
      expectedCurrentStatuses: [offer.statusRaw],
      expectedStateRevision: offer.stateRevision,
      expectedPaymentAttempt: w.paymentAttempt,
      expectedTakerPubkey: w.expectedTakerPubkey,
      takerPubkey: w.takerPubkey,
      reservedAt: w.reservedAt,
      takerChargedAt: w.takerChargedAt,
      makerConfirmedAt: w.makerConfirmedAt,
      settledAt: w.settledAt,
      takerPaidAt: w.takerPaidAt,
      disputeAt: w.disputeAt,
      code: w.code,
      codeReceivedAt: w.codeReceivedAt,
      takerInvoice: w.takerInvoice,
      takerOffer: w.takerOffer,
      makerRefundInvoice: w.makerRefundInvoice,
      makerRefundOffer: w.makerRefundOffer,
      makerRefundPaymentHash: w.makerRefundPaymentHash,
      takerFees: w.takerFees,
      takerInvoiceFees: w.takerInvoiceFees,
      failureReason: w.failureReason,
      takerBank: w.takerBank,
      clearTakerFields: w.clearTakerFields,
      preserveCodeOnClear: w.preserveCodeOnClear,
      bondDecision: bondDecision,
      holdBondHash: holdBondHash,
      // Only an edge that says so; a lost dispute is counted as a dispute.
      abandoned: offer.takerPubkey != null &&
          w.bondDecision == TakerBondDecision.forfeit,
      transitionMeta: StateTransitionMeta(
        trigger: trigger,
        event: t.event,
        actor: actorName,
        actorPubkey: actorPubkey.isEmpty ? null : actorPubkey,
        extra: _meta(t, auditCtx),
      ),
    );
    if (!applied) return false;

    if (bondDecision != null) bonds.onOfferChanged(offer.id);
    if (_engine.transitionFor(offer.statusRaw, kRpcReserveOffer) != null &&
        _engine.transitionFor(targetState, kRpcReserveOffer) == null) {
      bonds.onOfferGone(offer.id,
          w.takerPubkey == null ? kOfferClosed : kOfferTaken);
    }
    _cancelTimer(offer.id);
    final updated = await _c._dbService.getOfferById(offer.id);
    if (updated != null &&
        updated.statusRaw == targetState &&
        updated.stateRevision == offer.stateRevision + 1) {
      await _enterState(updated);
    }
    return true;
  }

  /// After a successful commit: publish/broadcast, arm the timer and drive any
  /// detached `auto` transition leaving the new state.
  Future<void> _enterState(Offer offer) async {
    final state = _engine.definition.state(offer.statusRaw);
    final isTerminal = state?.terminal ?? false;
    final hasCommittedActions = state?.actions.any((name) =>
            _flowActionRegistry[name]?.requiresCommittedState == true) ??
        false;

    // Arm the entered state's timeout before slow side effects so a stale
    // earlier enterState() cannot later overwrite a newer state's timer.
    if (!isTerminal) {
      _armTimer(offer);
    }

    // The state authorizes the effect, but does not claim its execution.
    // Outgoing payments acquire a database revision claim before sending.
    // Completion must still match this offer incarnation and payment attempt.
    if (hasCommittedActions) {
      final runningKey = (offer.id, offer.statusRaw);
      if (!_runningPaymentStates.add(runningKey)) return;
      try {
        final completion = state!.transitions.single;
        try {
          final write = await _runStateActions(offer, strict: true);
          _paymentErrors.remove(offer.id);
          write.audit['post_commit_do'] = state.actions;
          final current = await _c._dbService.getOfferById(offer.id);
          if (current == null ||
              current.statusRaw != offer.statusRaw ||
              current.stateRevision != offer.stateRevision) return;
          await _applyTransition(offer, completion, const {},
              trigger: 'auto', actorName: 'coordinator', initialWrite: write);
        } on FlowTransitionFailure catch (e, st) {
          await _recordPaymentError(offer, e, st);
          if (completion.onFailTarget != null) {
            final current = await _c._dbService.getOfferById(offer.id);
            if (current == null ||
                current.statusRaw != offer.statusRaw ||
                current.stateRevision != offer.stateRevision) return;
            final failureWrite = OfferWriteSpec()
              ..audit['post_commit_do'] = state.actions;
            await _applyTransition(offer, completion, const {},
                trigger: 'auto',
                actorName: 'coordinator',
                initialWrite: failureWrite,
                initialFailure: e);
          } else {
            AppLogger.warning(
                'Generic post-commit state action failed for offer ${offer.id} '
                'in state "${offer.statusRaw}": ${e.reason}',
                offerId: offer.id,
                error: e);
            _scheduleStateActionRetry(offer);
          }
        } catch (e, st) {
          await _recordPaymentError(offer, e, st);
          AppLogger.warning(
              'Generic post-commit state action failed for offer ${offer.id} '
              'in state "${offer.statusRaw}": $e',
              offerId: offer.id,
              error: e,
              stackTrace: st);
          _scheduleStateActionRetry(offer);
        }
      } finally {
        _runningPaymentStates.remove(runningKey);
      }
      return;
    }

    await _c._publishStatusUpdate(offer);
    await _c._nostrService?.broadcastNip69OrderFromOffer(offer);
    _c._syncTelegramOfferMessagesForState(offer);
    await _runStateActions(offer);

    if (isTerminal) {
      // Offer will never transition or broadcast again — drop the NostrService
      // created_at-tracking entry so it can't accumulate across offer lifetime.
      _c._nostrService?.forgetOfferTracking(offer.id);
      return;
    }

    // Side effects above may take long enough for a newer transition to commit.
    // Only launch detached auto edges if this state is still current.
    final current = await _c._dbService.getOfferById(offer.id);
    if (current == null ||
        current.statusRaw != offer.statusRaw ||
        current.stateRevision != offer.stateRevision) return;
    _driveAuto(current);
  }

  Future<OfferWriteSpec> _runStateActions(Offer offer,
      {bool strict = false}) async {
    final state = _engine.definition.state(offer.statusRaw);
    final write = OfferWriteSpec();
    if (state == null || state.actions.isEmpty) return write;

    final ctx = FlowEffectContext(
      offer: offer,
      transition: null,
      params: const {},
      userPubkey: '',
      isNewTaker: offer.takerPubkey == null,
      write: write,
      now: _c._clock.now().toUtc(),
    );
    for (final actionName in state.actions) {
      try {
        await _runAction(actionName, ctx);
      } catch (e, st) {
        if (strict) rethrow;
        AppLogger.warning(
            'Generic state action "$actionName" failed for offer ${offer.id} '
            'in state "${offer.statusRaw}": $e',
            offerId: offer.id,
            error: e,
            stackTrace: st);
      }
    }
    return write;
  }

  void _scheduleStateActionRetry(Offer offer) {
    _cancelTimer(offer.id);
    _stateTimers[offer.id] = Timer(_timeoutRetryBackoff, () async {
      _stateTimers.remove(offer.id);
      final current = await _c._dbService.getOfferById(offer.id);
      if (current == null ||
          current.statusRaw != offer.statusRaw ||
          current.stateRevision != offer.stateRevision) return;
      await _enterState(current);
    });
  }

  /// Starts the state's detached `auto` transition, if present.
  void _driveAuto(Offer offer) {
    final state = _engine.definition.state(offer.statusRaw);
    if (state == null) return;
    for (final tr in state.transitions) {
      if (tr.trigger == FlowTriggerType.auto) {
        unawaited(_runDetachedAuto(offer.id, offer.statusRaw, tr));
        return;
      }
    }
  }

  Future<void> _runDetachedAuto(
      String offerId, String expectedState, FlowTransition t) async {
    final offer = await _c._dbService.getOfferById(offerId);
    if (offer == null || offer.statusRaw != expectedState) return;
    try {
      await _applyTransition(offer, t, const {},
          trigger: 'auto', actorName: 'coordinator');
    } catch (e, st) {
      AppLogger.warning(
          'Generic auto transition failed for offer $offerId '
          '(${offer.statusRaw} -> ${t.target}): $e',
          offerId: offerId,
          error: e,
          stackTrace: st);
    }
  }

  static bool _sensitiveAuditKey(String key) {
    final normalized = key.toLowerCase();
    return normalized.contains('invoice') && !normalized.endsWith('_ready') ||
        normalized.contains('preimage') ||
        normalized.contains('blik_code') ||
        normalized.contains('private_key') ||
        normalized.contains('decryption_key') ||
        normalized == 'key' ||
        normalized == 'nonce' ||
        normalized == 'ciphertext_url';
  }

  /// Metadata recorded in offer_state_history. Sensitive fields are denied
  /// here as defense in depth, even if an action accidentally adds one.
  Map<String, dynamic>? _meta(FlowTransition? t, [Map<String, dynamic>? ctx]) {
    final m = <String, dynamic>{};
    final acts = t?.actions ?? const [];
    if (acts.isNotEmpty) m['do'] = acts;
    if (t?.onFailTarget != null) m['on_fail'] = t!.onFailTarget;
    ctx?.forEach((k, v) {
      if (v != null && !_sensitiveAuditKey(k)) m[k] = v;
    });
    return m.isEmpty ? null : m;
  }

  // ─── action registry ─────────────────────────────────────────────────────

  Future<void> _runAction(String name, FlowEffectContext ctx) async {
    final action = _flowActionRegistry[name];
    if (action == null) {
      AppLogger.warning('Generic flow: unknown action "$name".');
      return;
    }
    await action.run(this, ctx);
  }

  /// Finalize a reconciled successful taker payment from the payout-failed
  /// state into the send_payment transition's success target.
  Future<bool> _markPaid(Offer offer, FlowTransition sendPayment, int takerFees,
      int feeSat) async {
    final applied = await _c._dbService.updateOfferRawStatusIfCurrent(
      offer.id,
      sendPayment.target,
      expectedCurrentStatuses: [offer.statusRaw],
      expectedStateRevision: offer.stateRevision,
      takerPaidAt: _c._clock.now().toUtc(),
      takerFees: takerFees,
      takerInvoiceFees: feeSat,
      transitionMeta: StateTransitionMeta(
        trigger: 'auto',
        actor: 'coordinator',
        extra: _meta(sendPayment, {
          'taker_fees': takerFees,
          'fee_sats': feeSat,
          'payment_succeeded': true,
        }),
      ),
    );
    if (!applied) return false;
    final paid = await _c._dbService.getOfferById(offer.id);
    if (paid != null &&
        paid.statusRaw == sendPayment.target &&
        paid.stateRevision == offer.stateRevision + 1) {
      await _c._publishStatusUpdate(paid);
      await _c._nostrService?.broadcastNip69OrderFromOffer(paid);
    }
    _c._telegramCleanup?.wake();
    return true;
  }

  ({String payingState, String failedState, FlowTransition transition})?
      _sendPaymentTail() {
    for (final s in _engine.definition.states.values) {
      for (final t in s.transitions) {
        if (s.actions.contains('send_payment') && t.onFailTarget != null) {
          return (
            payingState: s.name,
            failedState: t.onFailTarget!,
            transition: t,
          );
        }
      }
    }
    return null;
  }

  // ─── timers ─────────────────────────────────────────────────────────────

  /// When the offer's current state times out; null when it does not.
  DateTime? _timeoutAt(Offer offer) {
    final t = _engine.timeoutFor(offer.statusRaw);
    if (t == null) return null;
    final durationSeconds = _c._resolveTimeoutSeconds(offer, t);
    if (durationSeconds == null) return null;
    final DateTime base;
    switch (t.fromField) {
      case 'code_received_at':
        base = (offer.blikReceivedAt ?? offer.updatedAt ?? offer.createdAt)
            .toUtc();
        break;
      case 'created_at':
        // Total offer lifetime: not reset by reserve/revert (updated_at bumps).
        base = offer.createdAt.toUtc();
        break;
      default:
        base = (offer.updatedAt ?? offer.createdAt).toUtc();
    }
    return base.add(Duration(seconds: durationSeconds));
  }

  void _armTimer(Offer offer) {
    final t = _engine.timeoutFor(offer.statusRaw);
    final fireAt = _timeoutAt(offer);
    if (t == null || fireAt == null) return;
    _cancelTimer(offer.id);
    final remaining = fireAt.difference(_c._clock.now().toUtc());
    final dur = remaining.isNegative ? Duration.zero : remaining;
    final expectedState = offer.statusRaw;
    _stateTimers[offer.id] = Timer(dur, () {
      _stateTimers.remove(offer.id);
      _fireTimeout(offer.id, expectedState, t);
    });
  }

  void _cancelTimer(String offerId) {
    _stateTimers[offerId]?.cancel();
    _stateTimers.remove(offerId);
  }

  Future<void> _fireTimeout(
      String offerId, String expectedState, FlowTransition t) async {
    // Runs from a Timer callback: an unhandled error would crash the
    // coordinator. Swallow + retry on a fixed backoff.
    try {
      final offer = await _c._dbService.getOfferById(offerId);
      if (offer == null || offer.statusRaw != expectedState) return;
      await _applyTransition(offer, t, const {},
          trigger: 'timeout', actorName: 'coordinator');
    } catch (e, st) {
      AppLogger.warning('Generic timeout firing failed for offer $offerId: $e',
          offerId: offerId, error: e, stackTrace: st);
      _cancelTimer(offerId);
      _stateTimers[offerId] = Timer(_timeoutRetryBackoff, () {
        _stateTimers.remove(offerId);
        _fireTimeout(offerId, expectedState, t);
      });
    }
  }

  // ─── lifecycle hooks ──────────────────────────────────────────────────────

  void onOfferFunded(Offer offer) {
    // Genesis row: the offer is INSERTed already funded, so no status-update
    // fires — seed the history explicitly.
    _c._dbService.recordOfferTransition(
      offerId: offer.id,
      fromState: null,
      toState: offer.statusRaw,
      meta: StateTransitionMeta(
        // The maker created the offer and paid the hold invoice; funded is their
        // action, not a coordinator-internal one.
        trigger: 'user_action',
        event: 'create_offer',
        actor: FlowActor.maker.name,
        actorPubkey: offer.makerPubkey,
        extra: _meta(null, {
          'client': offer.clientVersion,
          'amount_sats': offer.amountSats,
          'maker_fees': offer.makerFees,
          'fiat_amount': offer.fiatAmount,
          'fiat_currency': offer.fiatCurrency,
          'premium_percent': offer.premiumPercent,
          'initial_code_present': offer.blikCode != null,
        }),
      ),
    );
    unawaited(_runStateActions(offer));
    _armTimer(offer);
  }

  Future<void> recoverTimers() async {
    final terminal = <String>{
      for (final s in _engine.definition.states.values)
        if (s.terminal) s.name,
    };
    final offers =
        await _c._dbService.getOffersNotInRawStatuses(terminal.toList());
    var armed = 0;
    for (final o in offers) {
      // Only states with a timeout edge get a timer; payout-tail / handoff
      // states have none, so they are skipped without naming them.
      if (_engine.timeoutFor(o.statusRaw) != null) {
        _armTimer(o);
        armed++;
      }
      // Resume any auto chain interrupted by a crash (e.g. stuck in
      // makerConfirmed before the settle edge ran, or in payingTaker before
      // the detached send_payment attempt completed).
      final state = _engine.definition.state(o.statusRaw);
      final hasCommittedActions = state?.actions.any((name) =>
              _flowActionRegistry[name]?.requiresCommittedState == true) ??
          false;
      if (hasCommittedActions) {
        await _enterState(o);
      } else {
        _driveAuto(o);
      }
    }
    AppLogger.info(
        'FLOW ENGINE: generic startup recovery armed $armed timer(s) across '
        '${offers.length} live offer(s).');

    await _recoverFailedPayouts();
  }

  Map<String, int> debugCounters() => {
        'state_timers': _stateTimers.length,
      };

  /// Startup reconciliation: a payout may have actually SETTLED on the wallet
  /// even though it was recorded as failed (the NWC pay_invoice request is not
  /// idempotent — a timeout/transport error or a crash right after the wallet
  /// settled leaves the offer stuck in the payment-failed state). Re-check the
  /// wallet for every offer in that state and finalize the ones that paid.
  Future<void> _recoverFailedPayouts() async {
    final tail = _sendPaymentTail();
    if (tail == null) return;
    final offers = await _c._dbService.getOffersByRawStatus(tail.failedState);
    var reconciled = 0;
    for (final o in offers) {
      final invoice = o.takerInvoice;
      if (invoice == null || invoice.isEmpty) continue;
      PayInvoiceResult? rec;
      try {
        rec = await _c._paymentBackend
            ?.reconcileOutgoingPayment(invoice: invoice);
      } catch (e) {
        AppLogger.warning(
            'Generic startup payout reconcile failed for offer ${o.id}: $e',
            offerId: o.id);
        continue;
      }
      if (rec != null && rec.isSuccess) {
        final applied = await _markPaid(
            o, tail.transition, _c._effectiveTakerFeeSats(o), rec.feeSat ?? 0);
        if (!applied) continue;
        reconciled++;
        AppLogger.info(
            'FLOW ENGINE: offer ${o.id} reconciled to paid on startup '
            '(wallet had settled the taker payment).',
            offerId: o.id);
      }
    }
    if (reconciled > 0) {
      AppLogger.info(
          'FLOW ENGINE: reconciled $reconciled stale ${tail.failedState} offer(s) to '
          'paid on startup.');
    }
  }
}
