import 'package:meta/meta.dart';

import '../common/money.dart';

enum LedgerEntryKind { invoice, payment, refund, creditNote }

enum PaymentMethod { cash, card, upi, paymentLink, bankTransfer }

@immutable
class LedgerEntry {
  const LedgerEntry({required this.kind, required this.amount, required this.at, this.method, this.reference});
  final LedgerEntryKind kind;

  /// Always positive; the kind decides the sign.
  final Money amount;
  final DateTime at;
  final PaymentMethod? method;
  final String? reference;

  /// Effect on what the patient owes the clinic.
  Money get signed => switch (kind) {
        LedgerEntryKind.invoice || LedgerEntryKind.refund => amount,
        LedgerEntryKind.payment || LedgerEntryKind.creditNote => -amount,
      };
}

/// Outstanding balance: positive means the patient owes the clinic,
/// negative means an advance/credit held for the patient.
Money balanceOf(Iterable<LedgerEntry> entries) => Money.sum(entries.map((e) => e.signed));

/// Daily cash-up: payments minus refunds, grouped by method, for entries on [day].
Map<PaymentMethod, Money> collectionsByMethod(Iterable<LedgerEntry> entries, DateTime day) {
  bool sameDay(DateTime a) => a.year == day.year && a.month == day.month && a.day == day.day;
  final result = <PaymentMethod, Money>{};
  for (final e in entries.where((e) => sameDay(e.at) && e.method != null)) {
    final delta = switch (e.kind) {
      LedgerEntryKind.payment => e.amount,
      LedgerEntryKind.refund => -e.amount,
      _ => Money.none,
    };
    result[e.method!] = (result[e.method!] ?? Money.none) + delta;
  }
  return result;
}
