/// The track record with which a taker needs no deposit.
///
/// There are deliberately no default values: a published one would tell a script
/// exactly what to imitate. Without a complete setting nobody is exempt.
class TakerTrust {
  static const String tradesKey = 'TAKER_BOND_TRUST_TRADES';
  static const String makersKey = 'TAKER_BOND_TRUST_MAKERS';
  static const String daysKey = 'TAKER_BOND_TRUST_DAYS';

  /// Completed trades needed, and with how many different makers.
  final int trades;
  final int makers;

  /// How far back trades and disputes count.
  final int days;

  const TakerTrust(
      {required this.trades, required this.makers, required this.days});

  /// Null when a value is missing or makes no sense; [problem] then says why,
  /// without repeating any value.
  static ({TakerTrust? trust, String? problem}) parse(
      String? Function(String key) read) {
    const keys = [tradesKey, makersKey, daysKey];
    final raw = [for (final key in keys) read(key)?.trim() ?? ''];
    if (raw.every((value) => value.isEmpty)) {
      return (trust: null, problem: '${keys.join(', ')} are not set');
    }
    final values = [for (final value in raw) int.tryParse(value) ?? 0];
    for (var i = 0; i < keys.length; i++) {
      // The upper bound keeps the date arithmetic in the database valid.
      if (values[i] < 1 || values[i] > 36500) {
        return (
          trust: null,
          problem: '${keys[i]} is not a whole number between 1 and 36500',
        );
      }
    }
    if (values[1] > values[0]) {
      return (trust: null, problem: '$makersKey is higher than $tradesKey');
    }
    return (
      trust: TakerTrust(trades: values[0], makers: values[1], days: values[2]),
      problem: null,
    );
  }
}
