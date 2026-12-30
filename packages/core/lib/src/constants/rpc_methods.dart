/// RPC method names exchanged inside encrypted coordinator request/response
/// events (kinds [kKindCoordinatorRequest] / [kKindCoordinatorResponse]).
///
/// Top-level constants — import via `package:bitblik_core/core.dart` and
/// reference directly (e.g. `kRpcGetInfo`). Single source of truth for the
/// protocol vocabulary.

// Coordinator metadata
const String kRpcGetInfo = 'get_info';

// Offer lifecycle (maker)
const String kRpcInitiateOffer = 'initiate_offer';
const String kRpcCancelOffer = 'cancel_offer';
const String kRpcGetBlik = 'get_blik';
const String kRpcConfirmPayment = 'confirm_payment';
const String kRpcMarkBlikInvalid = 'mark_blik_invalid';
const String kRpcOpenDispute = 'open_dispute';
const String kRpcSubmitMakerRefundInvoice = 'submit_maker_refund_invoice';

// Offer lifecycle (taker)
const String kRpcReserveOffer = 'reserve_offer';
const String kRpcSubmitBlik = 'submit_blik';
const String kRpcCancelReservation = 'cancel_reservation';
const String kRpcUpdateTakerInvoice = 'update_taker_invoice';
const String kRpcRetryTakerPayment = 'retry_taker_payment';
const String kRpcRetryCoordinatorPayment = 'retry_coordinator_payment';

/// Operator refunded the maker outside the coordinator (coordinator only).
const String kRpcMarkMakerRefunded = 'mark_maker_refunded';
const String kRpcMarkBlikCharged = 'mark_blik_charged';
const String kRpcGetTakerBond = 'get_taker_bond';
/// Taker gives up on a deposit they have not paid yet.
const String kRpcCancelTakerBond = 'cancel_taker_bond';
const String kRpcClaimTakerBond = 'claim_taker_bond';

/// Taker's unsettled deposits, e.g. after reinstalling the app.
const String kRpcListTakerBonds = 'list_taker_bonds';

/// Taker asks the operator to look at a deposit that was kept.
const String kRpcRequestBondReview = 'request_bond_review';

// Taker deposit reviews (coordinator operator only)
const String kRpcListBondReviews = 'list_bond_reviews';
const String kRpcResolveBondReview = 'resolve_bond_review';

// Settings that apply without a restart (coordinator operator only)
const String kRpcGetBondSettings = 'get_bond_settings';
const String kRpcSetBondPercent = 'set_bond_percent';

// Queries
const String kRpcGetOfferDetails = 'get_offer_details';
const String kRpcGetOfferInitiation = 'get_offer_initiation';
const String kRpcListDisputes = 'list_disputes';

// DEPRECATED: clients now resolve a local-only offer (id == payment hash, no
// UUID yet) via `get_offer_details` with a `payment_hash` param. Coordinator
// handler kept for old clients.
const String kRpcGetMyActiveOffer = 'get_my_active_offer';
// DEPRECATED: clients now count finished offers from their own local DB
// instead of re-fetching from the coordinator. Only old clients still call it.
const String kRpcGetMyFinishedOffers = 'get_my_finished_offers';
// DEPRECATED: clients now compute successful-offer stats client-side from the
// coordinators' public `s=success` offer events (count + reserve/paid timings),
// so this no longer fans out an RPC. Coordinator handler kept for old clients.
const String kRpcGetSuccessfulOffersStats = 'get_successful_offers_stats';
