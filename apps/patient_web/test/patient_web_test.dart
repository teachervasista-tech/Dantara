import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_patient_web/api.dart';
import 'package:dantara_patient_web/demo_api.dart';
import 'package:dantara_patient_web/link_screen.dart';
import 'package:dantara_patient_web/main.dart' show PatientWebApp;
import 'package:dantara_patient_web/save_file.dart';
import 'package:dantara_patient_web/strings.dart';
import 'package:dantara_patient_web/unlock_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final now = DateTime(2026, 12, 8, 10, 40);

class Harness {
  Harness([DemoPatientLinkApi? api]) : api = api ?? DemoPatientLinkApi(now: now);
  final DemoPatientLinkApi api;
  final opened = <Uri>[];

  /// Files the page handed to the browser, by name.
  final saved = <String, List<int>>{};
  var failSave = false;

  Future<void> save(String name, List<int> bytes, {String mimeType = 'application/pdf'}) async {
    if (failSave) throw StateError('disk full');
    saved[name] = bytes;
  }

  Widget screen(String? token, {Lang lang = Lang.en, Key? key}) => MaterialApp(
        home: PatientLinkScreen(
          key: key,
          token: token,
          api: api,
          openUrl: (u) async => opened.add(u),
          clock: () => now,
          lang: lang,
          saveFile: save,
          // The built-in PDF font: no font assets to load in tests.
          loadPdfFonts: () async => null,
        ),
      );
}

