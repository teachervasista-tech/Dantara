import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_patient_web/strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every text of the patient pages, with X, Y as the filled-in values.
List<String> texts(S s) => [
  s.language, s.appearance, s.appearanceDevice, s.appearanceLight, s.appearanceDark, s.noToken, s.loading, s.tryAgain, s.hello(''), s.hello('X1'), s.callClinic('X1'),
  s.otpTitle, s.otpExplain('X1'), s.sendCode, s.resendCode, s.codeSent('sms'), s.codeSent('whatsapp'), s.enterCode, s.verify,
  s.yourAppointment, s.withDentist('X1'), s.confirm, s.reschedule, s.cancel, s.cancelAsk, s.yesCancel, s.keep,
  s.rescheduleRequested, s.cannotChange,
  for (final v in AppointmentStatus.values) s.appointmentStatus(v),
  s.yourPlan, s.planIntro, s.visit(71), s.chooseOne, s.recommended, s.total, s.gstIncluded, s.typeName, s.agree,
  s.consentNote(translated: true), s.consentNote(translated: false), s.approve, s.declineAll, s.declineAsk, s.yesDecline,
  s.discountTooBig,
  for (final v in PlanStatus.values) s.planDone(v),
  s.stillNeeded(treatment: true, agreement: false, name: false)!,
  s.stillNeeded(treatment: false, agreement: true, name: true)!,
  s.stillNeeded(treatment: false, agreement: true, name: false)!,
  s.stillNeeded(treatment: false, agreement: false, name: true)!,
  s.yourBills, s.amountDue('X1'), s.nothingDue, s.pay('X1'), s.paid, s.payNote,
  s.yourDocuments, s.noDocuments, s.afterCare('X1'), s.afterCareNote, s.prescriptions, s.bills, s.prescribedBy('X1'),
  s.download, s.downloaded, s.pdfFailed,
  s.homeTitle, s.homeIntro, s.homeLinkTitle, s.homeLinkText, s.homeFooter,
];

void main() {
  final telugu = RegExp('[\u0C00-\u0C7F]');
  final devanagari = RegExp('[\u0900-\u097F]');

  test('every text exists in Telugu and Hindi, in its own letters, with the same values filled in', () {
    final en = texts(const S(Lang.en));
    final te = texts(const S(Lang.te));
    final hi = texts(const S(Lang.hi));
    for (final (i, text) in en.indexed) {
      expect(te[i], allOf(contains(telugu), isNot(contains(devanagari))), reason: text);
      expect(hi[i], allOf(contains(devanagari), isNot(contains(telugu))), reason: text);
      for (final value in ['X1', '71', 'WhatsApp', 'SMS', 'PDF', 'Razorpay', 'UPI']) {
        expect(te[i].contains(value), text.contains(value), reason: '"$value" in: $text');
      }
    }
  });

  test('dates in Telugu', () {
    const s = S(Lang.te);
    expect(s.date(DateTime(2026, 12, 9)), 'బుధ 9 డిసెం 2026');
    expect({for (var d = 1; d <= 7; d++) s.date(DateTime(2026, 12, d)).split(' ').first}, hasLength(7));
    expect({for (var m = 1; m <= 12; m++) s.date(DateTime(2026, m)).split(' ')[2]}, hasLength(12));
  });

  test('an unknown language code opens the page in English', () {
    expect(Lang.of('te'), Lang.te);
    expect(Lang.of('kn'), Lang.en);
    expect(Lang.of(null), Lang.en);
  });
}
