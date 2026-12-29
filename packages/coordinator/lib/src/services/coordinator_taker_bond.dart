part of 'coordinator_service.dart';

/// Sets what a transition does to the current taker's bond. The decision is
/// stored in the same SQL statement as the offer update; [TakerBonds] then
/// carries it out in the wallet.
class ReleaseBondAction extends FlowAction {
  @override
  String get name => 'release_bond';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async =>
      ctx.write.bondDecision = TakerBondDecision.release;
}

/// See [ReleaseBondAction].
class ForfeitBondAction extends FlowAction {
  @override
  String get name => 'forfeit_bond';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async =>
      ctx.write.bondDecision = TakerBondDecision.forfeit;
}

/// Fails when the taker reserved with a bond: nobody but the taker has said that
/// they paid, and they have no record to back that up.
class RequireNoBondAction extends FlowAction {
  @override
  String get name => 'require_no_bond';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async {
    final bonds = await flow._c._dbService.getTakerBondsForOffer(ctx.offer.id,
        takerPubkey: ctx.offer.takerPubkey);
    if (bonds.any((b) => b.state == TakerBondState.held)) {
      throw const FlowTransitionFailure(
          'The maker did not answer; the payment needs to be checked');
    }
  }

  @override
  List<String> validate(
          FlowEngine engine, FlowState state, FlowTransition edge) =>
      [
        if (edge.onFailTarget == null)
          'state "${state.name}": require_no_bond needs on_fail',
      ];
}

/// Keeps the maker's optional remark on a bad code in the audit history, where
/// the operator sees it if the taker asks for a review.
class RecordMakerNoteAction extends FlowAction {
  static const int maxLength = 500;

  @override
  String get name => 'record_maker_note';

  @override
  Future<void> run(GenericOfferFlow flow, FlowEffectContext ctx) async {
    final note = _cleanParam(ctx.params['maker_note']);
    if (note == null) return;
    ctx.write.audit['maker_note'] =
        note.length > maxLength ? note.substring(0, maxLength) : note;
  }
}

/// Startup check: an edge that removes the taker must say what happens to
/// their bond, and every `bond:` value must be known.
List<String> takerBondProblems(FlowDefinition def) {
  final problems = <String>[
    for (final s in def.states.values)
      if (s.bond != null &&
          !TakerBondDecision.values.any((d) => d.name == s.bond))
        'state "${s.name}": unknown bond decision "${s.bond}"',
  ];
  bool dropsTaker(FlowTransition t) =>
      t.actions.contains('clear_taker_fields') ||
      t.actions.contains('cancel_reservation');
  final queue = [
    for (final s in def.states.values)
      for (final t in s.transitions)
        if (t.actions.contains('reserve_taker')) t.target,
  ];
  final seen = <String>{};
  while (queue.isNotEmpty) {
    final state = def.state(queue.removeLast())!;
    if (!seen.add(state.name)) continue;
    for (final t in state.transitions) {
      if (!dropsTaker(t)) {
        queue.add(t.target);
        if (t.onFailTarget != null) queue.add(t.onFailTarget!);
        continue;
      }
      final decisions = t.actions
          .where((a) => a == 'release_bond' || a == 'forfeit_bond')
          .length;
      if (decisions != 1) {
        problems.add('${state.name} -[${t.event ?? t.trigger.name}]-> '
            '${t.target}: removes the taker and needs exactly one of '
            'release_bond, forfeit_bond');
      }
    }
  }
  return problems;
}

/// States between a reservation and the taker having done their part, i.e.
/// reported a payment, got it confirmed, lost the offer or entered a dispute.
List<String> openReservationStatesOf(FlowDefinition def) {
  final queue = [
    for (final s in def.states.values)
      for (final t in s.transitions)
        if (t.actions.contains('reserve_taker')) t.target,
  ];
  final open = <String>{};
  while (queue.isNotEmpty) {
    final state = def.state(queue.removeLast())!;
    if (state.nip69 == 'dispute' || state.terminal || !open.add(state.name)) {
      continue;
    }
    for (final t in state.transitions) {
      if (!t.actions.any(const {
        'clear_taker_fields',
        'cancel_reservation',
        'stamp_taker_charged_at',
        'stamp_maker_confirmed_at',
      }.contains)) {
        queue.add(t.target);
      }
    }
  }
  return open.toList();
}

/// Hold-invoice deposits from takers without a track record.
///
/// An unpaid bond never blocks an offer: the reservation is applied only once
/// the wallet holds the payment, so the first bond paid wins and the others are
/// returned. A held bond has at least a day ([kMinHoldCltvDelta]) before it
/// expires; undisputed trades end within hours, and a dispute collects it.
class TakerBonds {
  final GenericOfferFlow _flow;
  TakerBonds(this._flow);

