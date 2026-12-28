## [0.12.0] - 2026-12-26

- feat: takers without a good track record lock a bond (a refundable security deposit), so that scripts can't block offers (only for coordinators that ask for it)
- feat: pay the bond automatically from a connected wallet when reserving
- feat: see what became of each bond in my offers, and ask the coordinator to review a kept one
- feat: discount option for makers (negative premium, only for supported coordinators)
- feat: offers can accept several SK banks, the first taker from any of them gets the offer
- feat: makers can add a note for the coordinator when reporting that a code didn't work (only for coordinators that ask for bonds)
- feat: coordinator console: bond reviews, no-fault dispute ruling and bond percentage setting
- fix: private messages older than about a day sometimes missing in the dispute chat
- fix: disputes disappearing from the app when the coordinator didn't answer or no longer returned the offer
- fix: continue any unfinished offer from my offers, so that a maker can always reach the refund invoice form after a dispute ruling
- fix: missed dispute rulings are fetched when an offer is continued
- fix: FAQ now says that a maker wins only if the coordinator rules so, and that the refund invoice has no deadline
- fix: offer creation blocked by small exchange rate changes
- fix: offer creation blocked by an earlier attempt that the coordinator never answered
- fix: use the default wallet for receiving, also when another wallet supports bolt12
- fix: veks.li download buttons pointing at the BitBlik builds
- fix: remove relay.damus.io from the default relays
- build: iOS app now requires iOS 15.5
- coordinator: fix trades getting stuck when the hold invoice runs out before the maker confirms
- coordinator: fix taker payouts getting stuck when the taker's invoice expired (LND and NWC)
- coordinator: stop asking the wallet forever about invoices it never created
- coordinator: recovery returns the newest unfinished offer, so that a later completed trade can't hide a dispute
- coordinator: reservation time configurable with RESERVATION_SECONDS
- build: web app as multi-arch docker image and Umbrel app
- build: iOS builds on GitHub Actions, Flutter 3.50.1, ObjectBox 6 and newer NDK

## [0.11.4] - 2026-10-09
- fix: stale coordinator info (fees) in browsers with outdated saved data

## [0.11.3] - 2026-10-09
- feat: brand the Slovak flavor as veks.li
- fix: coordinator info (fees, limits) refreshing after coordinator changes
- fix: show NWC wallet errors

## [0.11.2] - 2026-09-28
- fix: background service battery usage (even less)
- fix: offer details sometimes not loading offer
- fix: finished offers sometimes not loading

## [0.11.1] - 2026-09-25
- fix: background service battery usage

## [0.11.0] - 2026-09-21

- feat: dispute chat with coordinator
- feat: bolt12 wallet payout (only for supported coordinators)
- feat: new release version update information from nip-82 event (zapstore)
- feat: self update to newest version from the app (android only)
- feat: TWINT codes for in shop category support + import from image
- fix: cashu backup/restore to/from file + restore from mint with seed
- feat: dark theme
- feat: refund maker with invoice entered in app when dispute ruled against taker
- fix: preserve wallet state when generating or restoring a Neko

## [0.10.1] - 2026-08-22

- feat: add new SK Prima bank
- fix: SK VÚB code validity is 10 minutes, not 3

## [0.10.0] - 2026-08-11

- feat: support Slovakian payment system ATM for 3 banks (Tatra, SLSP, VUB)
- feat: add SK translation
- feat: support NFC reading on LNURL lightning addresses and adding wallet
- fix: providing a new invoice for paying out the taker doesn't get stored
- fix: keep taker charged actions visible on small screens and warn before abandoning a potentially charged code
- feat: support TWINT Swiss payment system
- feat: add DE &amp; FR language translations

## [0.8.3] - 2026-06-22

- feat: discover coordinators onboarding

## [0.8.2]  - 2026-06-19

- fix: make code input flexible to amount of digits
- fix: add mbway instructions for using the code

## [0.8.1]  - 2026-06-18

- fix: extract code with digits amount from pasted text
- fix: remove 10EUR bank note denomination

## [0.8.0] - 2026-06-18

- feat: choice of payment system per country
- feat: support MB WAY for Portugal with 10 digit codes for ATMs
- feat: portuguese translation
- feat: wallets now can send/receive
- fix: notification links are now coordinator specific
- fix: cashu wallet state backup/restore + seed phrase backup
- fix: new expiredBlik timer to auto cancel reservation back to funded
- fix: improve finished offers stats by doing it client-side

## [0.7.0] - 2026-06-04

- feat: premium % option for makers
- feat: nip-65 for dynamic coordinator relay discovery
- feat: use kind 0 metadata for coordinator photo/name
- feat: automatic coordinator selection based on reliability or price
- feat: offer creation preferences for setting defaults
- feat: display preference for currency unit (sats or ₿)
- feat: coordinator details screen

## [0.6.0] - 2026-06-01

- feat: new category field: shop/atm/online
- feat: local notifications for change of status
- feat: optional background service monitoring new offers
- feat: my offers list
- feat: coordinator list sorted by most used (locally &amp; globally)
- feat: choose wallet for paying if default has no balance/budget
- feat: choose wallet for generating new invoice if taker payment failed
- feat: finished orders filter by coordinator
- fix: BLIK code split into 2 lines on small screens
- fix: ios keyboard during takerPaymentFailed doesn't hide on un-focus

## [0.5.1] - 2026-04-02

- fix: wallet initialization
- fix: NWC cached permissions to improve UX
- feat: Alby Go NWC connect available on iOS

## [0.5.0] - 2026-04-01

- multiple wallets support
- cashu wallet
- taker receive to any wallet that supports it, like NWC or cashu, not just LNURL
- better privacy since lnurl is no longer sent to the coordinator, just the invoice

## [0.4.6] - 2026-01-24

- fix: numeric keyboard not hiding on un-focus
- fix: apple app links support

## [0.4.5] - 2025-12-15

- add relay connection indicator in app bar 
- improve relay connection handling
- connect wallet popup with Alby Go 1-click connection
- NWC connection QR scanner screen

## [0.4.4] - 2025-12-13

### Fixed

- fix reconnect to relays when app goes to background

## [0.4.3]

- 🇮🇹 italian translation
- improve FAQ
- don't check coordinator health immediately, assume healthy

## [0.4.0]

- initial NWC wallet support
- fix offer's list state update bug

## [0.3.0]

- use nostr relays &amp; websockets for client/coordinator communication
- backup/restore private keys
- multi coordinators
- Telegram &amp; Signal notifications support
- new design/graphics UI/UX

