import 'package:bitblik_core/core.dart';
import 'package:ndk/ndk.dart';

import '../services/taker_bond.dart' show bondReviewOffer;
import 'coordinator_session.dart';

class CoordinatorDisputeCase {
  final Offer offer;
  final List<Map<String, dynamic>> stateHistory;
  final bool isFinal;
  final bool makerRefundInvoiceReady;
  final String paymentBackendType;
  final bool paymentBackendAvailable;
  final int makerRefundSats;
  final int takerPayoutSats;
  final Map<String, dynamic> paymentDiagnostics;

  /// The deposit of the offer's taker, if they had to pay one.
  final TakerBondInfo? takerBond;

  /// False for a coordinator from before no-fault rulings.
  final bool canRuleNoFault;

  /// False for a coordinator that cannot record a refund paid outside it.
  final bool canMarkRefunded;

  const CoordinatorDisputeCase({
    required this.offer,
    required this.stateHistory,
    this.isFinal = false,
    required this.makerRefundInvoiceReady,
    required this.paymentBackendType,
    required this.paymentBackendAvailable,
    required this.makerRefundSats,
    required this.takerPayoutSats,
    this.paymentDiagnostics = const {},
    this.takerBond,
    this.canRuleNoFault = false,
    this.canMarkRefunded = false,
  });

  /// Collected for this dispute, and not decided yet.
  bool get hasBondToRuleOn =>
      const {'securing', 'secured'}.contains(takerBond?.state);
}

/// How much a coordinator asks of takers without a track record.
class BondSettings {
  final double percent;

  /// From the coordinator's environment.
  final double defaultPercent;
  final bool usesDefault;

  /// Must be sent back with a change; see [DisputeCaseRepository.setBondPercent].
  final int revision;

  const BondSettings({
    required this.percent,
    required this.defaultPercent,
    required this.usesDefault,
    required this.revision,
  });

  factory BondSettings.fromJson(Map<String, dynamic> json) => BondSettings(
    percent: (json['percent'] as num).toDouble(),
    defaultPercent: (json['default_percent'] as num).toDouble(),
    usesDefault: json['uses_default'] == true,
    revision: json['revision'] as int,
  );
}

/// A kept deposit whose taker asked for a review.
class BondReview {
  final TakerBondInfo bond;

  /// Names the reviewed taker; see [bondReviewOffer].
  final Offer offer;

  /// The offer's current state, which the review does not affect.
  final String offerState;
  final String takerPubkey;
  final String note;

  /// Earlier trades and deposits of this taker with this coordinator.
  final Map<String, int> record;

  /// What happened to the offer while this taker had it.
  final List<Map<String, dynamic>> history;

  const BondReview({
    required this.bond,
    required this.offer,
    required this.offerState,
    required this.takerPubkey,
    required this.note,
    required this.record,
    required this.history,
  });

  static BondReview? tryParse(Map<String, dynamic> json, String coordinator) {
    final bond = TakerBondInfo.tryParse(json['taker_bond']);
    final taker = json['taker_pubkey'];
    final rawOffer = json['offer'];
    if (bond == null || taker is! String || rawOffer is! Map) return null;
    final offer = Offer.fromJson({
      ...Map<String, dynamic>.from(rawOffer),
      'coordinator_pubkey': coordinator,
    });
    final record = json['record'];
    final history = json['history'];
    return BondReview(
      bond: bond,
      offer: bondReviewOffer(offer, taker),
      offerState: offer.statusRaw,
      takerPubkey: taker,
      note: json['note']?.toString() ?? '',
      record: {
        if (record is Map)
          for (final entry in record.entries)
            if (entry.value case final int count) '${entry.key}': count,
      },
      history: [
        if (history is List)
          for (final row in history.whereType<Map>())
            Map<String, dynamic>.from(row),
      ],
    );
  }
}

class RulingChatNotificationResult {
  final List<String> failedParticipants;

  const RulingChatNotificationResult({this.failedParticipants = const []});

  bool get deliveredToBoth => failedParticipants.isEmpty;
}