  CoordinatorService get _c => _flow._c;

  /// How long a taker has to pay.
  static const Duration paymentWindow = Duration(minutes: 3);

  /// Some wallets cannot cancel an unpaid invoice before it expires, so it must
  /// expire soon. It outlives [paymentWindow] because others stop telling a held
  /// invoice from an expired one, and a payment made in time must be noticed.
  static const Duration _invoiceExpiry = Duration(minutes: 4);

  /// For a payment made in time to be noticed. A later one is returned: the
  /// taker has given up by then, and would lose the bond for not acting.
  static const Duration _noticeWindow = Duration(seconds: 5);

  /// Do not start, or accept, a bond with less time than this left to act.
  static const Duration minTimeLeft = Duration(seconds: 45);

  /// How long after losing a deposit a taker may ask for a review.
  static const Duration reviewRequestWindow = Duration(hours: 24);

  /// A review without a ruling ends after this; the deposit stays kept.
  static const Duration reviewRulingWindow = Duration(days: 7);
  static const int maxReviewNoteLength = 1000;

  /// New deposit invoices per minute, not counting paid ones. Keys are free, so
  /// a limit per key would not protect the wallet.
  int maxInvoicesPerMinute = 100;

  /// The most deposits that one `list_taker_bonds` answer carries.
  static const int _ownPageSize = 10;

  /// Keeps the answer well below the size limit of an encrypted message.
  static const int _reviewPageSize = 10;
  static const Duration _walletTimeout = Duration(seconds: 10);

  /// Clients poll while the user pays; the wallet is asked at most this often.
  static const Duration _minLookupInterval = Duration(seconds: 4);

  final Map<String, StreamSubscription<InvoiceUpdate>> _subscriptions = {};
  final Map<String, Timer> _expiryTimers = {};
  final Map<String, Future<void>> _work = {};
  final Map<String, DateTime> _lastLookup = {};
  Future<void>? _sweep;

  int amountFor(Offer offer) =>
      takerBondSats(offer.amountSats, _c.takerBondPercent);

  // ─── asking for a bond ────────────────────────────────────────────────────

  /// Null when [taker] may reserve [offer] right away. Otherwise the RPC answer
  /// that carries the bond invoice.
  Future<Map<String, dynamic>?> demand(
    Offer offer,
    FlowTransition reserve,
    Map<String, dynamic> params,
    String taker,
    String? clientVersion,
  ) async {
    if (_c.takerBondPercent <= 0) return null;
    // Before asking for money that could not reserve anything.
    await checkNoOpenReservation(taker);
    final trust = _c._takerTrust;
    if (trust != null &&
        !await _c._dbService.takerNeedsBond(taker, trust)) {
      return null;
    }
    if (params['taker_bond_v1'] != true) {
      // Apps from before bonds show this text as it is, in English.
      final percent =
          _c.takerBondPercent.toString().replaceFirst(RegExp(r'\.0$'), '');
      throw RpcException('UPDATE_APP',
          'Please update the app. You now need a $percent% bond.');
    }
    final backend = _c._paymentBackend;
    if (backend == null) throw Exception('No payment backend available.');
    if (_timeLeft(offer) < minTimeLeft * 2) {
      throw Exception('This offer is about to expire.');
    }
    // Fail on a bad bank or payout invoice now, not after the taker paid.
    // Reservation actions only prepare a write, so running them is harmless.
    final rehearsal = FlowEffectContext(
      offer: offer,
      transition: reserve,
      params: params,
      userPubkey: taker,
      isNewTaker: true,
      write: OfferWriteSpec(),
      now: _c._clock.now().toUtc(),
    );
    for (final action in reserve.actions) {
      await _flow._runAction(action, rehearsal);
    }

    final now = _c._clock.now().toUtc();
    for (final old in await _c._dbService
        .getPendingTakerBonds(_c._paymentSystem.id, taker)) {
      final reusable = old.offerId == offer.id &&
          old.invoice != null &&
          _sameParams(old.reserveParams, params) &&
          old.expiresAt.difference(now) > const Duration(seconds: 30);
      if (reusable) return _answer(old);
      // One unpaid bond per taker, so a key cannot pile up invoices.
      await _decide(old.paymentHash, TakerBondState.pending,
          TakerBondState.releasing, 'replaced by a newer request');
    }

    final preimage = _c._generatePreimage();
    final hash = sha256.convert(preimage).toString();
    var bond = TakerBond(
      paymentHash: hash,
      offerId: offer.id,
      takerPubkey: taker,
      paymentSystem: _c._paymentSystem.id,
      backendType: _c._paymentBackendType,
      amountSats: amountFor(offer),
      preimage: [for (final b in preimage) b.toRadixString(16).padLeft(2, '0')]
          .join(),
      reserveParams: params,
      clientVersion: clientVersion,
      expiresAt: now.add(paymentWindow),
    );
    // The preimage must be durable before anyone can pay the invoice.
    if (!await _c._dbService.createTakerBond(bond,
        maxUnpaid: maxInvoicesPerMinute,
        unpaidSince: bond.expiresAt.subtract(const Duration(minutes: 1)))) {
      AppLogger.warning('Refused a bond invoice: more than '
          '$maxInvoicesPerMinute unpaid ones in a minute.');
      throw const RpcException('TOO_MANY_DEPOSITS',
          'Too many bonds are being requested right now. Try again soon.');
    }
    try {
      final created = await backend.createHoldInvoice(
        amountSats: bond.amountSats,
        memo: '${_c._coordinatorName} - taker bond for offer ${offer.id}. '
            'Returned after a successful trade; lost if you cancel, run out '
            'of time or lose a dispute.',
        paymentHashHex: hash,
        expiry: _invoiceExpiry,
      );
      final delta = holdInvoiceCltvDelta(created.invoice);
      if (delta == null || delta < kMinHoldCltvDelta) {
        throw StateError('The coordinator wallet cannot hold payments long '
            'enough for a safe trade');
      }
      if (_c._paymentBackendType != 'nwc' &&
          created.paymentHash.isNotEmpty &&
          created.paymentHash != hash) {
        throw StateError('Wallet returned an unexpected payment hash');
      }
      await _c._dbService.saveTakerBondInvoice(hash, created.invoice);
      bond = (await _c._dbService.getTakerBond(hash)) ?? bond;
      if (bond.invoice == null) throw StateError('Bond invoice was not saved');
      final current = await _c._dbService.getOfferById(offer.id);
      if (bond.state != TakerBondState.pending ||
          _goneReason(current) != null) {
        await _cancelLateInvoice(hash, _goneReason(current) ?? kOfferTaken);
        checkAvailable(current, taker);
        throw const RpcException('TRY_AGAIN', 'Please try again.');
      }
    } on RpcException {
      rethrow;
    } catch (_) {
      await _decide(hash, TakerBondState.pending, TakerBondState.releasing,
          'invoice could not be created');
      rethrow;
    }
    _watch(bond);
    return _answer(bond);
  }

