import 'package:meta/meta.dart';

/// An INR amount stored as integer paise. Never use doubles for money.
@immutable
class Money implements Comparable<Money> {
  const Money(this.paise);
  const Money.zero() : paise = 0;
  Money.rupees(num rupees) : paise = (rupees * 100).round();

  final int paise;

  static const Money none = Money(0);

  double get rupees => paise / 100;
  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  Money operator -() => Money(-paise);
  bool operator <(Money other) => paise < other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  /// Multiplies by a quantity.
  Money times(int quantity) => Money(paise * quantity);

  /// Applies a rate given in basis points (1800 = 18.00%), rounding half away
  /// from zero to the nearest paisa.
  Money percentBps(int basisPoints) => Money(roundDiv(paise * basisPoints, 10000));

  static Money sum(Iterable<Money> values) =>
      values.fold(Money.none, (acc, m) => acc + m);

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  /// Plain formatting, e.g. "₹1,23,456.50" (Indian digit grouping).
  @override
  String toString() => formatInr(this);
}

/// Integer division rounding half away from zero.
int roundDiv(int numerator, int denominator) {
  assert(denominator > 0);
  final q = numerator ~/ denominator;
  final r = numerator.remainder(denominator);
  if (r.abs() * 2 >= denominator) {
    return numerator >= 0 ? q + 1 : q - 1;
  }
  return q;
}

/// Formats with Indian grouping (lakh/crore): 12,34,567.89
String formatInr(Money m, {bool symbol = true, bool showPaise = true}) {
  final negative = m.paise < 0;
  final abs = m.paise.abs();
  final whole = (abs ~/ 100).toString();
  final fraction = (abs % 100).toString().padLeft(2, '0');
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    grouped = '${parts.join(',')},$last3';
  }
  final body = showPaise ? '$grouped.$fraction' : grouped;
  return '${negative ? '-' : ''}${symbol ? '₹' : ''}$body';
}
