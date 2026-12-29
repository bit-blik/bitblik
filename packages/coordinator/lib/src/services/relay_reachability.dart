import 'dart:async';
import 'dart:io';

import 'package:ndk_core/shared/helpers/relay_helper.dart';

/// Remembers which relays this process could not connect to.
///
/// Each relay is checked once. Some relays drop all traffic from a server's
/// IP address, and trying them again for every event only costs time and fills
/// the log. Nothing is stored, so the next start gives every relay a new chance.
class RelayReachability {
  RelayReachability({
    Future<bool> Function(String url)? canConnect,
    this.attempts = 2,
    this.retryDelay = const Duration(seconds: 2),
  }) : _canConnect = canConnect ?? canOpenWebSocket;

  final Future<bool> Function(String url) _canConnect;
  final int attempts;
  final Duration retryDelay;

  /// Relays in use that need no further check.
  final Set<String> _settled = {};
  final Set<String> _unreachable = {};
  bool _anyReached = false;

  /// Relays to stay away from, in NDK's normalized form.
  Set<String> get unreachable => Set.unmodifiable(_unreachable);

  /// Checks the [relays] that have no result yet, all at the same time, and
  /// returns those that could not be reached.
  ///
  /// While no relay at all has been reached, the problem is most likely on our
  /// side. Failures are then returned but not remembered.
  Future<List<String>> check(Iterable<String> relays) async {
    final unchecked = relays
        .map(cleanRelayUrl)
        .nonNulls
        .where((url) => !_settled.contains(url) && !_unreachable.contains(url))
        .toSet();
    final failed = <String>[];
    await Future.wait(unchecked.map((url) async {
      if (await _connects(url)) {
        _settled.add(url);
        _anyReached = true;
      } else {
        failed.add(url);
      }
    }));
    if (_anyReached) _unreachable.addAll(failed);
    return failed;
  }

  /// [relays] without the unreachable ones, in the same order.
  List<String> usable(Iterable<String> relays) => relays
      .where((relay) => !_unreachable.contains(cleanRelayUrl(relay)))
      .toList(growable: false);

  /// Uses [relays] despite their failed check, and does not check them again.
  void readmit(Iterable<String> relays) {
    final urls = relays.map(cleanRelayUrl).nonNulls.toSet();
    _unreachable.removeAll(urls);
    _settled.addAll(urls);
  }

  /// Drops what is known about [relays], so that they are checked again.
  void forget(Iterable<String> relays) {
    final urls = relays.map(cleanRelayUrl).nonNulls.toSet();
    _unreachable.removeAll(urls);
    _settled.removeAll(urls);
  }

  Future<bool> _connects(String url) async {
    for (var attempt = 1; attempt <= attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      if (await _canConnect(url)) return true;
    }
    return false;
  }

  /// Whether a WebSocket to [url] opens within [timeout].
  static Future<bool> canOpenWebSocket(
    String url, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final socket =
          await WebSocket.connect(url, customClient: client).timeout(timeout);
      unawaited(socket.close().catchError((_) {}));
      return true;
    } catch (_) {
      // Also ends a connection attempt that is still running.
      client.close(force: true);
      return false;
    }
  }
}