  /// The database does not keep the order of the keys.
  static bool _sameParams(Map<String, dynamic> a, Map<String, dynamic> b) =>
      a.length == b.length &&
      a.entries.every((e) =>
          b.containsKey(e.key) && jsonEncode(b[e.key]) == jsonEncode(e.value));

  /// One offer at a time, so that a key cannot block several at once.
  Future<void> checkNoOpenReservation(String taker) async {
    if (await _c._dbService.takerHasOpenReservation(taker)) {
      throw const RpcException('OTHER_RESERVATION',
          'You have another offer reserved. Finish or cancel it first.');
    }
  }

  /// Why nobody can reserve [offer] now; null when they can.
  String? _goneReason(Offer? offer) {
    if (offer?.takerPubkey != null) return kOfferTaken;
    final open = offer != null &&
        _flow._engine.transitionFor(offer.statusRaw, kRpcReserveOffer) != null;
    return open ? null : kOfferClosed;
  }

  /// Tells [taker] in plain words that they were too late for [offer].
  void checkAvailable(Offer? offer, String taker) {
    if (offer?.takerPubkey == taker) return;
    switch (_goneReason(offer)) {
      case kOfferTaken:
        throw const RpcException(
            kOfferTaken, 'Someone else reserved this offer first.');
      case kOfferClosed:
        throw const RpcException(
            kOfferClosed, 'This offer is no longer available.');
    }
  }

  /// The offer went while the wallet created this bond's invoice. The bond may
  /// already count as returned, from before there was anything to cancel.
  Future<void> _cancelLateInvoice(String hash, String reason) async {
    await _c._dbService.moveTakerBond(hash,
        from: TakerBondState.pending,
        to: TakerBondState.releasing,
        reason: reason);
    await _drive(hash);
    if (await _c._dbService.moveTakerBond(hash,
        from: TakerBondState.released, to: TakerBondState.releasing)) {
      await _drive(hash);
    }
  }

  Map<String, dynamic> _answer(TakerBond bond) => {
        'bond_required': true,
        'offer_id': bond.offerId,
        'taker_bond': bond.toRpcJson(),
      };

  /// Time until the offer's current state times out. Reserving a taker-code
  /// offer opens a fresh window; with a maker's code the old one keeps running.
  Duration _timeLeft(Offer offer) =>
      _flow._timeoutAt(offer)?.difference(_c._clock.now().toUtc()) ??
      const Duration(days: 1);

  // ─── queries and claims from the taker ────────────────────────────────────

