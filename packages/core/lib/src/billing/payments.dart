import 'package:meta/meta.dart';

import '../common/money.dart';
import 'invoice.dart';
import 'invoice_number.dart';
import 'ledger.dart';

enum PaymentStatus { pending, captured, failed }

@immutable
class Payment {
  const Payment({
    required this.id,
    required this.patientId,
    required this.amount,
    required this.method,
    required this.receivedAt,
    this.invoiceId,
    this.status = PaymentStatus.captured,
    this.reference,
    this.gateway,
    this.paymentUrl,
    this.refunded = Money.none,
    this.cashUpId,
  });

  final String id;
  final String patientId;

  /// Null for an advance (deposit) not tied to an invoice.
  final String? invoiceId;
  final Money amount;
  final PaymentMethod method;
  final PaymentStatus status;
  final DateTime receivedAt;

  /// UPI/card reference typed by staff, or the gateway's id.
  final String? reference;
  final String? gateway;

  /// For a pending payment link: where the patient pays.
  final String? paymentUrl;
  final Money refunded;
  final String? cashUpId;

  bool get isCaptured => status == PaymentStatus.captured;
  bool get isAdvance => invoiceId == null;

  /// What can still be refunded.
  Money get refundable => isCaptured ? amount - refunded : Money.none;

  /// Captured amount net of refunds.
  Money get net => isCaptured ? amount - refunded : Money.none;
}

@immutable
class Refund {
  const Refund({
    required this.id,
    required this.paymentId,
    required this.amount,
    required this.method,
    required this.reason,
    required this.at,
  });
  final String id;
  final String paymentId;
  final Money amount;
  final PaymentMethod method;
  final String reason;
  final DateTime at;
}

@immutable
class CreditNote {
  const CreditNote({
    required this.id,
    required this.number,
    required this.invoiceId,
    required this.amount,
    required this.reason,
    required this.at,
  });
  final String id;
  final String number;
  final String invoiceId;
  final Money amount;
  final String reason;
  final DateTime at;
}

enum InvoicePaymentState { unpaid, partlyPaid, paid }

/// What is paid, credited and still owed on one invoice.
@immutable
class InvoiceBalance {
  const InvoiceBalance({required this.invoice, required this.paid, required this.credited});
  final Invoice invoice;

  /// Captured payments against this invoice, net of refunds.
  final Money paid;
  final Money credited;

  Money get outstanding {
    final owed = invoice.total - paid - credited;
    return owed.isNegative ? Money.none : owed;
  }

  InvoicePaymentState get state => outstanding.isZero
      ? InvoicePaymentState.paid
      : (paid.isZero && credited.isZero ? InvoicePaymentState.unpaid : InvoicePaymentState.partlyPaid);
}

List<InvoiceBalance> invoiceBalances(
  Iterable<Invoice> invoices,
  Iterable<Payment> payments,
  Iterable<CreditNote> creditNotes,
) =>
    [
      for (final i in invoices)
        InvoiceBalance(
          invoice: i,
          paid: Money.sum(payments.where((p) => p.invoiceId == i.id).map((p) => p.net)),
          credited: Money.sum(creditNotes.where((c) => c.invoiceId == i.id).map((c) => c.amount)),
        ),
    ];

/// Everything that moves a patient's balance, for [balanceOf] and cash-up.
List<LedgerEntry> ledgerEntries({
  required Iterable<Invoice> invoices,
  required Iterable<Payment> payments,
  Iterable<Refund> refunds = const [],
  Iterable<CreditNote> creditNotes = const [],
}) =>
    [
      for (final i in invoices.where((i) => i.status == InvoiceStatus.issued))
        LedgerEntry(kind: LedgerEntryKind.invoice, amount: i.total, at: i.date, reference: i.number),
      for (final p in payments.where((p) => p.isCaptured))
        LedgerEntry(kind: LedgerEntryKind.payment, amount: p.amount, at: p.receivedAt, method: p.method, reference: p.reference),
      for (final r in refunds) LedgerEntry(kind: LedgerEntryKind.refund, amount: r.amount, at: r.at, method: r.method),
      for (final c in creditNotes) LedgerEntry(kind: LedgerEntryKind.creditNote, amount: c.amount, at: c.at, reference: c.number),
    ];

/// Checks a payment before recording it; returns a message or null.
/// A payment against an invoice cannot be more than what is still owed;
/// anything extra should be taken as an advance.
String? paymentProblem({required Money amount, InvoiceBalance? against}) {
  if (amount <= Money.none) return 'Enter an amount more than zero';
  if (against != null) {
    if (against.outstanding.isZero) return 'Invoice ${against.invoice.number} is already paid';
    if (amount > against.outstanding) {
      return 'Only ${formatInr(against.outstanding)} is due on ${against.invoice.number}. Record the rest as an advance.';
    }
  }
  return null;
}

String? refundProblem({required Payment payment, required Money amount, required String reason}) {
  if (!payment.isCaptured) return 'Only a received payment can be refunded';
  if (amount <= Money.none) return 'Enter an amount more than zero';
  if (amount > payment.refundable) return 'At most ${formatInr(payment.refundable)} of this payment can be refunded';
  if (reason.trim().isEmpty) return 'Give a reason for the refund';
  return null;
}

String? creditNoteProblem({required InvoiceBalance balance, required Money amount, required String reason}) {
  final room = balance.invoice.total - balance.credited;
  if (amount <= Money.none) return 'Enter an amount more than zero';
  if (amount > room) return 'A credit note cannot be more than ${formatInr(room)} on this invoice';
  if (reason.trim().isEmpty) return 'Give a reason for the credit note';
  return null;
}

/// Credit notes run in their own series: the invoice prefix plus "C", e.g. KRMC/26-27/0001.
String creditNoteNumber({required String prefix, required DateTime date, required int sequence}) =>
    invoiceNumber(prefix: '${prefix}C', date: date, sequence: sequence, pad: 4);

/// The end-of-day count for one branch.
///
/// Card, UPI and gateway collections are reconciled against settlements, so
/// only cash is counted by hand; [variance] is counted minus expected cash.
@immutable
class CashUp {
  const CashUp({required this.day, required this.expected, this.countedCash, this.closedAt, this.note});

  factory CashUp.compute(
    DateTime day, {
    required Iterable<Payment> payments,
    Iterable<Refund> refunds = const [],
    Money? countedCash,
  }) =>
      CashUp(
        day: DateTime(day.year, day.month, day.day),
        expected: collectionsByMethod(ledgerEntries(invoices: const [], payments: payments, refunds: refunds), day),
        countedCash: countedCash,
      );

  final DateTime day;
  final Map<PaymentMethod, Money> expected;
  final Money? countedCash;
  final DateTime? closedAt;
  final String? note;

  Money get expectedCash => expected[PaymentMethod.cash] ?? Money.none;
  Money get total => Money.sum(expected.values);
  Money? get variance => countedCash == null ? null : countedCash! - expectedCash;
  bool get isClosed => closedAt != null;
}