({String maker, String taker}) rulingChatMessages(
  CoordinatorDisputeCase dispute, {
  required bool makerWins,
  bool noFault = false,
}) {
  final offer = dispute.offer;
  final app = paymentSystemForOffer(offer).brandName;
  final deposit = dispute.hasBondToRuleOn
      ? 'Your bond of ${dispute.takerBond!.amountSats} sats'
      : null;
  final depositReturned = deposit == null
      ? ''
      : ' $deposit is returned. $app collects it for you; open the app to receive it.';
  if (noFault) {
    return (
      maker:
          'Dispute ruling for offer ${offer.id}: nobody was at fault. '
          'The ruling authorizes a refund of ${dispute.makerRefundSats} sats to you. '
          'Please submit the refund invoice in ${paymentSystemForOffer(offer).brandName}.',
      taker:
          'Dispute ruling for offer ${offer.id}: nobody was at fault. '
          'The maker is refunded.$depositReturned',
    );
  }
  if (makerWins) {
    return (
      maker:
          'Dispute ruling for offer ${offer.id}: the coordinator ruled in your favor. '
          'The ruling authorizes a refund of ${dispute.makerRefundSats} sats. '
          'Please submit the refund invoice in ${paymentSystemForOffer(offer).brandName}.',
      taker:
          'Dispute ruling for offer ${offer.id}: the coordinator ruled in favor of the maker. '
          'The ruling authorizes a refund of ${dispute.makerRefundSats} sats to the maker.'
          '${deposit == null ? '' : ' $deposit stays with the coordinator.'}',
    );
  }
  return (
    maker:
        'Dispute ruling for offer ${offer.id}: the coordinator ruled in favor of the taker. '
        'The ruling authorizes a payout of ${dispute.takerPayoutSats} sats to the taker.',
    taker:
        'Dispute ruling for offer ${offer.id}: the coordinator ruled in your favor. '
        'The ruling authorizes your payout of ${dispute.takerPayoutSats} sats.$depositReturned',
  );
}

class DisputeCaseRepository {
  final CoordinatorSession session;
  final DisputeCommunicationService communication;

  DisputeCaseRepository({required this.session})
    : communication = DisputeCommunicationService(ndk: session.ndk);

  /// Returns every non-final coordinator offer with authoritative raw states,
  /// allowing the operator to enter its participant chat at any active stage.
  /// Older backends fall back to the public open-dispute view.
  Future<List<Offer>> listDisputes() async {
    final coordinator = session.expectedCoordinatorPubkey;
    final rpc = session.rpc;
    if (coordinator == null || rpc == null) {
      throw StateError('Log in with a coordinator.');
    }
    const pageSize = 25;
    Map<String, dynamic>? cursor;
    final offersById = <String, Offer>{};
    try {
      while (true) {
        final response = await rpc.send(
          NostrRequest(
            method: kRpcListDisputes,
            params: {'limit': pageSize, 'cursor': ?cursor},
          ),
          coordinator,
          relays: session.coordinatorRelays,
        );
        if (response.error != null) {
          final message =
              response.error!['message']?.toString() ?? 'RPC failed.';
          if (message.toLowerCase().contains('unknown method')) {
            return await _listHydratedPublicDisputes();
          }
          throw StateError(message);
        }
        final raw = response.result?['offers'];
        if (raw is! List) {
          throw const FormatException('Invalid list_disputes response.');
        }
        for (final entry in raw.whereType<Map>()) {
          final offer = Offer.fromJson({
            ...Map<String, dynamic>.from(entry),
            'coordinator_pubkey': coordinator,
          });
          offersById[offer.id] = offer;
        }
        final next = response.result?['next_cursor'];
        if (next == null) break;
        if (next is! Map) {
          throw const FormatException('Invalid list_disputes pagination.');
        }
        final nextCursor = Map<String, dynamic>.from(next);
        if (nextCursor['id'] == cursor?['id']) {
          throw const FormatException('Invalid list_disputes pagination.');
        }
        cursor = nextCursor;
      }
    } catch (error) {
      if (error.toString().toLowerCase().contains('unknown method')) {
        return await _listHydratedPublicDisputes();
      }
      rethrow;
    }
    final offers = await Future.wait(
      offersById.values.map(_hydrateMissingParticipants),
    );
    offers.sort(
      (a, b) =>
          (b.disputeAt ?? b.createdAt).compareTo(a.disputeAt ?? a.createdAt),
    );
    return offers;
  }