  /// The taker's bond [hash], or else their most relevant one on this offer.
  Future<TakerBond?> _forTaker(String offerId, String taker,
      {String? hash}) async {
    final bonds =
        await _c._dbService.getTakerBondsForOffer(offerId, takerPubkey: taker);
    if (hash != null) {
      return bonds.where((b) => b.paymentHash == hash).firstOrNull;
    }
    return bonds
            .where((b) =>
                b.state == TakerBondState.refundDue ||
                b.state == TakerBondState.refunding)
            .firstOrNull ??
        bonds.firstOrNull;
  }

  /// `get_taker_bond`: bond status, plus the reserved offer once it is held.
  Future<Map<String, dynamic>> status(String offerId, String taker,
      {String? hash}) async {
    var bond = await _forTaker(offerId, taker, hash: hash);
    if (bond == null) return {};
    if (bond.state == TakerBondState.pending) {
      final now = _c._clock.now();
      final last = _lastLookup[bond.paymentHash];
      if (last == null || now.difference(last) >= _minLookupInterval) {
        _lastLookup[bond.paymentHash] = now;
        await _drive(bond.paymentHash);
        bond = await _forTaker(offerId, taker, hash: hash) ?? bond;
      }
    }
    final offer = await _c._dbService.getOfferById(offerId);
    return {
      'taker_bond': await _takerJson(bond),
      if (bond.state == TakerBondState.held && offer?.takerPubkey == taker)
        'offer': _flow._takerOfferJson(offer!, taker),
    };
  }

  Future<Map<String, dynamic>> _takerJson(TakerBond bond) async {
    final until = await _reviewUntil(bond);
    return {
      ...bond.toRpcJson(),
      if (until != null) 'review_until': until.toIso8601String(),
      if (bond.state == TakerBondState.inReview)
        'review_ends_at': bond.reviewRequestedAt!
            .add(reviewRulingWindow)
            .toUtc()
            .toIso8601String(),
    };
  }

  // ─── reviews of a kept bond ───────────────────────────────────────────────

  /// Until when the taker may ask for a review; null when they may not.
  ///
  /// Only for a taker who took part: their code was rejected by the maker, or
  /// they were shown the maker's code. Going silent, or cancelling before that,
  /// would otherwise cost the operator's time for nothing. A bond that was lost
  /// in a dispute was judged by the operator already.
  Future<DateTime?> _reviewUntil(TakerBond bond) async {
    final decidedAt = bond.decidedAt;
    if (bond.state != TakerBondState.forfeited &&
            bond.state != TakerBondState.forfeiting ||
        bond.reviewRequestedAt != null ||
        bond.heldAt == null ||
        decidedAt == null) {
      return null;
    }
    final until = decidedAt.add(reviewRequestWindow);
    if (!_c._clock.now().toUtc().isBefore(until)) return null;
    final offer = await _c._dbService.getOfferById(bond.offerId);
    if (offer == null) return null;
    final history = await _historyOf(bond);
    if (history.any((row) => row['to_state'] == 'dispute')) return null;
    final tookPart =
        _c._instrumentForCategory(offer.category).makerProvidesCode ||
            history.any((row) => row['event'] == kRpcMarkBlikInvalid);
    return tookPart ? until : null;
  }

  /// The offer's history while [bond]'s taker had it.
  Future<List<Map<String, dynamic>>> _historyOf(TakerBond bond) async {
    final from = bond.heldAt;
    final to = bond.decidedAt;
    if (from == null) return const [];
    return [
      for (final row in await _c._dbService.getOfferStateHistory(bond.offerId))
        if (DateTime.tryParse('${row['created_at']}') case final at?
            when !at.isBefore(from) && (to == null || !at.isAfter(to)))
          row,
    ];
  }

  /// `request_bond_review`: the taker explains why they should get a kept bond
  /// back. The offer and the maker's funds are not affected.
  Future<Map<String, dynamic>> requestReview(
      String offerId, String taker, Map<String, dynamic> params) async {
    final note = _cleanParam(params['note']);
    if (note == null || note.length > maxReviewNoteLength) {
      throw RpcException('INVALID_NOTE',
          'Explain what happened in 1 to $maxReviewNoteLength characters.');
    }
    final hash = _cleanParam(params['payment_hash']);
    var bond = await _forTaker(offerId, taker, hash: hash);
    if (bond == null) throw Exception('No bond found for this offer.');
    if (bond.state == TakerBondState.inReview) {
      return {'taker_bond': await _takerJson(bond)};
    }
    if (await _reviewUntil(bond) == null) {
      throw const RpcException('REVIEW_NOT_POSSIBLE',
          'This bond cannot be reviewed, or the time to ask is over.');
    }
    // Collect it first, so that it cannot expire during the review.
    if (bond.state == TakerBondState.forfeiting) await _drive(bond.paymentHash);
    if (!await _c._dbService.openTakerBondReview(bond.paymentHash, note)) {
      throw const RpcException(
          'TRY_AGAIN', 'The bond is still being processed. Try again.');
    }
    AppLogger.info('Taker asked for a review of bond ${bond.paymentHash}.',
        offerId: offerId);
    bond = await _c._dbService.getTakerBond(bond.paymentHash) ?? bond;
    return {'taker_bond': await _takerJson(bond)};
  }

