import 'package:meta/meta.dart';

import '../billing/invoice.dart';
import '../billing/ledger.dart';
import '../billing/payments.dart';
import '../common/money.dart';
import '../plans/treatment_plan.dart';
import '../records/records.dart';
import '../scheduling/appointments.dart';
import '../scheduling/slots.dart';

/// A reporting period: whole days from [from] to [to], both included.
@immutable
class ReportPeriod {
  ReportPeriod(DateTime from, DateTime to)
      : from = DateTime(from.year, from.month, from.day),
        to = DateTime(to.year, to.month, to.day) {
    if (this.to.isBefore(this.from)) throw ArgumentError('The period ends before it starts');
  }

  /// Monday to Sunday of the week containing [day].
  factory ReportPeriod.week(DateTime day) {
    final monday = DateTime(day.year, day.month, day.day - (day.weekday - 1));
    return ReportPeriod(monday, DateTime(monday.year, monday.month, monday.day + 6));
  }

  factory ReportPeriod.month(DateTime day) => ReportPeriod(DateTime(day.year, day.month), DateTime(day.year, day.month + 1, 0));

  /// The [days] days ending on [day].
  factory ReportPeriod.lastDays(DateTime day, int days) => ReportPeriod(DateTime(day.year, day.month, day.day - days + 1), day);

  final DateTime from;
  final DateTime to;

  /// The moment after the last day, for half-open queries.
  DateTime get end => DateTime(to.year, to.month, to.day + 1);
  bool contains(DateTime t) => !t.isBefore(from) && t.isBefore(end);

  List<DateTime> get days => [
        for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) d,
      ];

  @override
  bool operator ==(Object other) => other is ReportPeriod && other.from == from && other.to == to;
  @override
  int get hashCode => Object.hash(from, to);
}

/// A plan presented to a patient, for acceptance rates.
@immutable
class PlanOutcome {
  const PlanOutcome({required this.status, required this.presentedAt, required this.value, this.acceptedValue = Money.none});
  final PlanStatus status;
  final DateTime presentedAt;

  /// The recommended total when presented.
  final Money value;

  /// What the patient accepted (zero for declined or undecided plans).
  final Money acceptedValue;

  bool get decided => status != PlanStatus.presented && status != PlanStatus.draft;
  bool get accepted => status == PlanStatus.accepted || status == PlanStatus.partiallyAccepted || status == PlanStatus.completed;
}

/// Everything the reports are computed from, for one branch and period.
@immutable
class ReportInput {
  const ReportInput({
    required this.period,
    required this.appointments,
    required this.invoices,
    required this.payments,
    this.refunds = const [],
    this.creditNotes = const [],
    this.plans = const [],
    this.recalls = const [],
    this.chairCount = 1,
    this.hours = const ClinicHours(),
    this.balances,
  });

  final ReportPeriod period;

  /// Appointments starting in the period.
  final List<Appointment> appointments;

  /// Invoices dated in the period.
  final List<Invoice> invoices;

  /// Payments received in the period (any status).
  final List<Payment> payments;

  /// Refunds made in the period.
  final List<Refund> refunds;
  final List<CreditNote> creditNotes;

  /// Plans presented in the period.
  final List<PlanOutcome> plans;

  /// Recalls due in the period.
  final List<Recall> recalls;
  final int chairCount;
  final ClinicHours hours;

  /// Balances of every invoice with something still due, whatever its date.
  /// Defaults to the balances of the period's own invoices.
  final List<InvoiceBalance>? balances;
}

@immutable
class AppointmentReport {
  const AppointmentReport({required this.byStatus, required this.noShowRate, required this.walkIns});
  final Map<AppointmentStatus, int> byStatus;
  final double noShowRate;
  final int walkIns;
  int get total => byStatus.values.fold(0, (a, b) => a + b);
  int get completed => byStatus[AppointmentStatus.completed] ?? 0;
  int get noShows => byStatus[AppointmentStatus.noShow] ?? 0;
  int get cancelled => byStatus[AppointmentStatus.cancelled] ?? 0;
}

AppointmentReport appointmentReport(Iterable<Appointment> appointments) {
  final byStatus = <AppointmentStatus, int>{};
  for (final a in appointments) {
    byStatus[a.status] = (byStatus[a.status] ?? 0) + 1;
  }
  return AppointmentReport(
    byStatus: byStatus,
    noShowRate: noShowRate(appointments.map((a) => a.status)),
    walkIns: appointments.where((a) => a.source == AppointmentSource.walkIn).length,
  );
}

