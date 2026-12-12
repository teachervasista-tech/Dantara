import 'package:meta/meta.dart';

/// What a patient asked for about their data.
enum PatientRequestKind {
  copy('copy', 'A copy of their records'),
  correction('correction', 'A correction'),
  withdrawConsent('withdraw_consent', 'Withdrawal of consent'),
  deletion('deletion', 'Deletion of their data'),
  complaint('complaint', 'A complaint'),
  other('other', 'Something else');

  const PatientRequestKind(this.key, this.label);

  /// The value stored in the database.
  final String key;

  /// English label, for exports and the audit log.
  final String label;

  /// Days allowed to answer, counted from the day received: 72 hours for a
  /// copy of medical records, 90 days for anything else. The database sets
  /// the due date; this says the same for the app.
  int get daysAllowed => this == copy ? 3 : 90;

  static PatientRequestKind fromKey(String key) => values.firstWhere((k) => k.key == key);
}

enum PatientRequestStatus { open, done, refused }

/// One request in the clinic's register.
@immutable
class PatientRequest {
  const PatientRequest({
    required this.id,
    required this.patientId,
    required this.kind,
    required this.receivedOn,
    required this.dueOn,
    this.patientName,
    this.details,
    this.status = PatientRequestStatus.open,
    this.outcome,
    this.recordedBy,
    this.closedBy,
    this.closedAt,
  });

  final String id;
  final String patientId;
  final String? patientName;
  final PatientRequestKind kind;
  final String? details;
  final DateTime receivedOn;
  final DateTime dueOn;
  final PatientRequestStatus status;

  /// What was done, or why it was refused.
  final String? outcome;

  /// Staff names.
  final String? recordedBy;
  final String? closedBy;
  final DateTime? closedAt;

  bool get isOpen => status == PatientRequestStatus.open;

  /// Days until it is due on [today]; negative once overdue.
  int daysLeft(DateTime today) =>
      DateTime.utc(dueOn.year, dueOn.month, dueOn.day)
          .difference(DateTime.utc(today.year, today.month, today.day))
          .inDays;

  bool isOverdue(DateTime today) => isOpen && daysLeft(today) < 0;

  /// Open requests first, soonest due first; then closed ones, newest first.
  static int byUrgency(PatientRequest a, PatientRequest b) {
    if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
    return a.isOpen ? a.dueOn.compareTo(b.dueOn) : b.receivedOn.compareTo(a.receivedOn);
  }
}