  /// `list_bond_reviews`, for the operator: open reviews, oldest first.
  Future<Map<String, dynamic>> listReviews() async {
    final open = await _c._dbService.getTakerBondReviews(_c._paymentSystem.id);
    final reviews = <Map<String, dynamic>>[];
    for (final bond in open.take(_reviewPageSize)) {
      final offer = await _c._dbService.getOfferById(bond.offerId);
      if (offer == null) continue;
      reviews.add({
        'taker_bond': await _takerJson(bond),
        'taker_pubkey': bond.takerPubkey,
        'note': bond.reviewNote,
        'record': await _c._dbService.getTakerBondRecord(bond.takerPubkey),
        'offer': {
          'id': offer.id,
          'amount_sats': offer.amountSats,
          'maker_fees': offer.makerFees,
          'status': offer.statusRaw,
          'created_at': offer.createdAt.toUtc().toIso8601String(),
          'fiat_amount': offer.fiatAmount,
          'fiat_currency': offer.fiatCurrency,
          'maker_pubkey': offer.makerPubkey,
          'taker_pubkey': bond.takerPubkey,
          'payment_system': _c._paymentSystem.id,
        },
        'history': [
          for (final row in await _historyOf(bond))
            {
              'from_state': row['from_state'],
              'to_state': row['to_state'],
              'event': row['event'],
              'actor': row['actor'],
              'created_at': row['created_at'],
              if (row['metadata'] case {'maker_note': final String makerNote})
                'maker_note': makerNote,
            },
        ],
      });
    }
    return {'reviews': reviews, 'total': open.length};
  }

  /// `resolve_bond_review`, for the operator.
  Future<Map<String, dynamic>> resolveReview(
      Map<String, dynamic> params) async {
    final hash = _cleanParam(params['payment_hash']);
    final returnBond = switch (params['decision']) {
      'return' => true,
      'keep' => false,
      _ => throw Exception('decision must be "return" or "keep"'),
    };
    if (hash == null) {
      throw Exception('Missing required parameter: payment_hash');
    }
    if (!await _c._dbService
        .closeTakerBondReview(hash, returnBond: returnBond)) {
      throw const RpcException(
          'REVIEW_CLOSED', 'This review was already decided or has ended.');
    }
    final bond = await _c._dbService.getTakerBond(hash);
    AppLogger.info(
        'Bond review $hash: ${returnBond ? 'returned to the taker' : 'kept'}.',
        offerId: bond?.offerId);
    return {'taker_bond': bond?.toRpcJson()};
  }

  /// `list_taker_bonds`: deposits of [taker] that are not settled yet, so that
  /// a new or reinstalled app can follow and collect them.
  Future<Map<String, dynamic>> listOwn(String taker) async {
    final now = _c._clock.now().toUtc();
    final bonds = await _c._dbService.getUnsettledTakerBonds(
        _c._paymentSystem.id, taker,
        keptAfter: now.subtract(reviewRequestWindow), limit: _ownPageSize);
    final result = <Map<String, dynamic>>[];
    for (final bond in bonds) {
      final json = await _takerJson(bond);
      if (bond.state == TakerBondState.forfeited &&
          !json.containsKey('review_until')) {
        continue;
      }
      final offer = await _c._dbService.getOfferById(bond.offerId);
      if (offer == null) continue;
      result.add({
        'taker_bond': json,
        // The offer may have another taker by now: only what everyone can see.
        'offer': {
          'id': offer.id,
          'amount_sats': offer.amountSats,
          'status': offer.statusRaw,
          'created_at': offer.createdAt.toUtc().toIso8601String(),
          'fiat_amount': offer.fiatAmount,
          'fiat_currency': offer.fiatCurrency,
          'taker_pubkey': taker,
          'payment_system': _c._paymentSystem.id,
        },
      });
    }
    return {'bonds': result};
  }

