import 'package:bolt11_decoder/bolt11_decoder.dart';

/// Rules that keep the maker's hold invoice alive for as long as a trade needs
/// it. A wallet must give a held payment back at a fixed block height; if that
/// happens after the taker paid and before settlement, the taker can only be
/// paid from the coordinator's own funds.
///
/// LDK fails a held payment back 39 blocks before it expires (LND 12), so an
/// invoice with a final CLTV delta of 144 can be held for about 100 blocks.
/// LDK's default delta of 42 leaves three.
const int kMinHoldCltvDelta = 144;

/// Settle (or return) the hold once this few blocks are left. Wide enough for
/// a burst of blocks plus hours of wallet or coordinator downtime.
const int kHoldSecureMarginBlocks = 36;

/// Do not let a trade reach the point where the taker may pay with fewer
/// blocks than this left.
const int kHoldMinBlocksToStart = 60;

/// Age limits used when the wallet does not report a deadline. They are safe
/// only because every invoice is checked against [kMinHoldCltvDelta]: 6 hours
/// is about 36 blocks, of the roughly 100 available.
const Duration kHoldMaxAge = Duration(hours: 6);
const Duration kHoldMaxAgeToStart = Duration(hours: 3);

/// Final CLTV delta a BOLT11 [invoice] asks for (18 when it names none), or
/// null when it cannot be read.
int? holdInvoiceCltvDelta(String invoice) {
  try {
    for (final tag in Bolt11PaymentRequest(invoice).tags) {
      if (tag.type == 'min_final_cltv_expiry') return (tag.data as num).toInt();
    }
    return 18;
  } catch (_) {
    return null;
  }
}

/// Why a hold of this [age] must be settled or returned now, else null.
/// [blocksLeft] is null when the wallet reports no deadline.
String? holdMustBeSecured({required int? blocksLeft, required Duration age}) {
  if (blocksLeft != null) {
    return blocksLeft <= kHoldSecureMarginBlocks
        ? 'hold invoice has $blocksLeft blocks left'
        : null;
  }
  return age >= kHoldMaxAge
      ? 'hold invoice is ${age.inHours}h old and has no known deadline'
      : null;
}

/// Why a trade on this hold must not start now, else null.
String? holdTooShortToStart({required int? blocksLeft, required Duration age}) {
  if (blocksLeft != null) {
    return blocksLeft < kHoldMinBlocksToStart
        ? 'hold invoice has only $blocksLeft blocks left'
        : null;
  }
  return age >= kHoldMaxAgeToStart ? 'hold invoice is too old' : null;
}
