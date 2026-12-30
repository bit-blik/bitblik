## [0.14.5] - 2026-12-30

- feat: disputes ruled for the maker can be marked as refunded manually, for when you paid the maker from another wallet. The coordinator refuses if one of its own refund payments may still go through. Needs an app version with the button in the coordinator console

## [0.14.4] - 2026-12-29

- fix: the coordinator's routing fee limit is now also sent to NWC wallets when paying normal (BOLT11) invoices: payouts, refunds and bonds. Before, only the wallet's own limit applied. This needs a wallet that supports `max_fee` on `pay_invoice` ([proposed for NIP-47](https://github.com/nostr-protocol/nips/pull/2444)); with other wallets nothing changes, and the log warns when one pays more than the limit
- change: with such a wallet, a payout fails when every route costs more than the limit, and the taker can send a new invoice right away

## [0.14.3] - 2026-12-29

- fix: offers no longer stay in `payingTaker` forever when a BOLT12 payout takes longer than a minute, for example because the taker's wallet is offline. With some NWC wallets, the coordinator never found out whether such a payout had failed or succeeded. Offers that are already stuck continue by themselves after the update

## [0.14.2] - 2026-12-29

- fix: relays in `NWC_URI` that can't be reached at startup are no longer used until the next restart either. 0.14.1 left them out only for the coordinator's own connection, so the wallet connection kept filling the log with errors
- fix: bond invoices expire after 4 minutes. Before, a canceled bond that nobody paid could log an error every minute for an hour with wallets that can't cancel an unpaid invoice before it expires
- change: while the wallet hasn't confirmed that a bond is canceled, the log shows a short info line instead of an error

## [0.14.1] - 2026-12-29

- fix: relays that can't be reached at startup, for example because they block the server's IP address, are logged once and not used until the next restart. Before, the coordinator tried them again every minute and filled the log with errors
- change: startup takes about 20 seconds longer when a relay doesn't answer

## [0.14.0] - 2026-12-26

Before you upgrade:
- Takers without a good track record now need a bond, 5% by default, and older apps can't pay one. Set `TAKER_BOND_PERCENT=0` until your users have an updated app.
- Set `TAKER_BOND_TRUST_TRADES`, `TAKER_BOND_TRUST_MAKERS` and `TAKER_BOND_TRUST_DAYS` to your own values and keep them private. Unless all three are set, every taker needs a bond.
- The wallet must support hold invoices with a CLTV delta of at least 144 blocks.
- Stop the old coordinator completely before you start this version. Never run both on the same database.
- The coordinator now has its own releases. Docker image tags follow its version (`0.14.0`), no longer the app's; tags up to `0.10.1` are app versions.

Offers and takers
- feat: refundable bond for takers without a good track record, so that scripts can't block offers
- feat: a taker can have only one unfinished reservation at a time
- feat: discount for makers with `MIN_PREMIUM` (negative premium)
- feat: SK offers can accept several banks, the first taker from any of them gets the offer
- feat: TWINT codes for the in shop category
- feat: reject codes already used on the same offer, and limit how often a taker can retry after invalid codes
- feat: reservation time configurable with `RESERVATION_SECONDS`
- feat: "refunded maker" as its own final offer state
- fix: SK VÚB code validity is 10 minutes, not 3

Disputes and coordinator console
- feat: dispute chat with maker and taker, with encrypted picture evidence (`BLOSSOM_SERVERS`)
- feat: rule disputes from the coordinator console in the app, also as "no fault"
- feat: review kept bonds and change the bond percentage from the console, without a restart
- feat: retry a failed payout from the console
- feat: the maker enters the refund invoice in the app when a dispute is ruled in their favor
- fix: a restored app gets its newest unfinished offer back, so that a later completed trade can't hide a dispute
- feat: time for sending evidence configurable with `DISPUTE_EVIDENCE_PERIOD_SECONDS` (default 48 hours)
- change: a TWINT payment that the maker doesn't answer becomes a dispute when the taker has a bond

Wallets and payments
- feat: ldk-server as payment backend, including BOLT12 payouts
- fix: a hold invoice can no longer run out unnoticed during a trade
- fix: payouts are protected against being sent twice, also after a crash or restart
- fix: payouts stuck forever when the taker's invoice expired (LND and NWC)
- fix: NWC: tell an unpaid hold invoice from a paid one, so that offers don't get stuck or listed without funds
- fix: stop asking the wallet forever about invoices it never created
- fix: `TAKER_CHARGED_AUTO_CONFIRM_SECONDS` was announced to apps but not used in trades. Its default is now 30 minutes; MB WAY, SK and TWINT trades waited 1 hour before
- change: a trade that neither side finishes goes to dispute, or is canceled, after 30 minutes instead of 1 hour
- change: default of `PENDING_OFFER_TIMEOUT_SECONDS` is 2 hours with NWC (still 26 hours with other wallets)

Relays, notifications and dashboard
- feat: stacked charts in the dashboard
- fix: more reliable requests from apps when a relay connection drops
- fix: creating an offer again after a lost answer returns the same invoice
- fix: disputed offers and old offer events no longer show as available
- fix: outdated new-offer messages in Telegram are cleaned up also after errors and restarts
- fix: dashboard profit was wrong because fees were joined as text
- fix: dashboard survives database outages
- fix: lower memory use of relay connections
- change: remove relay.damus.io from the default relays

## [0.13.0] - 2026-08-28

- feat: BOLT12 payouts for takers (NWC wallets that support it)