  /// Public offer events deliberately omit participant identities. Older
  /// coordinator backends without `list_disputes` therefore need one
  /// authenticated detail lookup per public row before DMs can be assigned to
  /// maker/taker lanes. A stale public row remains visible even if its local
  /// record no longer exists.
  Future<List<Offer>> _listHydratedPublicDisputes() async {
    final publicOffers = await listPublicDisputes();
    final offers = await Future.wait(
      publicOffers.map((offer) async {
        try {
          return (await fetchCase(offer.id)).offer;
        } catch (_) {
          return offer;
        }
      }),
    );
    offers.sort(
      (a, b) =>
          (b.disputeAt ?? b.createdAt).compareTo(a.disputeAt ?? a.createdAt),
    );
    return offers;
  }

  Future<Offer> _hydrateMissingParticipants(Offer offer) async {
    if (offer.makerPubkey.isNotEmpty && offer.takerPubkey?.isNotEmpty == true) {
      return offer;
    }
    try {
      return (await fetchCase(offer.id)).offer;
    } catch (_) {
      return offer;
    }
  }

  Future<List<Offer>> listPublicDisputes() async {
    final coordinator = session.expectedCoordinatorPubkey;
    if (coordinator == null) throw StateError('Log in with a coordinator.');
    // An offer is parameterized replaceable by its `d` tag. Query every
    // public coordinator path we know, then select its latest version locally.
    // Relying on a relay-side `#s=dispute` filter alone can miss an offer when
    // a coordinator's NIP-65 list recently changed or a relay implements tag
    // filtering incompletely.
    final relays = {
      ...session.coordinatorRelays,
      ...kDiscoveryRelays,
    }.toList(growable: false);
    final response = session.ndk.requests.query(
      name: 'coordinator-console-disputes',
      filter: Filter(kinds: [kKindOffer], authors: [coordinator]),
      explicitRelays: relays,
      cacheRead: false,
      timeout: const Duration(seconds: 8),
    );
    final events = await response.future;
    final newest = <String, Nip01Event>{};
    for (final event in events) {
      if (event.pubKey != coordinator) continue;
      final id = event.getDtag();
      if (id == null) continue;
      final current = newest[id];
      if (current == null || event.createdAt > current.createdAt) {
        newest[id] = event;
      }
    }
    final offers = newest.values
        .where((event) => event.getTags('s').contains('dispute'))
        .map(
          (event) => Offer.fromNostrEvent(event).copyWith(
            status: OfferStatus.dispute,
            statusRaw: OfferStatus.dispute.name,
          ),
        )
        .toList();
    offers.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return offers;
  }

  Future<CoordinatorDisputeCase> fetchCase(String offerId) async {
    final coordinator = session.expectedCoordinatorPubkey;
    final rpc = session.rpc;
    if (coordinator == null || rpc == null) {
      throw StateError('Coordinator signer is not authenticated.');
    }
    final response = await rpc.send(
      NostrRequest(method: kRpcGetOfferDetails, params: {'offer_id': offerId}),
      coordinator,
      relays: session.coordinatorRelays,
    );
    if (response.error != null) {
      throw StateError(response.error!['message']?.toString() ?? 'RPC failed.');
    }
    final result = response.result;
    if (result == null || result.isEmpty) {
      throw StateError(
        'The coordinator has no local record for offer $offerId. '
        'The public relay event may be stale or belong to a different '
        'coordinator database.',
      );
    }
    final historyRaw = result['state_history'];
    final backend = result['payment_backend'];
    final amounts = result['decision_amounts'];
    return CoordinatorDisputeCase(
      // Older coordinator DB rows may predate coordinator_pubkey. The signed
      // RPC destination is authoritative and must bind dispute DMs to the
      // same offer coordinate used by participants.
      offer: Offer.fromJson({...result, 'coordinator_pubkey': coordinator}),
      stateHistory: historyRaw is List
          ? historyRaw
                .whereType<Map>()
                .map((entry) => Map<String, dynamic>.from(entry))
                .toList(growable: false)
          : const [],
      isFinal: result['is_final'] == true,
      makerRefundInvoiceReady: result['maker_refund_invoice_ready'] == true,
      paymentBackendType: backend is Map
          ? backend['type']?.toString() ?? 'unknown'
          : 'unknown',
      paymentBackendAvailable: backend is Map && backend['available'] == true,
      takerBond: TakerBondInfo.tryParse(result['taker_bond']),
      canRuleNoFault: result['no_fault_ruling'] == true,
      canMarkRefunded: result['manual_refund'] == true,
      paymentDiagnostics: result['payment_diagnostics'] is Map
          ? Map<String, dynamic>.from(result['payment_diagnostics'] as Map)
          : const {},
      makerRefundSats: amounts is Map
          ? (amounts['maker_refund_sats'] as num?)?.toInt() ?? 0
          : 0,
      takerPayoutSats: amounts is Map
          ? (amounts['taker_payout_sats'] as num?)?.toInt() ?? 0
          : 0,
    );
  }

