# Bitblik coordinator

## External Requirements

For running a bitblik coordinator you will need a Lightning node.

Dispute communication, evidence/Blossom configuration, console operation, and
the adjudication runbook are documented in
[`docs/dispute-operations.md`](../../docs/dispute-operations.md). By default,
encrypted picture evidence uses an existing coordinator kind-10063 Blossom
list when available. If none exists, `BLOSSOM_SERVERS` is published as a
fallback, or nostr.download and blossom.jumble.social when that setting is empty. An existing
kind-10063 list always takes precedence over environment configuration.
Supported payment backends are NWC, ldk-server, and LND. When several are
configured, coordinator tries them in that order and falls through when a
backend cannot connect.

## Payment-safety upgrades and recovery

Stop all coordinator workers before upgrading to revision-fenced payment
execution. Startup adds `offers.state_revision` and the payment-attempt
`revision` and `offer_state_revision` columns without deleting existing records.
Do not run older workers alongside the upgraded version: older code does not
honor these guards.

Submitted, pending and unknown attempts keep funds reserved. A timeout, missing
lookup record or unreachable wallet never authorizes a replacement. Keep the
original wallet available for reconciliation; do not delete/reset attempts or
switch wallets to force a retry. A definitive BOLT11 failure requires a fresh
invoice with a new payment hash. BOLT12 retries use a new attempt identity only
after the flow advances to a new payment attempt.

Before upgrading from a version without an attempt ledger, reconcile historical
failed/in-flight payouts with the original wallet. The ledger cannot reconstruct
previously overwritten invoices or payments made outside its records.

Database regression tests use a disposable local PostgreSQL database named
`payment_safety_test`, with `PAYMENT_SAFETY_DB_TEST=1`, `DB_HOST=127.0.0.1`,
the corresponding `DB_PORT`, `DB_USER` and `DB_PASSWORD`, and empty
`SIMPLEX_CHAT_EXEC`, `SIGNAL_CLI_EXEC`, `TELEGRAM_BOT_TOKEN` and `MATRIX_USER`.
Run `dart test test_integration/payment_safety_test.dart` from this package.
These tests use synthetic wallet responses and never send Lightning payments.

## Setup

### 1. Copy docker-compose.example.yml to docker-compose.yml

### 2. Generate a new nostr keypair for the coordinator.

You can use any number of local tools for that, for example: :
- install `go install https://github.com/fiatjaf/nak`
- ```nak encode nsec `nak key generate` ```

Then copy the nsec to the `NOSTR_PRIVATE_KEY` field in the `docker-compose.yml`

### 3. Setup connection to your Lightning node

Choose one or configure several for fallback:
####  LND

Copy your `admin.macaroon` and `tls.cert` files from your LND.

#### NWC

generate a new NWC connection with supported permission `make_hold_invoice` and paste it to the `NWC_URI` field in the `docker-compose.yml`

The wallet must give hold invoices a final CLTV delta of at least 144 blocks, by
default or through `min_cltv_expiry_delta`. Offers are refused otherwise.

#### ldk-server

Copy `tls.crt` from the ldk-server data/configuration directory and copy its
64-character lowercase API-key text. Configure:

```yaml
environment:
  LDK_SERVER_HOST: ldk-server
  LDK_SERVER_PORT: 3536
  LDK_SERVER_CERT_PATH: /app/ldk-server-tls.crt
  LDK_SERVER_API_KEY: <64-character-lowercase-api-key>
volumes:
  - ./ldk-server-tls.crt:/app/ldk-server-tls.crt:ro
```

`LDK_SERVER_HOST` must match a DNS name or IP address in certificate SAN. With
Docker networking, use service DNS name only when certificate includes it.
Keep coordinator and ldk-server clocks synchronized: signed requests permit
only 60 seconds of clock skew at pinned API revision.

ldk-server claimable events have a major availability limitation. They use a
bounded live broadcast stream without replay. ldk-server also silently skips
events when its subscriber falls behind. If coordinator is stopped,
disconnected, or lagged when `PaymentClaimable` occurs, it cannot distinguish
funded hold invoice from unpaid invoice through `GetPaymentDetails`; both are
`PENDING`. Coordinator conservatively reports `OPEN`, so funded offer may never
be published and incoming HTLC eventually times out. Monitor stream
disconnect/reconnect logs and keep connection stable.

Only coordinator should settle or cancel its ldk-server hold invoices. Local
operations are serialized, but pinned server API provides no atomic guard
against another process settling while coordinator cancels.

Run opt-in integration coverage against two funded, connected regtest/signet
ldk-server nodes:

