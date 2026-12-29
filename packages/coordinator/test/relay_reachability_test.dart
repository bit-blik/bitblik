import 'dart:io';

import 'package:bitblik_coordinator/src/services/relay_reachability.dart';
import 'package:test/test.dart';

void main() {
  const up = 'wss://up.example';
  const down = 'wss://down.example';
  late Map<String, int> tries;
  late Set<String> online;

  setUp(() {
    tries = {};
    online = {up};
  });

  RelayReachability create() => RelayReachability(
        retryDelay: Duration.zero,
        canConnect: (url) async {
          tries.update(url, (n) => n + 1, ifAbsent: () => 1);
          return online.contains(url);
        },
      );

  test('drops a relay that fails twice and does not try it again', () async {
    final relays = create();
    expect(await relays.check([up, down]), [down]);
    expect(relays.usable([down, up]), [up]);
    online.add(down);
    expect(await relays.check([up, down]), isEmpty);
    expect(relays.usable([down, up]), [up]);
    expect(tries, {up: 1, down: 2});
  });

  test('keeps a relay that connects on the second attempt', () async {
    var calls = 0;
    final relays = RelayReachability(
      retryDelay: Duration.zero,
      canConnect: (_) async => ++calls == 2,
    );
    expect(await relays.check([up]), isEmpty);
    expect(relays.usable([up]), [up]);
  });

  test('drops nothing while no relay is reachable, and checks again', () async {
    online.clear();
    final relays = create();
    expect(await relays.check([up, down]), unorderedEquals([up, down]));
    expect(relays.unreachable, isEmpty);
    online.add(up);
    await relays.check([up, down]);
    expect(relays.unreachable, {down});
  });

  test('checks relays that appear later', () async {
    final relays = create();
    await relays.check([up]);
    await relays.check([up, down]);
    expect(relays.usable([up, down]), [up]);
  });

  test('treats different spellings as one relay', () async {
    final relays = create();
    await relays.check([up, 'WSS://Down.example:443/', down]);
    expect(tries[down], 2);
    expect(relays.usable(['$down/']), isEmpty);
  });

  test('a readmitted relay stays in use after later checks', () async {
    final relays = create();
    await relays.check([up, down]);
    relays.readmit(['$down/']);
    await relays.check([up, down]);
    expect(tries[down], 2);
    expect(relays.usable([down]), [down]);
  });

  group('canOpenWebSocket', () {
    const timeout = Duration(milliseconds: 500);

    test('accepts a WebSocket server', () async {
      final server = await HttpServer.bind('127.0.0.1', 0);
      addTearDown(() => server.close(force: true));
      server.transform(WebSocketTransformer()).listen((s) => s.listen((_) {}));
      expect(
        await RelayReachability.canOpenWebSocket(
            'ws://127.0.0.1:${server.port}'),
        isTrue,
      );
    });

    test('gives up on a server that never answers', () async {
      final server = await ServerSocket.bind('127.0.0.1', 0);
      addTearDown(server.close);
      server.listen((socket) => socket.listen((_) {}, onError: (_) {}));
      expect(
        await RelayReachability.canOpenWebSocket(
            'ws://127.0.0.1:${server.port}',
            timeout: timeout),
        isFalse,
      );
    });

    test('rejects a refused connection', () async {
      final server = await ServerSocket.bind('127.0.0.1', 0);
      final port = server.port;
      await server.close();
      expect(
        await RelayReachability.canOpenWebSocket('ws://127.0.0.1:$port',
            timeout: timeout),
        isFalse,
      );
    });
  });
}
