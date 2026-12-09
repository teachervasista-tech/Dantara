import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

final tue = DateTime(2026, 12, 8);

Appointment appt(String id, DateTime start, AppointmentStatus status, {int minutes = 60, AppointmentSource source = AppointmentSource.staff}) =>
    Appointment(
      id: id,
      patientId: 'p',
      patientName: 'P',
      startsAt: start,
      endsAt: start.add(Duration(minutes: minutes)),
      status: status,
      chairId: 'c1',
      source: source,
    );

Invoice invoice(String id, DateTime date, List<(String, int)> lines, {InvoiceStatus status = InvoiceStatus.issued}) {
  final draft = draftInvoice(
    patientId: 'p',
    patientName: 'P',
    date: date,
    branchStateCode: '29',
    billables: [
      for (final (name, rupees) in lines)
        BillableLine(InvoiceLineInput(description: name, unitPrice: Money.rupees(rupees), tax: const TaxProfile.exempt())),
    ],
  );
  final issued = draft.issuedAs(id: id, number: 'N-$id');
  return status == InvoiceStatus.issued
      ? issued
      : Invoice(
          id: issued.id,
          number: issued.number,
          date: issued.date,
          patientId: 'p',
          patientName: 'P',
          supply: issued.supply,
          placeOfSupply: issued.placeOfSupply,
          lines: issued.lines,
          status: status,
        );
}