  /// `cancel_taker_bond`: makes an unpaid bond unpayable. A bond that was paid
  /// already has reserved the offer, and the answer says so.
  Future<Map<String, dynamic>> cancel(String offerId, String taker,
      {String? hash}) async {
    var bond = await _forTaker(offerId, taker, hash: hash);
    if (hash == null) {
      // An older bond on this offer may still be waiting for its refund.
      final pending = await _c._dbService
          .getPendingTakerBonds(_c._paymentSystem.id, taker);
      bond = pending.where((b) => b.offerId == offerId).firstOrNull ?? bond;
    }
    if (bond?.state == TakerBondState.pending) {
      await _drive(bond!.paymentHash);
      await _decide(bond.paymentHash, TakerBondState.pending,
          TakerBondState.releasing, 'canceled by the taker');
    }
    return status(offerId, taker, hash: bond?.paymentHash);
  }

  /// Bond summary for `get_offer_details`. [taker] null means the operator.
  Future<Map<String, dynamic>?> describe(Offer offer, {String? taker}) async {
    if (taker != null) {
      final bond = await _forTaker(offer.id, taker);
      return bond == null ? null : _takerJson(bond);
    }
    final bonds = await _c._dbService.getTakerBondsForOffer(offer.id);
    final bond =
        bonds.where((b) => b.takerPubkey == offer.takerPubkey).firstOrNull ??
            bonds.firstOrNull;
    return bond == null
        ? null
        : {...bond.toRpcJson(), 'taker_pubkey': bond.takerPubkey}
      ?..remove('invoice');
  }

  /// `claim_taker_bond`: pays back a bond that was collected, and that a ruling
  /// then gave to the taker. Does not wait for the offer: that can take long,
  /// and is up to its maker or the next taker.
  Future<Map<String, dynamic>> claim(
      String offerId, String taker, Map<String, dynamic> params) async {
    final bond = await _forTaker(offerId, taker,
        hash: _cleanParam(params['payment_hash']));
    if (bond == null ||
        bond.state != TakerBondState.refundDue &&
            bond.state != TakerBondState.refunding) {
      throw Exception('No bond to claim for this offer.');
    }
    if (bond.state == TakerBondState.refundDue) {
      final offer = await _c._dbService.getOfferById(offerId);
      if (offer == null) throw Exception('Offer not found');
      final payout = await _c._validateOutgoingInstruction(
        invoice: _cleanParam(params['taker_invoice']),
        offer: _cleanParam(params['taker_offer']),
        expectedAmountSats: bond.amountSats,
        action: kRpcClaimTakerBond,
      );
      await _c._dbService.moveTakerBond(
        bond.paymentHash,
        from: TakerBondState.refundDue,
        to: TakerBondState.refunding,
        refundInvoice: payout.invoice,
        refundOffer: payout.offer,
      );
    }
    await _drive(bond.paymentHash);
    final current = await _c._dbService.getTakerBond(bond.paymentHash);
    return {'taker_bond': await _takerJson(current ?? bond)};
  }

  // ─── carrying decisions out ───────────────────────────────────────────────

  /// After an offer transition: act on the decision it stored, if any.
  void onOfferChanged(String offerId) {
    unawaited(() async {
      try {
        for (final bond in await _c._dbService.getTakerBondsForOffer(offerId)) {
          if (bond.state != TakerBondState.pending &&
              TakerBondState.open.contains(bond.state)) {
            await _drive(bond.paymentHash);
          }
        }
      } catch (e) {
        // The minute sweep retries.
        AppLogger.warning('Taker bond update failed: $e', offerId: offerId);
      }
    }());
  }

  /// The offer was reserved or closed: makes the unpaid invoices of everybody
  /// else unpayable, so that they learn it before they pay.
  void onOfferGone(String offerId, String reason) {
    unawaited(() async {
      try {
        final lost = <String>[];
        // Decide all first: the wallet can be slow, the database is not.
        for (final bond in await _c._dbService.getTakerBondsForOffer(offerId)) {
          if (bond.state == TakerBondState.pending &&
              await _c._dbService.moveTakerBond(bond.paymentHash,
                  from: TakerBondState.pending,
                  to: TakerBondState.releasing,
                  reason: reason)) {
            lost.add(bond.paymentHash);
          }
        }
        for (final hash in lost) {
          await _drive(hash);
        }
      } catch (e) {
        // The minute sweep retries.
        AppLogger.warning('Losing taker bonds not canceled yet: $e',
            offerId: offerId);
      }
    }());
  }

  /// One pass over every bond with a wallet call to make or to watch.
  Future<void> sweep() =>
      _sweep ??= _runSweep().whenComplete(() => _sweep = null);

  Future<void> _runSweep() async {
    try {
      final ended = await _c._dbService.expireTakerBondReviews(
          _c._paymentSystem.id,
          _c._clock.now().toUtc().subtract(reviewRulingWindow));
      if (ended > 0) {
        AppLogger.warning('$ended bond review(s) ended without a ruling.');
      }
      for (final bond
          in await _c._dbService.getOpenTakerBonds(_c._paymentSystem.id)) {
        if (_c._shuttingDown) return;
        await _drive(bond.paymentHash);
      }
    } catch (e) {
      AppLogger.warning('Taker bond sweep failed: $e');
    }
  }

