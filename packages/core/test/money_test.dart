import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  test('rupees convert to paise without float drift', () {
    expect(Money.rupees(0.1).paise + Money.rupees(0.2).paise, 30);
    expect(Money.rupees(1499.99).paise, 149999);
  });

  test('roundDiv rounds half away from zero', () {
    expect(roundDiv(5, 2), 3);
    expect(roundDiv(-5, 2), -3);
    expect(roundDiv(4, 3), 1);
    expect(roundDiv(-4, 3), -1);
  });

  test('Indian digit grouping', () {
    expect(formatInr(const Money(12345678950)), '₹12,34,56,789.50');
    expect(formatInr(const Money(99900)), '₹999.00');
    expect(formatInr(const Money(100000)), '₹1,000.00');
    expect(formatInr(const Money(-250000), showPaise: false), '-₹2,500');
  });
}
