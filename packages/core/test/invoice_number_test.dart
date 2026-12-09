import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  test('financial year runs April to March', () {
    expect(financialYear(DateTime(2026, 3, 31)).label, '2025-26');
    expect(financialYear(DateTime(2026, 4, 1)).label, '2026-27');
    expect(financialYear(DateTime(2026, 12, 8)).shortLabel, '26-27');
    expect(financialYear(DateTime(2099, 6, 1)).label, '2099-00');
  });

  test('invoice number format and limits', () {
    expect(invoiceNumber(prefix: 'KRM', date: DateTime(2026, 12, 8), sequence: 42), 'KRM/26-27/00042');
    expect(invoiceNumber(prefix: 'B1', date: DateTime(2027, 2, 1), sequence: 7), 'B1/26-27/00007');
    expect(() => invoiceNumber(prefix: 'BANGALORE', date: DateTime(2026, 5, 1), sequence: 1), throwsArgumentError);
    expect(() => invoiceNumber(prefix: 'A B', date: DateTime(2026, 5, 1), sequence: 1), throwsArgumentError);
    expect(() => invoiceNumber(prefix: 'A', date: DateTime(2026, 5, 1), sequence: 0), throwsArgumentError);
  });
}
