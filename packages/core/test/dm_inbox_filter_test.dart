import 'package:bitblik_core/core.dart';
import 'package:test/test.dart';

void main() {
  test('a backdated message is found during a whole deposit review', () {
    final sent = DateTime.utc(2026, 12, 1);
    // NIP-17 dates the envelope up to two days before the message.
    final envelope = sent.subtract(const Duration(days: 2));
    final reviewEnd = sent.add(const Duration(days: 8));
    final filter = dmInboxFilter('01' * 32, now: reviewEnd);
    expect(filter.since, lessThan(envelope.millisecondsSinceEpoch ~/ 1000));
    expect(filter.pTags, ['01' * 32]);
    expect(filter.kinds, [1059]);
  });
}
