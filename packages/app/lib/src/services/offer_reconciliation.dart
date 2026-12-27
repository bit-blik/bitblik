import 'package:bitblik_core/core.dart';
import 'package:collection/collection.dart';

/// Compare persisted content, not object identity or status alone.
bool sameOfferSnapshot(Offer? a, Offer? b) =>
    identical(a, b) ||
    (a != null &&
        b != null &&
        const DeepCollectionEquality().equals(a.toJson(), b.toJson()));

/// Flow states of a contested trade, up to the maker refund being paid out.
const disputeFlowStates = {
  'conflict',
  'securingDispute',
  'dispute',
  'refundingMaker',
  'payingMaker',
};

/// Taker states in which the maker cannot have seen a code yet, so losing the
/// reservation leaves nothing to claim.
const _beforeCodeWasShared = {
  OfferStatus.reserved,
  OfferStatus.blikReceived,
  OfferStatus.expiredBlik,
};

/// Whether [local] is only a reservation that [userPubkey] held as the taker
/// before sharing a code. Any other row is trade history worth keeping.
bool isDisposableReservation(Offer local, String? userPubkey) =>
    local.takerPubkey == userPubkey &&
    local.makerPubkey != userPubkey &&
    _beforeCodeWasShared.contains(local.status);

/// Resolve a coordinator snapshot without erasing evidence of a taker's trade.
/// Null/foreign snapshots are inconclusive. Only a confirmed relist before the
/// maker had the code can remove a taker's local reservation.
Offer? reconcileOfferSnapshot(Offer local, Offer? remote, String? userPubkey) {
  if (remote == null || userPubkey == null || userPubkey.isEmpty) return local;
  final sameOffer =
      local.coordinatorPubkey == remote.coordinatorPubkey &&
      (local.id == remote.id ||
          (local.holdInvoicePaymentHash?.isNotEmpty == true &&
              local.holdInvoicePaymentHash == remote.holdInvoicePaymentHash));
  if (!sameOffer) return local;

  final takerOnly =
      local.takerPubkey == userPubkey && local.makerPubkey != userPubkey;
  final participates =
      remote.takerPubkey == userPubkey || remote.makerPubkey == userPubkey;
  if (takerOnly && (!participates || remote.status == OfferStatus.funded)) {
    if (!isDisposableReservation(local, userPubkey)) return local;
    // Loss of ownership in another state is not proof of a harmless relist.
    return remote.status == OfferStatus.funded && !participates ? null : local;
  }
  // Participant RPCs omit the taker's code/invoice. Keep locally-held evidence
  // for the same taker, and keep the client-only wallet selection.
  final keepLocalPayout =
      takerOnly && remote.takerInvoice == null && remote.takerOffer == null;
  final resolved = remote.copyWith(
    paymentWalletId: local.paymentWalletId,
    disputeAt: remote.disputeAt ?? local.disputeAt,
    blikCode: takerOnly ? remote.blikCode ?? local.blikCode : remote.blikCode,
    takerInvoice: keepLocalPayout ? local.takerInvoice : remote.takerInvoice,
    takerOffer: keepLocalPayout ? local.takerOffer : remote.takerOffer,
  );
  return sameOfferSnapshot(local, resolved) ? local : resolved;
}
