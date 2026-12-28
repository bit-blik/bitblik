import 'dart:async';

import 'package:ndk/ndk.dart';

import '../constants/relays.dart';

/// Whether [subscription] is ready to receive on at least one of [relays].
///
/// NDK has two request paths and each one exposes readiness differently, so
/// either signal counts:
/// * Legacy RelayManager path: the REQ id is in a connected relay's
///   `openRequestIds` (updated after transport.send, cleared on socket loss or
///   CLOSED). That path does not record EOSE for live subscriptions.
/// * Request pipeline (`useRequestPipeline: true`): it owns its own
///   connections and never updates `ndk.relays.globalState`, but it reports a
///   per-relay EOSE outcome for live subscriptions on the response.
bool subscriptionHasOpenTransport(
    Ndk ndk, NdkResponse subscription, Iterable<String> relays) {
  final targets = relays.map(normalizeRelayUrl).toSet();
  return _sentOnLegacyTransport(ndk, subscription.requestId, targets) ||
      _eoseOnTarget(subscription.relayOutcomes, targets);
}

bool _sentOnLegacyTransport(Ndk ndk, String requestId, Set<String> targets) =>
    ndk.relays.globalState.relays.values.any((relay) =>
        targets.contains(normalizeRelayUrl(relay.url)) &&
        relay.isConnected &&
        relay.stats.openRequestIds.contains(requestId));

/// An EOSE means the relay received and registered the REQ. Note the outcome
/// does not revert after a later disconnect, so for a long-lived subscription
/// it is a weaker health signal than it is a first-send barrier.
bool _eoseOnTarget(
        Map<String, RelayRequestOutcome> outcomes, Set<String> targets) =>
    outcomes.entries.any((entry) =>
        entry.value.status == RelayRequestStatus.eose &&
        targets.contains(normalizeRelayUrl(entry.key)));

/// Wait until [subscription] is ready on a target relay before publishing a
/// request whose reply it must not miss.
///
/// On the legacy path this is a local send barrier (the REQ went out on a
/// connected target transport), not proof of remote AUTH/REQ acceptance. On
/// the pipeline path it is the relay's EOSE, which is.
Future<void> awaitSubscriptionSent(
  Ndk ndk,
  NdkResponse subscription,
  Iterable<String> relays,
  Duration timeout,
) async {
  final targets = relays.map(normalizeRelayUrl).toSet();
  final clock = Stopwatch()..start();
  while (true) {
    if (subscriptionHasOpenTransport(ndk, subscription, targets)) return;
    final remaining = timeout - clock.elapsed;
    if (remaining <= Duration.zero) {
      throw TimeoutException(
          'Response/request subscription was not sent on a target relay',
          timeout);
    }
    await Future<void>.delayed(remaining < const Duration(milliseconds: 20)
        ? remaining
        : const Duration(milliseconds: 20));
  }
}
