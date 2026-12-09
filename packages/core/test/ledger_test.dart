import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  final day = DateTime(2026, 12, 8, 10);
  final entries = [
    LedgerEntry(kind: LedgerEntryKind.invoice, amount: Money.rupees(12000), at: day),
    LedgerEntry(kind: LedgerEntryKind.payment, amount: Money.rupees(5000), at: day, method: PaymentMethod.upi),
    LedgerEntry(kind: LedgerEntryKind.payment, amount: Money.rupees(2000), at: day, method: PaymentMethod.cash),
    LedgerEntry(kind: LedgerEntryKind.creditNote, amount: Money.rupees(1000), at: day),
    LedgerEntry(kind: LedgerEntryKind.refund, amount: Money.rupees(500), at: day, method: PaymentMethod.cash),
    LedgerEntry(
      kind: LedgerEntryKind.payment,
      amount: Money.rupees(300),
      at: day.add(const Duration(days: 1)),
      method: PaymentMethod.card,
    ),
  ];

  test('balance = invoices + refunds - payments - credit notes', () {
    expect(balanceOf(entries), Money.rupees(12000 - 5000 - 2000 - 1000 + 500 - 300));
  });

  test('cash-up groups the day by method, net of refunds', () {
    final c = collectionsByMethod(entries, DateTime(2026, 12, 8));
    expect(c[PaymentMethod.upi], Money.rupees(5000));
    expect(c[PaymentMethod.cash], Money.rupees(1500));
    expect(c.containsKey(PaymentMethod.card), isFalse);
  });
}
