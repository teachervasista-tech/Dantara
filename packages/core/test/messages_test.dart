import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  const body = 'Hi {{name}}, your visit at {{clinic}} is on {{datetime}}. {{name}}, reply 1 to confirm.';

  test('variables and rendering', () {
    expect(templateVariables(body), ['name', 'clinic', 'datetime']);
    expect(
      renderTemplate(body, {'name': 'Asha', 'clinic': 'Smile', 'datetime': '9 Dec, 5:00 PM'}),
      'Hi Asha, your visit at Smile is on 9 Dec, 5:00 PM. Asha, reply 1 to confirm.',
    );
    expect(() => renderTemplate(body, {'name': 'Asha'}), throwsArgumentError);
  });

  test('template checks', () {
    const t = MessageTemplate(kind: MessageKind.recall, waTemplateName: 'recall_v1', body: 'Hi {{name}}, time for {{reason}}');
    expect(templateProblem(t), isNull);
    expect(templateProblem(t.copyWith(waTemplateName: 'Recall V1')), isNotNull);
    expect(templateProblem(t.copyWith(body: 'Hi {{nickname}}')), contains('{{nickname}}'));
    expect(MessageKind.fromKey('plan_share'), MessageKind.planShare);
  });

  test('WhatsApp needs consent and no opt-out', () {
    const p = Patient(id: 'p', code: 'P1', fullName: 'Asha Rao', phone: '9876543210', whatsappConsent: true);
    expect(whatsappBlock(p), isNull);
    expect(whatsappBlock(p, optedOut: true), contains('STOP'));
    expect(whatsappBlock(const Patient(id: 'p', code: 'P1', fullName: 'Ravi', phone: '1')), contains('not agreed'));
  });

  test('reminders: a day before and two hours before, once each', () {
    final now = DateTime(2026, 12, 8, 10);
    Appointment appt(String id, Duration lead, [AppointmentStatus s = AppointmentStatus.booked]) => Appointment(
          id: id,
          patientId: 'p',
          patientName: 'x',
          startsAt: now.add(lead),
          endsAt: now.add(lead + const Duration(minutes: 30)),
          status: s,
        );
    final appts = [
      appt('tomorrow', const Duration(hours: 23)),
      appt('soon', const Duration(minutes: 90), AppointmentStatus.confirmed),
      appt('later', const Duration(hours: 30)),
      appt('cancelled', const Duration(hours: 5), AppointmentStatus.cancelled),
      appt('past', const Duration(minutes: -5)),
    ];
    final due = dueReminders(appts, now);
    expect(due.map((d) => (d.$1.id, d.$2)), [('tomorrow', ReminderKind.dayBefore), ('soon', ReminderKind.twoHours)]);
    expect(dueReminders(appts, now, sent: {('tomorrow', ReminderKind.dayBefore), ('soon', ReminderKind.twoHours)}), isEmpty);
  });

  test('phone masking', () {
    expect(maskPhone('+91 98765 43210'), '********3210');
    expect(maskPhone('123'), '123');
  });
}
