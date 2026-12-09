import 'dart:convert';
import 'dart:io';

import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

/// Fixtures written by supabase/functions/_shared/shared.test.ts: the JSON the
/// patient-link edge function returns must parse here.
Map<String, Object?> fixture(String name) =>
    (jsonDecode(File('../../supabase/functions/_shared/fixtures/$name').readAsStringSync()) as Map).cast<String, Object?>();

void main() {
  test('plan link view from the edge function parses', () {
    final v = PatientLinkView.fromJson(fixture('plan_link_view.json'));
    expect(v.purpose, LinkPurpose.plan);
    expect(v.clinicName, 'Smile Dental');
    expect(v.patientFirstName, 'Asha');
    expect(v.otpRequired, isFalse);
    final plan = v.plan!;
    expect(plan.awaitingDecision, isTrue);
    expect(plan.version.version, 1);
    expect(plan.version.plan.items.map((i) => i.id), containsAll(['scale', 'rct', 'crown', 'ext']));
    expect(plan.consentVersion, 'v1');
    expect(plan.consentText, startsWith('The dentist has explained'));
    // The patient can decide on it exactly as staff can.
    final d = decidePlan(plan.version.plan, at: DateTime(2026, 12, 8, 11), selection: {'36': 'B'});
    expect(d.status, PlanStatus.accepted);
  });

  test('appointment link view: no code needed, actions until the visit starts', () {
    final v = PatientLinkView.fromJson(fixture('appointment_link_view.json'));
    expect(v.purpose, LinkPurpose.appointment);
    expect(v.clinicPhone, '');
    final a = v.appointment!;
    expect(a.status, AppointmentStatus.booked);
    expect(a.startsAt.toUtc(), DateTime.utc(2026, 12, 9, 11, 30));
    expect(a.dentistName, 'Dr. Meera Iyer');
    expect(a.canAct(DateTime.utc(2026, 12, 9, 11).toLocal()), isTrue);
    expect(a.canAct(DateTime.utc(2026, 12, 9, 11, 30).toLocal()), isFalse);
  });

  test('payment link view: credit on one invoice does not reduce what is due on another', () {
    final v = PatientLinkView.fromJson(fixture('payment_link_view.json'));
    expect(v.payment!.amountDue, const Money(350000));
    expect(v.payment!.invoices, hasLength(2));
    expect(v.payment!.invoices.first.number, 'KRMC/26-27/0007');
  });

  test('a locked plan link shows only who it is for', () {
    final v = PatientLinkView.fromJson({
      'purpose': 'plan',
      'clinic': {'name': 'Smile Dental', 'phone': ''},
      'patient_first_name': 'Asha',
      'otp_required': true,
      'otp_phone': '********3210',
    });
    expect(v.otpRequired, isTrue);
    expect(v.plan, isNull);
    expect(v.otpPhone, '********3210');
  });
}