```bash
LDK_SERVER_INTEGRATION=1 \
LDK_SERVER_INTEGRATION_RECEIVER_HOST=receiver.example \
LDK_SERVER_INTEGRATION_RECEIVER_PORT=3536 \
LDK_SERVER_INTEGRATION_RECEIVER_CERT_PATH=/path/to/receiver/tls.crt \
LDK_SERVER_INTEGRATION_RECEIVER_API_KEY=<receiver-api-key> \
LDK_SERVER_INTEGRATION_PAYER_HOST=payer.example \
LDK_SERVER_INTEGRATION_PAYER_PORT=3536 \
LDK_SERVER_INTEGRATION_PAYER_CERT_PATH=/path/to/payer/tls.crt \
LDK_SERVER_INTEGRATION_PAYER_API_KEY=<payer-api-key> \
dart test test/ldk_server_integration_test.dart
```

Test pays 1000 sats plus routing fee allowance from payer. Nodes must share
network and have route/liquidity between them. To exercise accepted event-loss
limitation manually, disconnect coordinator after invoice creation and before
payment reaches receiver; reconnect and verify `lookupInvoice` reports `OPEN`
for server-side `PENDING`, never `ACCEPTED`.

When metrics exporter is enabled, monitor
`bitblik_ldk_server_event_stream_connected`,
`bitblik_ldk_server_event_stream_disconnects_total`,
`bitblik_ldk_server_event_stream_reconnects_total`, and
`bitblik_ldk_server_last_event_timestamp_seconds`. Stream health cannot detect
events silently dropped by ldk-server's bounded broadcast channel.

Vendored gRPC definitions come from ldk-server revision recorded in
`protos/ldk_server/REVISION`. Regenerate committed Dart bindings with
`tool/generate_ldk_server_protos.sh`; script is tested with libprotoc 3.21.12
and Dart `protoc_plugin` 22.0.1.

### 4. Setup notifications (optional)

TODO

#### Simplex  

- install simplex-chat client in the server
- create a new group
  - TODO
- set the group name 'Bitblik offers' into `SIMPLEX_GROUP`
- make sure `SIMPLEX_CHAT_EXEC: ./simplex-chat` is added also

#### Matrix

#### Signal

How to find out signal group id:
`./signal-cli -u +XXXXXXXX sendSyncRequest`
`./signal-cli listGroups`

#### Telegram

How to find out telegram bot token & chat id:
- create bot with @BotFather
- add the bot to the group and make it admin
- send a message to your group to see the chat id in the response
- get chat id with https://api.telegram.org/bot<your-bot-token>/getUpdates
- configure `TELEGRAM_CHAT_ID` with either a single destination or a comma-separated list to send to multiple groups/channels at once

For the local central notification bot, set `TEST_TELEGRAM_BOT_TOKEN` and
`TEST_TELEGRAM_GROUP_ID` in `packages/coordinator/.env`, then run:

```bash
docker compose --profile telegram-bot up -d --build telegram-bot
```

The container uses `PAYMENT_SYSTEM` from the same `.env`; its mute-list project
identity is resolved from `bitblik_core` for that payment system.

### 5. Maker premium and discount (optional)

Makers can price an offer above or below the market rate within a range you
set, in percent:

- `MAX_PREMIUM` (default `0`): highest premium. A premium locks fewer sats for
  the same fiat amount, so the taker pays above market.
- `MIN_PREMIUM` (default `0`): lowest premium. A negative value allows a
  discount: the maker locks more sats for the same fiat amount, so the taker
  receives more sats than at the market rate.

With both unset, makers can only offer market price. For example,
`MIN_PREMIUM: -3` and `MAX_PREMIUM: 3` allow anything from a 3% discount to a
3% premium. Requests outside the range are clamped, not rejected. Values must
be between -100 and 100 (exclusive) and `MIN_PREMIUM` must not exceed
`MAX_PREMIUM`; otherwise the coordinator logs a warning and uses `0` for the
invalid bound. A discount deeper than 20% is never allowed: a lower
`MIN_PREMIUM` is raised to `-20` with a warning, and apps apply the same cap to
what a coordinator advertises. Both limits are advertised in the coordinator
info as `min_premium_percent` (only when not `0`) and `max_premium_percent`.
The maker fee is always charged on the market value. `MIN_AMOUNT_SATS` is
checked against the market value; `MAX_AMOUNT_SATS` is checked against both
the market value and the discounted amount, so a discount can never put more
than `MAX_AMOUNT_SATS` into the hold invoice.

### 6. Taker deposits