  Future<bool> _decide(String hash, TakerBondState from, TakerBondState to,
      String reason) async {
    final moved = await _c._dbService
        .moveTakerBond(hash, from: from, to: to, reason: reason);
    if (moved && to == TakerBondState.releasing) unawaited(_drive(hash));
    return moved;
  }

  void _watch(TakerBond bond) {
    final hash = bond.paymentHash;
    _expiryTimers[hash] = Timer(
        bond.expiresAt.difference(_c._clock.now().toUtc()) +
            const Duration(seconds: 1),
        () => unawaited(_drive(hash)));
    _subscriptions[hash] = _c._paymentBackend!
        .subscribeToInvoiceUpdates(paymentHashHex: hash)
        .listen((update) {
      if (update.paymentHash != hash) return;
      if (update.status == InvoiceStatus.ACCEPTED ||
          update.status == InvoiceStatus.CANCELED) {
        unawaited(_drive(hash));
      }
    }, onError: (Object e) {
      // Client polls, the expiry timer and the sweep still look it up.
      AppLogger.warning('Taker bond subscription failed: $e');
    });
  }

  void _unwatch(String hash) {
    _expiryTimers.remove(hash)?.cancel();
    _lastLookup.remove(hash);
    final subscription = _subscriptions.remove(hash);
    if (subscription != null) unawaited(subscription.cancel());
  }

  /// Moves one bond as far as it can go. Serialized per bond; errors are kept
  /// for the next sweep, since the decision itself is already stored.
  Future<void> _drive(String hash) {
    final previous = _work[hash] ?? Future<void>.value();
    late final Future<void> operation;
    operation = previous.then((_) async {
      if (_c._shuttingDown) return;
      try {
        await _step(hash);
      } on InvoiceCancelPending catch (e) {
        AppLogger.info('Taker bond not returned yet, will retry: $e.');
      } catch (e, st) {
        AppLogger.warning('Taker bond $hash not completed, will retry: $e',
            error: e, stackTrace: st);
      }
    }).whenComplete(() {
      if (identical(_work[hash], operation)) _work.remove(hash);
    });
    return _work[hash] = operation;
  }

  Future<void> _step(String hash) async {
    final bond = await _c._dbService.getTakerBond(hash);
    final backend = _c._paymentBackend;
    if (bond == null || backend == null) return;
    if (bond.state != TakerBondState.pending) _unwatch(hash);
    if (!TakerBondState.open.contains(bond.state)) return;
    if (bond.backendType != _c._paymentBackendType) {
      AppLogger.severe('Taker bond $hash belongs to the ${bond.backendType} '
          'wallet, not ${_c._paymentBackendType}; reconnect it to finish '
          '"${bond.state.name}".');
      return;
    }
    switch (bond.state) {
      case TakerBondState.pending:
        await _checkPayment(bond, backend);
      case TakerBondState.releasing:
        await _return(bond, backend);
      case TakerBondState.securing:
        await _collect(bond, backend, TakerBondState.secured);
      case TakerBondState.forfeiting:
        await _collect(bond, backend, TakerBondState.forfeited);
      case TakerBondState.refunding:
        await _refund(bond);
      default:
        break;
    }
  }

  Future<InvoiceDetails> _lookup(PaymentService backend, String hash) =>
      backend.lookupInvoice(paymentHashHex: hash).timeout(_walletTimeout);

  Future<void> _checkPayment(TakerBond bond, PaymentService backend) async {
    final hash = bond.paymentHash;
    // Normally [onOfferGone] did this already.
    final gone = _goneReason(await _c._dbService.getOfferById(bond.offerId));
    if (gone != null) {
      if (await _c._dbService.moveTakerBond(hash,
          from: TakerBondState.pending,
          to: TakerBondState.releasing,
          reason: gone)) {
        await _step(hash);
      }
      return;
    }
    final invoice = await _lookup(backend, hash);
    final now = _c._clock.now().toUtc();
    if (invoice.status == InvoiceStatus.ACCEPTED &&
        invoice.error == null &&
        now.isBefore(bond.expiresAt.add(_noticeWindow))) {
      await _reserve(bond);
      return;
    }
    if (now.isBefore(bond.expiresAt)) return;
    // Decide first: a payment that arrives now is returned, not reserved.
    if (await _c._dbService.moveTakerBond(hash,
        from: TakerBondState.pending,
        to: TakerBondState.releasing,
        reason: kBondNotPaidInTime)) {
      await _step(hash);
    }
  }

