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

  test('link view in Telugu: language and checked names', () {
    final v = PatientLinkView.fromJson(fixture('telugu_link_view.json'));
    expect(v.language, 'te');
    final item = v.plan!.version.plan.items.first;
    expect(v.nameIn('te', item.description), 'తెలుగు పేరు');
    expect(v.nameIn('hi', item.description), isNull);
    expect(v.nameIn('te', 'Something else'), isNull);
    // No approved Telugu consent: the English wording and its version.
    expect(v.plan!.consentIn('te').version, 'v1');
    expect(v.plan!.consentIn('te').text, startsWith('The dentist has explained'));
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

  test('documents link view: after-care, prescriptions and bills ready to print', () {
    final v = PatientLinkView.fromJson(fixture('documents_link_view.json'));
    expect(v.purpose, LinkPurpose.documents);
    final d = v.documents!;
    expect(d.isEmpty, isFalse);
    expect(d.clinic.clinicName, 'Smile Dental');
    expect(d.clinic.address, '12, 5th Block, Bengaluru, 560095');
    expect(d.patient.fullName, 'Asha Rao');
    expect(d.patient.code, 'P-0042');
    expect(d.patient.gender, Gender.female);
    expect(d.patient.ageOn(DateTime(2026, 12, 9)), 36);
    expect(d.patient.alerts.map((a) => a.description), ['Penicillin']);

    expect(d.aftercare.single.procedure, 'Simple extraction');
    expect(d.aftercare.single.date, DateTime(2026, 12, 9));
    expect(d.aftercare.single.steps, ['Bite on the gauze.', 'No straws for 24 hours.']);

    final rx = d.prescriptions.single;
    expect(rx.prescriberName, 'Dr. Meera Iyer');
    expect(rx.prescriberRegistration, 'KA-12345');
    expect(rx.items.map((i) => i.drug), ['Amoxicillin 500 mg', 'Ibuprofen 400 mg']);
    expect(rx.items.last.dose, '');

    final bill = d.invoices.single;
    expect(bill.seller.gstRegistered, isTrue);
    expect(bill.invoice.number, 'KRMC/26-27/0007');
    expect(bill.invoice.patientName, 'Asha Rao');
    expect(bill.invoice.hasTaxableLines, isTrue);
    expect(bill.invoice.total, const Money(100000 + 900000 + 162000));
  });

  test('after-care text is split into its instructions', () {
    expect(aftercareLines(' One. \n\n  Two.\r\n'), ['One.', 'Two.']);
    const p = Procedure(id: 'x', code: 'EXT', name: 'Extraction', price: Money(100), aftercare: 'A\nB');
    expect(p.aftercareSteps, ['A', 'B']);
    expect(p.copyWith(name: 'Simple extraction').aftercare, 'A\nB');
  });
}
