import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

final day = DateTime(2026, 12, 8, 10);

Invoice invoice(String id, int rupees) => Invoice(
      id: id,
      number: 'KRM/26-27/0000${id.substring(1)}',
      date: day,
      patientId: 'pt',
      patientName: 'Asha',
      supply: SupplyType.intraState,
      placeOfSupply: '29',
      lines: [InvoiceLine(description: 'x', sacHsn: '999312', unitPrice: Money.rupees(rupees), taxableValue: Money.rupees(rupees))],
    );

Payment pay(String id, int rupees, {String? invoiceId, PaymentMethod method = PaymentMethod.cash, int refunded = 0,
        PaymentStatus status = PaymentStatus.captured, DateTime? at}) =>
    Payment(
      id: id,
      patientId: 'pt',
      invoiceId: invoiceId,
      amount: Money.rupees(rupees),
      method: method,
      status: status,
      receivedAt: at ?? day,
      refunded: Money.rupees(refunded),
    );

void main() {
  final i1 = invoice('i1', 6000);
  final i2 = invoice('i2', 2000);

  test('invoice balances count captured payments net of refunds, and credit notes', () {
    final balances = invoiceBalances(
      [i1, i2],
      [
        pay('p1', 4000, invoiceId: 'i1', refunded: 1000),
        pay('p2', 500, invoiceId: 'i1', status: PaymentStatus.pending),
        pay('p3', 2000, invoiceId: 'i2'),
      ],
      [CreditNote(id: 'c', number: 'KRMC/26-27/0001', invoiceId: 'i1', amount: Money.rupees(500), reason: 'x', at: day)],
    );
    expect(balances[0].paid, Money.rupees(3000));
    expect(balances[0].outstanding, Money.rupees(2500));
    expect(balances[0].state, InvoicePaymentState.partlyPaid);
    expect(balances[1].state, InvoicePaymentState.paid);
    expect(invoiceBalances([i1], [], []).single.state, InvoicePaymentState.unpaid);
  });

  test('patient balance from the ledger; advances show as credit', () {
    final entries = ledgerEntries(
      invoices: [i1],
      payments: [pay('p1', 6000, invoiceId: 'i1'), pay('adv', 1000), pay('pend', 50, status: PaymentStatus.pending)],
      refunds: [Refund(id: 'r', paymentId: 'adv', amount: Money.rupees(200), method: PaymentMethod.cash, reason: 'x', at: day)],
    );
    expect(balanceOf(entries), Money.rupees(-800), reason: '800 held as advance');
  });

  test('payment checks', () {
    final b = invoiceBalances([i1], [pay('p1', 5000, invoiceId: 'i1')], []).single;
    expect(paymentProblem(amount: Money.none), isNotNull);
    expect(paymentProblem(amount: Money.rupees(1000), against: b), isNull);
    expect(paymentProblem(amount: Money.rupees(1001), against: b), contains('advance'));
    expect(paymentProblem(amount: Money.rupees(5000)), isNull, reason: 'advances have no limit');
    final paid = invoiceBalances([i1], [pay('p1', 6000, invoiceId: 'i1')], []).single;
    expect(paymentProblem(amount: Money.rupees(1), against: paid), contains('already paid'));
  });

  test('refund checks', () {
    final p = pay('p1', 3000, refunded: 1000);
    expect(refundProblem(payment: p, amount: Money.rupees(2000), reason: 'Treatment not done'), isNull);
    expect(refundProblem(payment: p, amount: Money.rupees(2001), reason: 'x'), isNotNull);
    expect(refundProblem(payment: p, amount: Money.rupees(10), reason: ' '), contains('reason'));
    expect(refundProblem(payment: pay('p2', 10, status: PaymentStatus.pending), amount: Money.rupees(1), reason: 'x'), isNotNull);
  });

  test('credit note checks and numbering', () {
    final b = invoiceBalances([i1], [], [
      CreditNote(id: 'c', number: 'n', invoiceId: 'i1', amount: Money.rupees(1000), reason: 'x', at: day),
    ]).single;
    expect(creditNoteProblem(balance: b, amount: Money.rupees(5000), reason: 'Fee waived'), isNull);
    expect(creditNoteProblem(balance: b, amount: Money.rupees(5001), reason: 'x'), isNotNull);
    expect(creditNoteProblem(balance: b, amount: Money.rupees(1), reason: ''), isNotNull);
    expect(creditNoteNumber(prefix: 'KRM', date: day, sequence: 1), 'KRMC/26-27/0001');
    expect(creditNoteNumber(prefix: 'DEMO', date: day, sequence: 12).length, lessThanOrEqualTo(16));
  });

  test('cash-up expects cash net of refunds and shows the variance', () {
    final c = CashUp.compute(
      DateTime(2026, 12, 8),
      payments: [
        pay('a', 2000),
        pay('b', 5000, method: PaymentMethod.upi),
        pay('c', 700, at: day.add(const Duration(days: 1))),
        pay('d', 900, status: PaymentStatus.pending, method: PaymentMethod.paymentLink),
      ],
      refunds: [Refund(id: 'r', paymentId: 'a', amount: Money.rupees(300), method: PaymentMethod.cash, reason: 'x', at: day)],
      countedCash: Money.rupees(1650),
    );
    expect(c.expectedCash, Money.rupees(1700));
    expect(c.expected[PaymentMethod.upi], Money.rupees(5000));
    expect(c.total, Money.rupees(6700));
    expect(c.variance, Money.rupees(-50));
    expect(c.isClosed, isFalse);
  });
}