/// Average chair utilisation over the period's open days (0..1), and per day.
({double average, Map<DateTime, double> byDay}) utilisationReport(
  ReportPeriod period,
  Iterable<Appointment> appointments, {
  required int chairCount,
  ClinicHours hours = const ClinicHours(),
}) {
  final byDay = <DateTime, double>{};
  for (final d in period.days) {
    if (hours.openMinutesOn(d) == 0) continue;
    byDay[d] = chairUtilization(day: d, appointments: appointments, chairCount: chairCount, hours: hours);
  }
  final avg = byDay.isEmpty ? 0.0 : byDay.values.reduce((a, b) => a + b) / byDay.length;
  return (average: avg, byDay: byDay);
}

@immutable
class RevenueLine {
  const RevenueLine({required this.name, required this.count, required this.amount});
  final String name;
  final int count;

  /// Billed value including GST.
  final Money amount;
}

/// Billed value per treatment (the line description without the tooth),
/// largest first. Cancelled invoices are left out.
List<RevenueLine> revenueByProcedure(Iterable<Invoice> invoices) {
  final totals = <String, (int, Money)>{};
  for (final i in invoices.where((i) => i.status == InvoiceStatus.issued)) {
    for (final l in i.lines) {
      final name = l.description.split(' — ').first.trim();
      final (n, m) = totals[name] ?? (0, Money.none);
      totals[name] = (n + l.quantity, m + l.total);
    }
  }
  return [for (final e in totals.entries) RevenueLine(name: e.key, count: e.value.$1, amount: e.value.$2)]
    ..sort((a, b) => b.amount.compareTo(a.amount));
}

@immutable
class PlanAcceptanceReport {
  const PlanAcceptanceReport({
    required this.presented,
    required this.decided,
    required this.accepted,
    required this.declined,
    required this.presentedValue,
    required this.acceptedValue,
  });
  final int presented;
  final int decided;
  final int accepted;
  final int declined;
  final Money presentedValue;
  final Money acceptedValue;

  /// Accepted (fully or in part) ÷ decided, 0..1.
  double get rate => decided == 0 ? 0 : accepted / decided;
  int get awaiting => presented - decided;
}

PlanAcceptanceReport planAcceptance(Iterable<PlanOutcome> plans) {
  final list = plans.toList();
  return PlanAcceptanceReport(
    presented: list.length,
    decided: list.where((p) => p.decided).length,
    accepted: list.where((p) => p.accepted).length,
    declined: list.where((p) => p.status == PlanStatus.declined).length,
    presentedValue: Money.sum(list.map((p) => p.value)),
    acceptedValue: Money.sum(list.map((p) => p.acceptedValue)),
  );
}

enum AgeBucket { upTo30, upTo60, upTo90, over90 }

@immutable
class OutstandingReport {
  const OutstandingReport({required this.total, required this.byAge, required this.invoices});
  final Money total;
  final Map<AgeBucket, Money> byAge;

  /// Invoices with something due, oldest first.
  final List<InvoiceBalance> invoices;
}

AgeBucket ageBucket(DateTime invoiceDate, DateTime today) {
  final days = DateTime(today.year, today.month, today.day)
      .difference(DateTime(invoiceDate.year, invoiceDate.month, invoiceDate.day))
      .inDays;
  if (days <= 30) return AgeBucket.upTo30;
  if (days <= 60) return AgeBucket.upTo60;
  if (days <= 90) return AgeBucket.upTo90;
  return AgeBucket.over90;
}

OutstandingReport outstandingReport(List<InvoiceBalance> balances, DateTime today) {
  final open = balances.where((b) => !b.outstanding.isZero).toList()
    ..sort((a, b) => a.invoice.date.compareTo(b.invoice.date));
  final byAge = {for (final a in AgeBucket.values) a: Money.none};
  for (final b in open) {
    final bucket = ageBucket(b.invoice.date, today);
    byAge[bucket] = byAge[bucket]! + b.outstanding;
  }
  return OutstandingReport(total: Money.sum(open.map((b) => b.outstanding)), byAge: byAge, invoices: open);
}

@immutable
class RecallReport {
  const RecallReport({required this.due, required this.contacted, required this.booked, required this.dismissed});
  final int due;

  /// Messaged or called (including those who went on to book).
  final int contacted;

  /// Booked or seen.
  final int booked;
  final int dismissed;

  /// Booked ÷ due, 0..1.
  double get conversion => due == 0 ? 0 : booked / due;
}