void main() {
  group('periods', () {
    test('week runs Monday to Sunday; month to its last day', () {
      final w = ReportPeriod.week(tue);
      expect(w.from, DateTime(2026, 12, 7));
      expect(w.to, DateTime(2026, 12, 13));
      expect(w.days, hasLength(7));
      expect(ReportPeriod.month(tue).to, DateTime(2026, 12, 31));
      expect(ReportPeriod.month(DateTime(2027, 2, 10)).to, DateTime(2027, 2, 28));
      expect(ReportPeriod.lastDays(tue, 30).from, DateTime(2026, 11, 9));
      expect(w.contains(DateTime(2026, 12, 13, 23, 59)), isTrue);
      expect(w.contains(DateTime(2026, 12, 14)), isFalse);
      expect(() => ReportPeriod(tue, DateTime(2026, 12, 1)), throwsArgumentError);
    });
  });

  test('appointments, no-shows and walk-ins', () {
    final r = appointmentReport([
      appt('1', DateTime(2026, 12, 8, 10), AppointmentStatus.completed),
      appt('2', DateTime(2026, 12, 8, 11), AppointmentStatus.completed, source: AppointmentSource.walkIn),
      appt('3', DateTime(2026, 12, 8, 12), AppointmentStatus.noShow),
      appt('4', DateTime(2026, 12, 8, 17), AppointmentStatus.cancelled),
    ]);
    expect(r.total, 4);
    expect(r.noShowRate, closeTo(1 / 3, 1e-9));
    expect(r.walkIns, 1);
    expect(r.cancelled, 1);
  });

  test('utilisation averages open days only (Sunday is closed)', () {
    final period = ReportPeriod(DateTime(2026, 12, 12), DateTime(2026, 12, 13)); // Sat, Sun
    final u = utilisationReport(period, [appt('1', DateTime(2026, 12, 12, 9), AppointmentStatus.completed, minutes: 450)],
        chairCount: 2);
    expect(u.byDay.keys, [DateTime(2026, 12, 12)]);
    expect(u.average, closeTo(450 / (2 * 540), 1e-9));
  });

  test('revenue by procedure ignores the tooth and cancelled invoices', () {
    final r = revenueByProcedure([
      invoice('1', tue, [('Root canal treatment — 36', 6000), ('Scaling & polishing', 1500)]),
      invoice('2', tue, [('Root canal treatment — 46', 6000)]),
      invoice('3', tue, [('Scaling & polishing', 1500)], status: InvoiceStatus.cancelled),
    ]);
    expect(r.map((l) => l.name), ['Root canal treatment', 'Scaling & polishing']);
    expect(r.first.count, 2);
    expect(r.first.amount, Money.rupees(12000));
    expect(r.last.amount, Money.rupees(1500));
  });

  test('plan acceptance counts decided plans only', () {
    final p = planAcceptance([
      PlanOutcome(status: PlanStatus.accepted, presentedAt: tue, value: Money.rupees(100), acceptedValue: Money.rupees(100)),
      PlanOutcome(status: PlanStatus.partiallyAccepted, presentedAt: tue, value: Money.rupees(100), acceptedValue: Money.rupees(40)),
      PlanOutcome(status: PlanStatus.declined, presentedAt: tue, value: Money.rupees(100)),
      PlanOutcome(status: PlanStatus.presented, presentedAt: tue, value: Money.rupees(100)),
    ]);
    expect(p.presented, 4);
    expect(p.awaiting, 1);
    expect(p.rate, closeTo(2 / 3, 1e-9));
    expect(p.acceptedValue, Money.rupees(140));
  });

  test('outstanding balances by age', () {
    final old = invoice('1', DateTime(2026, 8, 1), [('Crown', 10000)]);
    final recent = invoice('2', DateTime(2026, 12, 1), [('Filling', 2000)]);
    final paid = Payment(id: 'x', patientId: 'p', invoiceId: '2', amount: Money.rupees(500), method: PaymentMethod.cash, receivedAt: tue);
    final r = outstandingReport(invoiceBalances([old, recent], [paid], const []), tue);
    expect(r.total, Money.rupees(11500));
    expect(r.byAge[AgeBucket.over90], Money.rupees(10000));
    expect(r.byAge[AgeBucket.upTo30], Money.rupees(1500));
    expect(r.invoices.first.invoice.id, '1');
    expect(ageBucket(DateTime(2026, 11, 8), tue), AgeBucket.upTo30);
    expect(ageBucket(DateTime(2026, 11, 7), tue), AgeBucket.upTo60);
  });

  test('recall conversion', () {
    Recall r(RecallStatus s) => Recall(id: s.name, patientId: 'p', patientName: 'P', reason: 'Cleaning', dueDate: tue, status: s);
    final rep = recallReport([r(RecallStatus.due), r(RecallStatus.messaged), r(RecallStatus.booked), r(RecallStatus.done)]);
    expect(rep.due, 4);
    expect(rep.contacted, 3);
    expect(rep.conversion, 0.5);
  });

  test('the whole report, collections net of refunds, and CSV', () {
    final week = ReportPeriod.week(tue);
    final inv = invoice('1', tue, [('=HYPERLINK("x")', 6000)]);
    // Payments come from the repository with their refunds already counted.
    final pay = Payment(id: 'a', patientId: 'p', invoiceId: '1', amount: Money.rupees(4000), method: PaymentMethod.upi, receivedAt: tue, refunded: Money.rupees(1000));
    final report = ClinicReport.compute(
      ReportInput(
        period: week,
        appointments: [appt('1', DateTime(2026, 12, 8, 10), AppointmentStatus.completed)],
        invoices: [inv],
        payments: [pay],
        refunds: [Refund(id: 'r', paymentId: 'a', amount: Money.rupees(1000), method: PaymentMethod.upi, reason: 'x', at: tue)],
      ),
      today: tue,
    );
    expect(report.billed, Money.rupees(6000));
    expect(report.collected, Money.rupees(3000));
    expect(report.collectedByMethod, {PaymentMethod.upi: Money.rupees(3000)});
    expect(report.outstanding.total, Money.rupees(3000));
    final csv = report.toCsv();
    expect(csv, startsWith('Metric,Value\r\nPeriod,2026-12-07 to 2026-12-13\r\n'));
    expect(csv, contains('Collected (INR),3000.00'));
    expect(csv, contains('"Revenue: =HYPERLINK(""x"") (INR)",6000.00'));
    expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
    expect(csvCell('-12.5'), '-12.5');
  });
}