Future<Harness> open(WidgetTester tester, String? token, {Lang lang = Lang.en, Size size = const Size(400, 900), DemoPatientLinkApi? api}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = Harness(api);
  await tester.pumpWidget(h.screen(token, lang: lang));
  await tester.pumpAndSettle();
  return h;
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Opens the language picker and chooses [code].
Future<void> chooseLanguage(WidgetTester tester, String code) async {
  await tester.tap(find.byKey(const Key('lang')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('lang-$code')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());

  test('the token comes from /p/<token>', () {
    expect(PatientWebApp.tokenFrom('/p/abc123'), 'abc123');
    expect(PatientWebApp.tokenFrom('/'), isNull);
    expect(PatientWebApp.tokenFrom('/p/'), isNull);
    expect(PatientWebApp.tokenFrom('/x/abc'), isNull);
  });

  testWidgets('without a token, asks the patient to use their link', (tester) async {
    await open(tester, null);
    expect(find.textContaining('open the link'), findsOneWidget);
  });

  testWidgets('an expired link says so', (tester) async {
    await open(tester, 'old-token');
    expect(find.textContaining('This link has expired'), findsOneWidget);
  });

  testWidgets('confirm an appointment, then ask for another time', (tester) async {
    await open(tester, 'demo-appointment');
    expect(find.text('Hello Asha'), findsOneWidget);
    expect(find.text('Wed 9 Dec 2026'), findsOneWidget);
    expect(find.text('5:00 PM – 5:45 PM'), findsOneWidget);
    expect(find.text('Zirconia crown · with Dr. Kavya Rao'), findsOneWidget);

    await tester.tap(find.byKey(const Key('appt-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Confirmed. See you then!'), findsOneWidget);
    expect(find.byKey(const Key('appt-confirm')), findsNothing);

    await tester.tap(find.byKey(const Key('appt-reschedule')));
    await tester.pumpAndSettle();
    expect(find.textContaining('They will call you with a new time'), findsOneWidget);
  });

  testWidgets('opening a link shows one page, with no back arrow', (tester) async {
    tester.platformDispatcher.defaultRouteNameTestValue = '/p/demo-appointment';
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(PatientWebApp(api: DemoPatientLinkApi(now: now), openUrl: (_) async {}));
    await tester.pumpAndSettle();
    expect(find.text('Hello Asha'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('cancelling asks first', (tester) async {
    await open(tester, 'demo-appointment');
    await tester.tap(find.byKey(const Key('appt-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.text('Booked — please confirm'), findsOneWidget);
    await tester.tap(find.byKey(const Key('appt-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appt-cancel-yes')));
    await tester.pumpAndSettle();
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.byKey(const Key('appt-reschedule')), findsNothing);
  });

  testWidgets('the plan stays hidden until the one-time code is entered', (tester) async {
    await open(tester, 'demo-plan');
    expect(find.text('Confirm it is you'), findsOneWidget);
    expect(find.textContaining('******3210'), findsOneWidget);
    expect(find.text('Your treatment plan'), findsNothing);

    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otp-field')), '000000');
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();
    expect(find.textContaining('That code is not right'), findsOneWidget);
    expect(find.text('Your treatment plan'), findsNothing);

    await tester.enterText(find.byKey(const Key('otp-field')), DemoPatientLinkApi.code);
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();
    expect(find.text('Your treatment plan'), findsOneWidget);
  });

  Future<Harness> unlockedPlan(WidgetTester tester) async {
    final h = await open(tester, 'demo-plan');
    await h.api.sendOtp('demo-plan');
    await h.api.verifyOtp('demo-plan', DemoPatientLinkApi.code);
    await tester.pumpWidget(MaterialApp(
      home: PatientLinkScreen(key: const ValueKey('unlocked'), token: 'demo-plan', api: h.api, openUrl: (u) async => h.opened.add(u), clock: () => now),
    ));
    await tester.pumpAndSettle();
    return h;
  }

  String totalText(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('plan-total'))).data!;

  testWidgets('choose the implant option, skip whitening, sign and approve', (tester) async {
    final h = await unlockedPlan(tester);
    // Recommended: scaling 1,500 + RCT 6,000 + crown 12,000 + whitening 10,000 + 18% GST 1,800.
    expect(totalText(tester), '₹31,300');

    await tapVisible(tester, find.byKey(const ValueKey('option-36-B')));
    expect(find.text('Implant (fixture + abutment) — 36'), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('item-wht')));
    expect(totalText(tester), '₹32,500', reason: 'scaling + extraction + implant');

    expect(tester.widget<Text>(find.byKey(const Key('total-bar'))).data, '₹32,500', reason: 'stays in view');

    expect(tester.widget<FilledButton>(find.byKey(const Key('approve-plan'))).onPressed, isNull);
    expect(find.text('To approve, tick "I agree" and type your full name.'), findsOneWidget);
    expect(find.byKey(const Key('consent-text')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('agree')));
    expect(find.text('To approve, type your full name.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('signed-name')), 'Asha Rao');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('still-needed')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('approve-plan')));

    expect(find.byKey(const Key('done-message')), findsOneWidget);
    expect(find.textContaining('will book your visits'), findsOneWidget);
    final d = h.api.lastDecision!;
    expect(d.status, PlanStatus.partiallyAccepted);
    expect(d.selection, {'36': 'B'});
    expect(d.acceptedItemIds, {'scl', 'ext', 'imp'});
    expect(d.version, 2);
    expect(h.api.lastSignedName, 'Asha Rao');
  });

  testWidgets('decline the whole plan', (tester) async {
    final h = await unlockedPlan(tester);
    await tapVisible(tester, find.byKey(const Key('decline-plan')));
    await tester.tap(find.byKey(const Key('decline-yes')));
    await tester.pumpAndSettle();
    expect(h.api.lastDecision!.status, PlanStatus.declined);
    expect(find.textContaining('You declined the plan'), findsOneWidget);
  });

  testWidgets('bills: pay what is due on Razorpay', (tester) async {
    final h = await open(tester, 'demo-payment');
    expect(find.text('₹3,500 due'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget, reason: 'the older bill is settled');
    await tester.tap(find.byKey(const ValueKey('pay-DEMO/26-27/00007')));
    await tester.pumpAndSettle();
    expect(h.opened.single, Uri.parse('https://rzp.io/demo/DEMO/26-27/00007'));
  });

  testWidgets('Hindi', (tester) async {
    await open(tester, 'demo-appointment', lang: Lang.hi);
    expect(find.text('नमस्ते Asha'), findsOneWidget);
    expect(find.text('बुध 9 दिस 2026'), findsOneWidget);
    expect(find.text('पुष्टि करें'), findsOneWidget);
    await chooseLanguage(tester, 'en');
    expect(find.text('Confirm'), findsOneWidget);
  });

  testWidgets('opens in the patient\'s language; the picker changes it', (tester) async {
    final h = Harness(DemoPatientLinkApi(now: now, language: 'te', names: DemoPatientLinkApi.teluguNames));
    Widget page(String token) => MaterialApp(
          home: PatientLinkScreen(key: ValueKey(token), token: token, api: h.api, openUrl: (_) async {}, clock: () => now),
        );
    await tester.pumpWidget(page('demo-appointment'));
    await tester.pumpAndSettle();
    expect(find.text('నమస్తే Asha'), findsOneWidget);
    expect(find.text('బుధ 9 డిసెం 2026'), findsOneWidget);
    expect(find.text('కన్ఫర్మ్ చేయండి'), findsOneWidget);
    expect(find.textContaining('జిర్కోనియా క్రౌన్ (క్యాప్) (Zirconia crown)'), findsOneWidget);

    await chooseLanguage(tester, 'hi');
    expect(find.text('नमस्ते Asha'), findsOneWidget);
    expect(find.textContaining('Zirconia crown ·'), findsOneWidget, reason: 'no Hindi name, so English');
    await tester.tap(find.byKey(const Key('appt-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('पुष्टि हो गई। मिलते हैं!'), findsOneWidget, reason: 'the choice stays after the page updates');
  });

  testWidgets('server messages are shown in Telugu', (tester) async {
    await open(tester, 'old-token', lang: Lang.te);
    expect(find.textContaining('ఈ లింక్ గడువు ముగిసింది'), findsOneWidget);
    expect(const S(Lang.te).error('A message we do not know'), 'A message we do not know');
    const tooMany = 'Too many codes or tries today. Please try again tomorrow, or call the clinic.'; // as in otp.ts
    expect(const S(Lang.te).error(tooMany), contains('రేపు'));
    expect(const S(Lang.hi).error(tooMany), contains('कल'));
    // The clinic has not added its Razorpay account.
    expect(const S(Lang.te).error('Online payment is not available. Please pay at the clinic.'), contains('క్లినిక్‌లో'));
    const again = 'Please enter a new code to continue.'; // as in patient-link/index.ts
    expect(const S(Lang.te).error(again), contains('కోడ్'));
    expect(const S(Lang.hi).error(again), contains('कोड'));
  });

  Future<Harness> teluguPlan(WidgetTester tester, {bool approved = false}) async {
    final api = DemoPatientLinkApi(
      now: now,
      language: 'te',
      names: DemoPatientLinkApi.teluguNames,
      consentTranslations: approved ? {'te': (version: 'v1-te', text: 'తెలుగు సమ్మతి')} : const {},
    );
    await api.sendOtp('demo-plan');
    await api.verifyOtp('demo-plan', DemoPatientLinkApi.code);
    final h = Harness(api);
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: PatientLinkScreen(token: 'demo-plan', api: api, openUrl: (_) async {}, clock: () => now),
    ));
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('plan in Telugu: names with the English beneath, and English consent until approved', (tester) async {
    final h = await teluguPlan(tester);
    expect(find.text('పళ్ల క్లీనింగ్, పాలిషింగ్'), findsOneWidget);
    expect(find.text('Scaling & polishing'), findsOneWidget);
    expect(find.textContaining('రూట్ కెనాల్ చికిత్స — 36 (Root canal treatment)'), findsOneWidget, reason: 'in the option too');
    expect(find.text(DemoPatientLinkApi.consentText), findsOneWidget);
    expect(find.textContaining('ఇంగ్లీష్‌లో'), findsOneWidget, reason: 'says why it is in English');

    await tapVisible(tester, find.byKey(const Key('agree')));
    await tester.enterText(find.byKey(const Key('signed-name')), 'Asha Rao');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('approve-plan')));
    expect(h.api.lastConsentVersion, 'v1');
  });

  testWidgets('approved Telugu consent is recorded; changing language asks again', (tester) async {
    final h = await teluguPlan(tester, approved: true);
    expect(find.text('తెలుగు సమ్మతి'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('agree')));
    await tester.enterText(find.byKey(const Key('signed-name')), 'Asha Rao');
    await tester.pumpAndSettle();
    bool agreed() => tester.widget<CheckboxListTile>(find.byKey(const Key('agree'))).value!;
    expect(agreed(), isTrue);

    await chooseLanguage(tester, 'en');
    expect(find.text(DemoPatientLinkApi.consentText), findsOneWidget);
    expect(agreed(), isFalse, reason: 'the patient has not read this wording');
    await chooseLanguage(tester, 'te');
    await tapVisible(tester, find.byKey(const Key('approve-plan')));
    expect(h.api.lastConsentVersion, 'v1-te');
  });

  Future<Harness> unlockedDocuments(WidgetTester tester, {Lang lang = Lang.en, DemoPatientLinkApi? api}) async {
    final h = await open(tester, 'demo-documents', lang: lang, api: api);
    await h.api.sendOtp('demo-documents');
    await h.api.verifyOtp('demo-documents', DemoPatientLinkApi.code);
    await tester.pumpWidget(h.screen('demo-documents', lang: lang, key: const ValueKey('unlocked')));
    await tester.pumpAndSettle();
    return h;
  }

  /// Taps a download button and lets the PDF be made (real async work).
  Future<void> download(WidgetTester tester, String key) async {
    final button = find.byKey(ValueKey('download-$key'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(button);
      await tester.pump();
      // The button is disabled while the PDF is being made.
      for (var i = 0; i < 100 && tester.widget<OutlinedButton>(button).onPressed == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('documents in Telugu: after-care is translated, the PDFs are the same as in English', (tester) async {
    Future<Map<String, int>> sizes(Lang lang) async {
      final h = await unlockedDocuments(
        tester,
        lang: lang,
        api: DemoPatientLinkApi(now: now, names: {'te': {...DemoPatientLinkApi.teluguNames['te']!}}),
      );
      if (lang == Lang.te) {
        expect(find.textContaining('పన్ను తీయడం'), findsOneWidget);
        expect(find.textContaining('గాజ్‌ను'), findsOneWidget);
        expect(find.text('Do not spit, rinse or use a straw for 24 hours.'), findsNothing);
        expect(find.textContaining('క్లినిక్ ఇంగ్లీష్‌లో రాసినది'), findsNothing);
      }
      await download(tester, 'rx-rx1');
      await download(tester, 'bill-inv7');
      await tester.pumpWidget(const SizedBox());
      return h.saved.map((name, bytes) => MapEntry(name, bytes.length));
    }

    final english = await sizes(Lang.en);
    expect(english, hasLength(2));
    expect(await sizes(Lang.te), english);
  });

  testWidgets('documents stay hidden until the one-time code is entered', (tester) async {
    await open(tester, 'demo-documents');
    expect(find.text('Confirm it is you'), findsOneWidget);
    expect(find.text('Your documents'), findsNothing);
    expect(find.textContaining('Simple extraction'), findsNothing);

    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otp-field')), DemoPatientLinkApi.code);
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();
    expect(find.text('Your documents'), findsOneWidget);
  });

  testWidgets('the page says when the code went by SMS because WhatsApp could not reach the patient', (tester) async {
    final h = await open(tester, 'demo-documents');
    expect(find.textContaining('or by SMS if WhatsApp does not reach you'), findsOneWidget);
    h.api.otpChannel = 'sms';
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pumpAndSettle();
    expect(find.text('We could not reach you on WhatsApp, so the code was sent by SMS. It is valid for 10 minutes.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('otp-field')), DemoPatientLinkApi.code);
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();
    expect(find.text('Your documents'), findsOneWidget);
  });

  testWidgets('documents: after-care to read, prescription and bill to download', (tester) async {
    final h = await unlockedDocuments(tester);
    expect(find.text('After your Simple extraction'), findsOneWidget);
    expect(find.text('Mon 7 Dec 2026'), findsWidgets);
    expect(find.text('Do not spit, rinse or use a straw for 24 hours.'), findsOneWidget);
    expect(find.textContaining('Follow what your dentist told you first'), findsOneWidget);
    expect(find.text('By Dr. Kavya Rao'), findsOneWidget);
    expect(find.textContaining('Metronidazole 400 mg · 1 tablet'), findsOneWidget);
    expect(find.text('DEMO/26-27/00007'), findsOneWidget);
    expect(find.text('₹1,300'), findsOneWidget);

    await download(tester, 'rx-rx1');
    expect(h.saved.keys, ['Prescription-2026-12-07.pdf']);
    expect(String.fromCharCodes(h.saved.values.single.take(5)), '%PDF-');
    expect(find.text('Saved to your downloads.'), findsOneWidget);

    await download(tester, 'bill-inv7');
    expect(h.saved.keys, contains('Bill-DEMO-26-27-00007.pdf'), reason: 'slashes are not allowed in file names');
    expect(String.fromCharCodes(h.saved['Bill-DEMO-26-27-00007.pdf']!.take(5)), '%PDF-');
  });

  testWidgets('a download that fails says so and can be tried again', (tester) async {
    final h = await unlockedDocuments(tester);
    h.failSave = true;
    await download(tester, 'rx-rx1');
    expect(find.text('Could not make the PDF. Please try again.'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('download-rx-rx1'))).onPressed, isNotNull);
    expect(h.saved, isEmpty);
  });

  testWidgets('documents with nothing to show yet', (tester) async {
    await unlockedDocuments(tester, api: _NoDocumentsApi());
    expect(find.byKey(const Key('no-documents')), findsOneWidget);
    expect(find.text('Prescriptions'), findsNothing);
  });

  testWidgets('documents in Hindi: the clinic\'s instructions are marked as English', (tester) async {
    await unlockedDocuments(tester, lang: Lang.hi);
    expect(find.text('आपके दस्तावेज़'), findsOneWidget);
    expect(find.text('Simple extraction के बाद'), findsOneWidget);
    expect(find.text('क्लिनिक द्वारा अंग्रेज़ी में लिखा गया:'), findsOneWidget);
    expect(find.text('PDF डाउनलोड करें'), findsNWidgets(2));
  });

  testWidgets('when the unlock has run out, approving goes back to the code', (tester) async {
    final api = _UnlockEndsApi();
    await api.sendOtp('demo-plan');
    await api.verifyOtp('demo-plan', DemoPatientLinkApi.code);
    await open(tester, 'demo-plan', api: api);
    expect(find.text('Scaling & polishing'), findsOneWidget);
    await tapVisible(tester, find.text(const S(Lang.en).declineAll));
    await tapVisible(tester, find.text(const S(Lang.en).yesDecline));
    expect(find.text('Please enter a new code to continue.'), findsOneWidget);
    expect(find.text('Scaling & polishing'), findsNothing);
    expect(find.text('Send code'), findsOneWidget);
  });

  group('the unlock is kept in this browser only', () {
    const locked = '{"purpose":"documents","clinic":{"name":"Smile"},"patient_first_name":"Asha","otp_required":true}';
    late List<http.Request> sent;
    HttpPatientLinkApi api({DateTime? at, int status = 200}) => HttpPatientLinkApi(
          supabaseUrl: 'https://x.supabase.co',
          publishableKey: 'anon',
          unlocks: UnlockStore(clock: () => at ?? now),
          client: MockClient((req) async {
            sent.add(req);
            return http.Response(
              status == 200 ? (req.body.contains('verify_otp') ? locked.replaceFirst('}', '},"unlock_key":"KEY"') : locked) : '{"error":"x"}',
              status,
            );
          }),
        );
    setUp(() => sent = []);

    test('a right code is remembered for that link for a day, across visits', () async {
      await api().verifyOtp('tok', '123456');
      expect(sent.single.body, isNot(contains('unlock')));
      await api().view('tok');
      expect(sent.last.body, '{"token":"tok","unlock":"KEY","action":"view"}');
      await api().view('other');
      expect(sent.last.body, isNot(contains('unlock')), reason: 'another link has its own code');
      await api(at: now.add(const Duration(hours: 25))).view('tok');
      expect(sent.last.body, isNot(contains('unlock')));
    });

    test('the link itself is not written to storage', () async {
      await api().verifyOtp('tok-secret', '123456');
      expect(await SharedPreferencesAsync().getString(UnlockStore.prefsKey), allOf(contains('KEY'), isNot(contains('tok-secret'))));
    });

    test('a key the server refuses is forgotten', () async {
      await api().verifyOtp('tok', '123456');
      await expectLater(api(status: 401).view('tok'), throwsA(isA<LinkException>().having((e) => e.needsCode, 'needsCode', true)));
      await api().view('tok');
      expect(sent.last.body, isNot(contains('unlock')));
    });
  });

  test('downloaded file names keep to safe characters', () {
    expect(safeFileName('Bill-KRM/26-27/00042.pdf'), 'Bill-KRM-26-27-00042.pdf');
    expect(safeFileName('Prescription 2026:12:09.pdf'), 'Prescription-2026-12-09.pdf');
  });

  group('HTTP client', () {
    test('posts the token and action, and reads the page', () async {
      late http.Request sent;
      final api = HttpPatientLinkApi(
        supabaseUrl: 'https://x.supabase.co',
        publishableKey: 'anon',
        client: MockClient((req) async {
          sent = req;
          return http.Response(
            '{"purpose":"appointment","clinic":{"name":"Smile","phone":""},"patient_first_name":"Asha",'
            '"appointment":{"id":"a1","starts_at":"2026-12-09T11:30:00Z","ends_at":"2026-12-09T12:00:00Z","status":"confirmed"}}',
            200,
          );
        }),
      );
      final view = await api.appointmentAction('tok', 'confirm');
      expect(sent.url.toString(), 'https://x.supabase.co/functions/v1/patient-link');
      expect(sent.headers['apikey'], 'anon');
      expect(sent.body, '{"token":"tok","action":"confirm"}');
      expect(view.appointment!.status, AppointmentStatus.confirmed);
    });

    test('server messages become LinkExceptions; 410 is fatal', () async {
      final api = HttpPatientLinkApi(
        supabaseUrl: 'https://x.supabase.co',
        publishableKey: 'anon',
        client: MockClient((_) async => http.Response('{"error":"This link has expired."}', 410)),
      );
      await expectLater(
        api.view('tok'),
        throwsA(isA<LinkException>().having((e) => e.message, 'message', 'This link has expired.').having((e) => e.isFatal, 'fatal', true)),
      );
    });

    test('a plan decision sends the selection, accepted items and the typed name', () async {
      late http.Request sent;
      final api = HttpPatientLinkApi(
        supabaseUrl: 'https://x.supabase.co',
        publishableKey: 'anon',
        client: MockClient((req) async {
          sent = req;
          return http.Response('{"purpose":"plan","clinic":{"name":"Smile"},"patient_first_name":"Asha"}', 200);
        }),
      );
      final d = decidePlan(DemoPatientLinkApi.plan, at: now, selection: {'36': 'B'}, declined: {'wht'});
      await api.decidePlan('tok', d, signedName: ' Asha Rao ');
      expect(sent.body, contains('"selection":{"36":"B"}'));
      expect(sent.body, contains('"signed_name":"Asha Rao"'));
      expect(sent.body, contains('"consent_version":"v1"'));
      expect(sent.body, contains('"version":2'));
    });
  });
}

/// The unlock runs out between reading the plan and deciding on it.
class _UnlockEndsApi extends DemoPatientLinkApi {
  _UnlockEndsApi() : super(now: now);
  var _ended = false;

  @override
  Future<PatientLinkView> view(String token) => _ended ? DemoPatientLinkApi(now: now).view(token) : super.view(token);

  @override
  Future<PatientLinkView> decidePlan(String token, PlanDecision decision, {required String signedName, String consentVersion = 'v1'}) async {
    _ended = true;
    throw const LinkException('Please enter a new code to continue.', status: 401);
  }
}

class _NoDocumentsApi extends DemoPatientLinkApi {
  _NoDocumentsApi() : super(now: now);

  @override
  LinkDocuments get documents => const LinkDocuments(
        clinic: ClinicProfile(clinicName: 'Smile', branchName: 'Main'),
        patient: Patient(id: 'p1', code: 'P1', fullName: 'Asha Rao', phone: ''),
      );
}
