import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  PatientRequest request(PatientRequestKind kind, DateTime received, {PatientRequestStatus status = PatientRequestStatus.open}) =>
      PatientRequest(
        id: kind.key,
        patientId: 'p',
        kind: kind,
        receivedOn: received,
        dueOn: received.add(Duration(days: kind.daysAllowed)),
        status: status,
      );

  test('a copy of records is due in 72 hours; anything else in 90 days', () {
    expect(PatientRequestKind.copy.daysAllowed, 3);
    expect(PatientRequestKind.deletion.daysAllowed, 90);
    expect(PatientRequestKind.fromKey('withdraw_consent'), PatientRequestKind.withdrawConsent);
  });

  test('days left count whole days, whatever the time', () {
    final r = request(PatientRequestKind.copy, DateTime(2026, 12, 8));
    expect(r.daysLeft(DateTime(2026, 12, 11, 23, 59)), 0);
    expect(r.isOverdue(DateTime(2026, 12, 11, 23, 59)), isFalse);
    expect(r.isOverdue(DateTime(2026, 12, 12)), isTrue);
  });

  test('a closed request is never overdue', () {
    final r = request(PatientRequestKind.copy, DateTime(2026, 1, 1), status: PatientRequestStatus.done);
    expect(r.isOverdue(DateTime(2026, 12, 1)), isFalse);
  });

  test('open requests come first, soonest due first', () {
    final closed = request(PatientRequestKind.other, DateTime(2026, 12, 7), status: PatientRequestStatus.done);
    final later = request(PatientRequestKind.complaint, DateTime(2026, 12, 1));
    final sooner = request(PatientRequestKind.copy, DateTime(2026, 12, 6));
    expect(([closed, later, sooner]..sort(PatientRequest.byUrgency)).map((r) => r.id), ['copy', 'complaint', 'other']);
  });
}
