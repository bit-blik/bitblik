part of 'coordinator_service.dart';

/// Watches the maker's hold invoice while a trade runs, so that the wallet
/// never has to return it before the coordinator has settled it.
extension HoldInvoiceGuard on GenericOfferFlow {
  static const Duration _walletTimeout = Duration(seconds: 10);

  Duration _holdAge(Offer offer) =>
      _c._clock.now().toUtc().difference(offer.createdAt.toUtc());

  Future<({InvoiceDetails invoice, int? blocksLeft})> _readHold(
      Offer offer) async {
    final backend = _c._paymentBackend;
    final hash = offer.holdInvoicePaymentHash;
    if (backend == null || hash == null) {
      throw StateError('No payment backend or hold invoice for ${offer.id}.');
    }
    final invoice = await backend
        .lookupInvoice(paymentHashHex: hash)
        .timeout(_walletTimeout);
    if (invoice.error != null) {
      throw StateError('Hold invoice lookup failed: ${invoice.error}');
    }
    int? height;
    if (invoice.settleDeadline != null) {
      try {
        height = await backend.getBlockHeight().timeout(_walletTimeout);
      } catch (e) {
        AppLogger.warning('Block height unavailable: $e', offerId: offer.id);
      }
    }
    return (
      invoice: invoice,
      blocksLeft: height == null ? null : invoice.settleDeadline! - height,
    );
  }

  /// Throws unless the wallet confirms right now that the maker's payment is
  /// held, with enough time left to finish the trade.
  Future<void> assertHoldLive(Offer offer) async {
    final hold = await _readHold(offer);
    if (hold.invoice.status != InvoiceStatus.ACCEPTED) {
      throw StateError('Maker payment is not held '
          '(${hold.invoice.status?.name ?? 'unknown'}); trade cannot continue.');
    }
    final problem =
        holdTooShortToStart(blocksLeft: hold.blocksLeft, age: _holdAge(offer));
    if (problem != null) {
      throw StateError('$problem; trade cannot continue.');
    }
  }

  /// One pass over every offer whose hold is not settled or returned yet.
  Future<void> checkHolds() =>
      _holdCheck ??= _checkHolds().whenComplete(() => _holdCheck = null);

  Future<void> _checkHolds() async {
    final List<Offer> offers;
    try {
      offers = await _c._dbService.getOffersNotInRawStatuses([
        for (final s in _engine.definition.states.values)
          if (s.holdDeadlineTransition == null) s.name,
      ]);
    } catch (e) {
      AppLogger.warning('Hold invoice check could not list offers: $e');
      return;
    }
    for (final offer in offers) {
      if (_c._shuttingDown) return;
      try {
        await _checkHold(offer);
      } catch (e, st) {
        AppLogger.severe('Hold invoice check failed for offer ${offer.id}: $e',
            offerId: offer.id, error: e, stackTrace: st);
      }
    }
  }

  Future<void> _checkHold(Offer offer) async {
    final edge =
        _engine.definition.state(offer.statusRaw)?.holdDeadlineTransition;
    if (edge == null) return;
    String? reason;
    int? blocksLeft;
    try {
      final hold = await _readHold(offer);
      blocksLeft = hold.blocksLeft;
      // The target state settles or cancels, which re-checks the wallet, so a
      // wrong "canceled" here cannot lose a payment that is still held.
      if (hold.invoice.status == InvoiceStatus.CANCELED) {
        reason = 'wallet reports the hold invoice canceled';
      }
    } catch (e) {
      AppLogger.warning('Hold invoice of offer ${offer.id} not readable: $e',
          offerId: offer.id);
    }
    reason ??= holdMustBeSecured(blocksLeft: blocksLeft, age: _holdAge(offer));
    if (reason == null) return;
    AppLogger.severe(
        'Offer ${offer.id} in "${offer.statusRaw}": $reason; '
        'moving to ${edge.target}.',
        offerId: offer.id);
    await _applyTransition(offer, edge, const {},
        trigger: 'hold_deadline',
        actorName: 'coordinator',
        initialWrite: OfferWriteSpec()..audit['hold_reason'] = reason);
  }

  /// Startup check: from the initial state, no path may reach a state without
  /// a `hold_deadline` edge before the hold has been settled or canceled.
  List<String> _holdProblems() {
    final def = _engine.definition;
    bool resolvesHold(FlowState s) =>
        s.actions.contains('settle_offer_funds') ||
        s.actions.contains('cancel_hold_invoice');
    final problems = <String>[];
    final seen = <String>{};
    final queue = [def.initialState];
    while (queue.isNotEmpty) {
      final state = def.state(queue.removeLast())!;
      if (!seen.add(state.name) || resolvesHold(state)) continue;
      final edges = state.transitions
          .where((t) => t.trigger == FlowTriggerType.holdDeadline);
      if (edges.length != 1 || !resolvesHold(def.state(edges.first.target)!)) {
        problems.add('state "${state.name}" can hold the maker\'s payment and '
            'needs one hold_deadline transition to a state that settles or '
            'cancels it');
      }
      queue.addAll([
        for (final t in state.transitions) ...[
          t.target,
          if (t.onFailTarget != null) t.onFailTarget!,
        ]
      ]);
    }
    return problems;
  }
}