Reserving an offer is free, and so is a new Nostr key, so anyone could keep
offers blocked. Takers therefore lock a deposit in a hold invoice before their
reservation counts. Takers with a good track record on this coordinator do not
need one.

You decide what a good track record is, with three settings:
`TAKER_BOND_TRUST_TRADES` (completed trades), `TAKER_BOND_TRUST_MAKERS` (with how
many different makers) and `TAKER_BOND_TRUST_DAYS` (in how many days). They have
no default, and unless all three are set, **every taker needs a deposit**. Choose
your own values and do not publish them: a script could aim for exactly those.

`TAKER_BOND_PERCENT` sets the deposit in percent of the offer amount. It
defaults to `5`; `0` turns deposits off. The operator can change it at any time
in the coordinator console of the app, under **Taker deposit**. That applies
without a restart, is announced to apps in the coordinator info, and from then
on overrides `TAKER_BOND_PERCENT` until the operator picks "Use default". It is
stored in the `coordinator_settings` table.

| What happens | Deposit |
| --- | --- |
| Not paid within 3 minutes, or another taker was first | returned |
| Trade completed | returned |
| Taker sent a code, but the maker did not fetch it in time | returned |
| The maker's hold invoice was about to expire first | returned |
| Taker cancels, or does not send or pay the code in time | kept |
| TWINT: taker reports a payment, maker does not answer | becomes a dispute |
| Trade goes to dispute | collected at once, so it cannot expire |
| Dispute won by the taker | paid back; the app claims it |
| Dispute won by the maker | kept |
| Dispute ruled "no fault" | paid back, and the maker is refunded |

An unpaid deposit does not block the offer: the first taker to pay gets it. The
unpaid invoices of all others are canceled at once, a payment already on its way
is returned, and their apps say that someone else was faster. A taker can have only one unfinished reservation at a time, with or without a
deposit. The number of new deposit invoices per minute is limited, to protect
the wallet.

**Reviews.** A taker who sent a code that was rejected, or was shown a code that
did not work, can lose the deposit through no fault of their own. Within 24 hours
they can ask you once to review it. The offer and the maker are not affected: the
offer is back on the list at once. The coordinator console lists open reviews
with the taker's explanation, the maker's remark, the history and a chat.
Return or keep the deposit within 7 days; after that it stays kept.

**Before you upgrade:** apps from before this feature cannot pay a deposit. A
taker who needs a deposit sees "Please update the app. You now need a 5%
deposit." and cannot reserve. Takers who can skip it are not affected. Set
`TAKER_BOND_PERCENT=0`, or the console setting, until updated apps are available
to your users. The Lightning wallet must support hold invoices with a CLTV delta
of at least 144 blocks, as for maker payments.

Amounts and states are in the `taker_bonds` table. If you change the wallet
backend, first let open deposits finish: they can only be returned or collected
by the wallet that issued them.

## Memory Profiling

### Runtime snapshots

Set:

- `MEMORY_PROFILING=true`
- `MEMORY_PROFILING_INTERVAL_SECONDS=30`

The coordinator will emit periodic `MEMORY_SNAPSHOT {json}` log lines with:

- process RSS and `/proc` memory fields
- coordinator in-memory structure counts
- flow-owned timer counts
- Nostr relay / subscription / request counters

### Profiling container

For a VM-service-enabled container, build from the repo root:

```bash
docker build -f packages/coordinator/Dockerfile.profile -t coordinator-profile .
```

This exposes:

- `8080` for the app
- `8181` for Dart VM service / DevTools

### get_info benchmark

The benchmark tool supports two modes:

1. Direct coordinator call path:

```bash
dart run tool/get_info_memory_bench.dart --mode=direct --requests=10000 --report-every=500
```

2. Full Nostr RPC path:

```bash
dart run tool/get_info_memory_bench.dart \
  --mode=nostr \
  --coordinator-pubkey=<hex-pubkey> \
  --relays=wss://relay1,wss://relay2 \
  --requests=10000 \
  --report-every=500 \
  --rate=10
```

The tool prints JSON samples with iteration count, elapsed time, and its own RSS.

### One-command run

If the coordinator is already running, you can collect both benchmark modes and
the coordinator snapshots into one timestamped directory with:

```bash
bash tool/run_memory_profile.sh \
  --coordinator-pubkey=<hex-pubkey> \
  --relays=wss://relay1,wss://relay2 \
  --container=coordinator
```

This writes:

- `direct.jsonl`
- `nostr.jsonl`
- `docker_stats.jsonl`
- `coordinator.log`
- `memory_snapshots.log`
- `docker_inspect.json`
- `run_config.json`