  /// The bond is held: apply the reservation the taker asked for, or give the
  /// bond back when the offer is no longer available.
  Future<void> _reserve(TakerBond bond) async {
    var problem = 'the reservation was refused';
    try {
      // Another change to the offer (say, its maker's) may win one round.
      for (var attempt = 0; attempt < 3; attempt++) {
        final offer = await _c._dbService.getOfferById(bond.offerId);
        final edge = offer == null
            ? null
            : _flow._engine.transitionFor(offer.statusRaw, kRpcReserveOffer);
        if (offer == null || offer.takerPubkey != null || edge == null) {
          problem = _goneReason(offer) ?? problem;
          break;
        }
        if (_c._instrumentForCategory(offer.category).makerProvidesCode &&
            _timeLeft(offer) < minTimeLeft) {
          problem = 'the code was about to expire';
          break;
        }
        if (await _flow._applyTransition(offer, edge, bond.reserveParams,
            trigger: 'user_action',
            actorName: edge.actor?.name,
            actorPubkey: bond.takerPubkey,
            clientVersion: bond.clientVersion,
            holdBondHash: bond.paymentHash)) {
          _unwatch(bond.paymentHash);
          return;
        }
      }
    } catch (e) {
      problem = 'reservation failed: $e';
    }
    // No effect if the reservation was committed and only a later step failed.
    if (await _c._dbService.moveTakerBond(bond.paymentHash,
        from: TakerBondState.pending,
        to: TakerBondState.releasing,
        reason: problem)) {
      await _step(bond.paymentHash);
    }
  }

  Future<void> _return(TakerBond bond, PaymentService backend) async {
    final hash = bond.paymentHash;
    var to = TakerBondState.released;
    try {
      await backend.cancelInvoice(paymentHashHex: hash).timeout(_walletTimeout);
    } catch (_) {
      final invoice = await _lookup(backend, hash);
      if (invoice.status == InvoiceStatus.SETTLED) {
        // Collected for a dispute just before the ruling: owe it instead.
        to = TakerBondState.refundDue;
      } else if (invoice.status != InvoiceStatus.CANCELED &&
          !invoice.notFound) {
        rethrow;
      }
    }
    await _c._dbService
        .moveTakerBond(hash, from: TakerBondState.releasing, to: to);
  }

  Future<void> _collect(
      TakerBond bond, PaymentService backend, TakerBondState to) async {
    final hash = bond.paymentHash;
    for (var attempt = 1;; attempt++) {
      try {
        await backend
            .settleInvoice(preimageHex: bond.preimage)
            .timeout(_walletTimeout);
        break;
      } catch (_) {
        final invoice = await _lookup(backend, hash);
        if (invoice.status == InvoiceStatus.SETTLED) break;
        if (invoice.error != null || invoice.status != InvoiceStatus.CANCELED) {
          rethrow;
        }
        // As for the maker's hold: believe "canceled" only the second time.
        if (attempt == 2) {
          AppLogger.severe(
              'BOND LOST: the wallet returned bond $hash '
              '(${bond.amountSats} sats) before it was collected.',
              offerId: bond.offerId);
          await _c._dbService.moveTakerBond(hash,
              from: bond.state,
              to: TakerBondState.released,
              reason: 'returned by the wallet before it was collected');
          return;
        }
      }
    }
    // Fails when a ruling came in meanwhile; its own decision is driven next.
    await _c._dbService.moveTakerBond(hash, from: bond.state, to: to);
  }

  Future<void> _refund(TakerBond bond) async {
    final offer = await _c._dbService.getOfferById(bond.offerId);
    if (offer == null) return;
    final result = await _c._attemptOutgoingPayment(
      offer: offer,
      purpose: '${DatabaseService.bondRefundPurpose}${bond.paymentHash}',
      // Stays the same until this claim is paid or has failed.
      revision: bond.updatedAt!.microsecondsSinceEpoch,
      invoice: bond.refundInvoice,
      bolt12Offer: bond.refundOffer,
      amountSats: bond.amountSats,
      feeLimitSat: max(10, (bond.amountSats * 0.01).ceil()),
    );
    if (result.isSuccess) {
      await _c._dbService.moveTakerBond(bond.paymentHash,
          from: TakerBondState.refunding, to: TakerBondState.refunded);
    } else if (result.status == PaymentStatus.FAILED) {
      // The taker can claim again with a fresh invoice.
      await _c._dbService.moveTakerBond(bond.paymentHash,
          from: TakerBondState.refunding,
          to: TakerBondState.refundDue,
          reason: 'refund payment failed');
    }
    // Anything else may still succeed; the sweep reconciles it.
  }

  Future<void> shutdown() async {
    for (final hash in {..._subscriptions.keys, ..._expiryTimers.keys}) {
      _unwatch(hash);
    }
    await _sweep;
    await Future.wait(_work.values.toList());
  }
}