RecallReport recallReport(Iterable<Recall> recalls) {
  final list = recalls.toList();
  final booked = list.where((r) => r.status == RecallStatus.booked || r.status == RecallStatus.done).length;
  return RecallReport(
    due: list.length,
    contacted: booked + list.where((r) => r.status == RecallStatus.messaged).length,
    booked: booked,
    dismissed: list.where((r) => r.status == RecallStatus.dismissed).length,
  );
}

/// All reports for one branch and period.
@immutable
class ClinicReport {
  const ClinicReport({
    required this.period,
    required this.appointments,
    required this.utilisation,
    required this.utilisationByDay,
    required this.billed,
    required this.collected,
    required this.collectedByMethod,
    required this.revenue,
    required this.plans,
    required this.outstanding,
    required this.recalls,
  });

  factory ClinicReport.compute(ReportInput input, {required DateTime today}) {
    final util = utilisationReport(input.period, input.appointments, chairCount: input.chairCount, hours: input.hours);
    final entries = ledgerEntries(invoices: const [], payments: input.payments, refunds: input.refunds);
    final byMethod = <PaymentMethod, Money>{};
    for (final d in input.period.days) {
      for (final e in collectionsByMethod(entries, d).entries) {
        byMethod[e.key] = (byMethod[e.key] ?? Money.none) + e.value;
      }
    }
    final issued = input.invoices.where((i) => i.status == InvoiceStatus.issued);
    return ClinicReport(
      period: input.period,
      appointments: appointmentReport(input.appointments),
      utilisation: util.average,
      utilisationByDay: util.byDay,
      billed: Money.sum(issued.map((i) => i.total)),
      collected: Money.sum(byMethod.values),
      collectedByMethod: byMethod,
      revenue: revenueByProcedure(input.invoices),
      plans: planAcceptance(input.plans),
      outstanding: outstandingReport(
        input.balances ?? invoiceBalances(issued, input.payments, input.creditNotes),
        today,
      ),
      recalls: recallReport(input.recalls),
    );
  }

  final ReportPeriod period;
  final AppointmentReport appointments;
  final double utilisation;
  final Map<DateTime, double> utilisationByDay;
  final Money billed;

  /// Received in the period, net of refunds.
  final Money collected;
  final Map<PaymentMethod, Money> collectedByMethod;
  final List<RevenueLine> revenue;
  final PlanAcceptanceReport plans;
  final OutstandingReport outstanding;
  final RecallReport recalls;

  /// The report as CSV (metric, value), for the clinic's accountant.
  String toCsv() {
    String pct(double v) => (v * 100).toStringAsFixed(1);
    String rupees(Money m) => (m.paise / 100).toStringAsFixed(2);
    final rows = <List<String>>[
      ['Metric', 'Value'],
      ['Period', '${isoDate(period.from)} to ${isoDate(period.to)}'],
      ['Appointments', '${appointments.total}'],
      ['Completed', '${appointments.completed}'],
      ['No-shows', '${appointments.noShows}'],
      ['No-show rate %', pct(appointments.noShowRate)],
      ['Cancelled', '${appointments.cancelled}'],
      ['Walk-ins', '${appointments.walkIns}'],
      ['Chair utilisation %', pct(utilisation)],
      ['Billed (INR)', rupees(billed)],
      ['Collected (INR)', rupees(collected)],
      for (final e in collectedByMethod.entries) ['Collected ${e.key.name} (INR)', rupees(e.value)],
      ['Plans presented', '${plans.presented}'],
      ['Plans accepted', '${plans.accepted}'],
      ['Plan acceptance %', pct(plans.rate)],
      ['Accepted plan value (INR)', rupees(plans.acceptedValue)],
      ['Outstanding (INR)', rupees(outstanding.total)],
      for (final e in outstanding.byAge.entries) ['Outstanding ${e.key.name} days (INR)', rupees(e.value)],
      ['Recalls due', '${recalls.due}'],
      ['Recalls booked', '${recalls.booked}'],
      ['Recall conversion %', pct(recalls.conversion)],
      for (final r in revenue) ['Revenue: ${r.name} (INR)', rupees(r.amount)],
    ];
    return '${rows.map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';
  }
}

String isoDate(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// One CSV cell: quoted when needed, and free text that a spreadsheet would
/// run as a formula (=, +, -, @) is prefixed with an apostrophe.
String csvCell(String s) {
  final formula = RegExp(r'^[=+\-@\t\r]').hasMatch(s) && double.tryParse(s) == null;
  final safe = formula ? "'$s" : s;
  return safe.contains(RegExp('[",\r\n]')) ? '"${safe.replaceAll('"', '""')}"' : safe;
}
