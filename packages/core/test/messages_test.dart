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

  test('SMS fallback settings on a template', () {
    const t = MessageTemplate(kind: MessageKind.recall, waTemplateName: 'recall_v1', body: 'Hi {{name}}, time for {{reason}}');
    expect(t.smsReady, isFalse);
    final sms = t.copyWith(smsTemplateId: ' 65f1c0a2d6fc05 ', smsBody: 'Hi {{name}}, time for {{reason}} at {{clinic}}.');
    expect(sms.smsTemplateId, '65f1c0a2d6fc05');
    expect(sms.smsReady, isTrue);
    expect(templateProblem(sms), isNull);
    expect(templateProblem(sms.copyWith(smsTemplateId: 'has space')), contains('MSG91'));
    expect(templateProblem(t.copyWith(smsTemplateId: '65f1c0a2d6fc05')), contains('SMS wording'));
    expect(templateProblem(sms.copyWith(smsBody: 'Hi {{nick}}')), contains('{{nick}}'));
    expect(templateProblem(sms.copyWith(smsBody: 'x' * 1001)), contains('too long'));
    // An empty id turns SMS off; the suggested wording stays for later.
    final off = sms.copyWith(smsTemplateId: '');
    expect((off.smsTemplateId, off.smsReady, off.smsBody), (null, false, sms.smsBody));
    expect(templateProblem(off), isNull);
  });

  test('SMS parts: 160 plain characters, 70 once Hindi or the rupee sign appears', () {
    expect(smsParts('a' * 160), 1);
    expect(smsParts('a' * 161), 2);
    expect(smsParts('a' * 306), 2);
    expect(smsParts('a' * 307), 3);
    expect(smsParts('{' * 80), 1, reason: 'braces count twice');
    expect(smsParts('{' * 81), 2);
    expect(smsParts('Pay ₹500'), 1);
    expect(smsParts('₹' * 70), 1);
    expect(smsParts('₹' * 71), 2);
    expect(smsParts('नमस्ते ' * 12), 2);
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

  test('templates list English first, each language in message order', () {
    const body = 'Hi {{name}}';
    MessageTemplate t(MessageKind k, String language) =>
        MessageTemplate(kind: k, waTemplateName: 'x', body: body, language: language);
    final sorted = [
      t(MessageKind.values.first, 'te'),
      t(MessageKind.values.last, 'en'),
      t(MessageKind.values.first, 'en'),
    ]..sort(compareTemplates);
    expect(sorted.map((t) => (t.language, t.kind)),
        [('en', MessageKind.values.first), ('en', MessageKind.values.last), ('te', MessageKind.values.first)]);
  });

  test('names in an Indian script are noticed', () {
    expect(hasIndianScript('సీత దేవి'), isTrue);
    expect(hasIndianScript('आशा'), isTrue);
    expect(hasIndianScript('Asha Rão-O\'Neil'), isFalse);
  });

  test('phone masking', () {
    expect(maskPhone('+91 98765 43210'), '********3210');
    expect(maskPhone('123'), '123');
  });
}