  Future<void> ruleForMaker(CoordinatorDisputeCase dispute) async {
    _requireOpen(dispute);
    await _decision(dispute.offer.id, 'resolve_dispute_refund_maker');
  }

  /// Refunds the maker like [ruleForMaker], but gives the taker's deposit back,
  /// and the dispute does not count against the taker later.
  Future<void> ruleNoFault(CoordinatorDisputeCase dispute) async {
    _requireOpen(dispute);
    await _decision(dispute.offer.id, 'resolve_dispute_no_fault');
  }

  /// Ends a dispute whose maker the operator already paid from another wallet.
  /// The coordinator refuses if it may still pay the refund itself.
  Future<void> markMakerRefunded(
    CoordinatorDisputeCase dispute, {
    String note = '',
  }) => _operatorRpc(kRpcMarkMakerRefunded, {
    'offer_id': dispute.offer.id,
    if (note.isNotEmpty) 'note': note,
  });

  /// False when the message could not be delivered.
  Future<bool> notifyMakerRefunded(
    CoordinatorDisputeCase dispute,
  ) => _sendToParticipant(
    dispute.offer,
    dispute.offer.makerPubkey,
    'The coordinator refunded you ${dispute.makerRefundSats} sats for offer '
    '${dispute.offer.id} directly. You no longer need to submit a refund '
    'invoice.',
  );

  /// Open deposit reviews, oldest first; [total] may exceed the list. Empty for
  /// a coordinator from before deposits.
  Future<({List<BondReview> reviews, int total})> listBondReviews() async {
    final Map<String, dynamic> result;
    try {
      result = await _operatorRpc(kRpcListBondReviews, const {});
    } catch (error) {
      if (error.toString().toLowerCase().contains('unknown method')) {
        return (reviews: const <BondReview>[], total: 0);
      }
      rethrow;
    }
    final raw = result['reviews'];
    final reviews = [
      if (raw is List)
        for (final entry in raw.whereType<Map>())
          ?BondReview.tryParse(
            Map<String, dynamic>.from(entry),
            session.expectedCoordinatorPubkey!,
          ),
    ];
    return (
      reviews: reviews,
      total: (result['total'] as num?)?.toInt() ?? reviews.length,
    );
  }

  /// Null for a coordinator from before deposits.
  Future<BondSettings?> fetchBondSettings() async {
    try {
      return BondSettings.fromJson(
        await _operatorRpc(kRpcGetBondSettings, const {}),
      );
    } catch (error) {
      if (error.toString().toLowerCase().contains('unknown method')) {
        return null;
      }
      rethrow;
    }
  }

  /// [percent] is null to go back to the coordinator's default. Fails when
  /// someone else changed it since [seen] was loaded.
  Future<BondSettings> setBondPercent(
    BondSettings seen,
    double? percent,
  ) async => BondSettings.fromJson(
    await _operatorRpc(kRpcSetBondPercent, {
      'percent': percent,
      'revision': seen.revision,
    }),
  );

  Future<void> resolveBondReview(
    BondReview review, {
    required bool returnBond,
  }) => _operatorRpc(kRpcResolveBondReview, {
    'payment_hash': review.bond.paymentHash,
    'decision': returnBond ? 'return' : 'keep',
  });

  /// Tells the taker about a ruling that is already in effect. False when the
  /// message could not be delivered.
  Future<bool> notifyBondReview(
    BondReview review, {
    required bool returnBond,
  }) async {
    final app = paymentSystemForOffer(review.offer).brandName;
    return _sendToParticipant(
      review.offer,
      review.takerPubkey,
      returnBond
          ? 'Your bond of ${review.bond.amountSats} sats for offer ${review.offer.id} '
                'is returned. $app collects it for you; open the app to receive it.'
          : 'Your bond of ${review.bond.amountSats} sats for offer ${review.offer.id} '
                'was reviewed and stays with the coordinator.',
    );
  }

  Future<String> retryPayment(CoordinatorDisputeCase item) async {
    final coordinator = session.expectedCoordinatorPubkey;
    final rpc = session.rpc;
    if (coordinator == null || rpc == null) {
      throw StateError('Coordinator signer is not authenticated.');
    }
    final response = await rpc.send(
      NostrRequest(
        method: kRpcRetryCoordinatorPayment,
        params: {
          'offer_id': item.offer.id,
          'expected_state': item.offer.statusRaw,
        },
      ),
      coordinator,
      relays: session.coordinatorRelays,
    );
    if (response.error != null) {
      throw StateError(
        response.error!['message']?.toString() ?? 'Payment check failed.',
      );
    }
    return response.result?['message']?.toString() ??
        'Payment check requested. Refresh for the result.';
  }

  Future<void> ruleForTaker(CoordinatorDisputeCase dispute) =>
      _ruleForTaker(dispute);

  Future<void> _ruleForTaker(CoordinatorDisputeCase dispute) async {
    _requireOpen(dispute);
    await _decision(dispute.offer.id, 'resolve_dispute_pay_taker');
  }

  void _requireOpen(CoordinatorDisputeCase dispute) {
    if (dispute.offer.statusRaw != OfferStatus.dispute.name) {
      throw StateError(
        'This case is already resolved or changed state. Refresh before acting.',
      );
    }
  }

  Future<void> _decision(String offerId, String method) =>
      _operatorRpc(method, {'offer_id': offerId});

  Future<Map<String, dynamic>> _operatorRpc(
    String method,
    Map<String, dynamic> params,
  ) async {
    final coordinator = session.expectedCoordinatorPubkey;
    final rpc = session.rpc;
    if (coordinator == null || rpc == null) {
      throw StateError('Coordinator signer is not authenticated.');
    }
    final response = await rpc.send(
      NostrRequest(method: method, params: params),
      coordinator,
      relays: session.coordinatorRelays,
    );
    if (response.error != null) {
      throw StateError(response.error!['message']?.toString() ?? 'RPC failed.');
    }
    return response.result ?? const {};
  }

  Future<bool> _sendToParticipant(
    Offer offer,
    String participantPubkey,
    String content,
  ) async {
    try {
      final participantRelays = await session.loadUserRelayUrls(
        participantPubkey,
      );
      await communication.sendText(
        offer: offer,
        myPubkey: offer.coordinatorPubkey,
        participantPubkey: participantPubkey,
        content: content,
        recipientDmRelayDiscoveryRelays: session.dmRelayDiscoveryRelays,
        legacyRendezvousRelays: {
          ...session.dmRelayDiscoveryRelays,
          ...participantRelays,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Announces an already-committed ruling in both private participant lanes.
  /// Delivery errors are returned per lane and never reinterpret a successful
  /// financial transition as a failed decision.
  Future<RulingChatNotificationResult> notifyRuling(
    CoordinatorDisputeCase dispute, {
    required bool makerWins,
    bool noFault = false,
  }) async {
    final offer = dispute.offer;
    final coordinator = session.expectedCoordinatorPubkey;
    final taker = offer.takerPubkey;
    if (coordinator == null || taker == null || taker.isEmpty) {
      return const RulingChatNotificationResult(
        failedParticipants: ['maker', 'taker'],
      );
    }
    final messages = rulingChatMessages(
      dispute,
      makerWins: makerWins,
      noFault: noFault,
    );

    Future<String?> sendTo(String label, String pubkey, String text) async =>
        await _sendToParticipant(offer, pubkey, text) ? null : label;

    final failures = (await Future.wait([
      sendTo('maker', offer.makerPubkey, messages.maker),
      sendTo('taker', taker, messages.taker),
    ])).whereType<String>().toList(growable: false);
    return RulingChatNotificationResult(failedParticipants: failures);
  }
}
