import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_patient_web/api.dart';
import 'package:dantara_patient_web/demo_api.dart';
import 'package:dantara_patient_web/link_screen.dart';
import 'package:dantara_patient_web/main.dart' show PatientWebApp;
import 'package:dantara_patient_web/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final now = DateTime(2026, 12, 8, 10, 40);

class Harness {
  final api = DemoPatientLinkApi(now: now);
  final opened = <Uri>[];
}

Future<Harness> open(WidgetTester tester, String? token, {Lang lang = Lang.en, Size size = const Size(400, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = Harness();
  await tester.pumpWidget(MaterialApp(
    home: PatientLinkScreen(token: token, api: h.api, openUrl: (u) async => h.opened.add(u), clock: () => now, lang: lang),
  ));
  await tester.pumpAndSettle();
  return h;
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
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

    expect(tester.widget<FilledButton>(find.byKey(const Key('approve-plan'))).onPressed, isNull);
    expect(find.byKey(const Key('consent-text')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('agree')));
    await tester.enterText(find.byKey(const Key('signed-name')), 'Asha Rao');
    await tester.pumpAndSettle();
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
    await tester.tap(find.byKey(const Key('lang')));
    await tester.pumpAndSettle();
    expect(find.text('Confirm'), findsOneWidget);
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
      expect(sent.body, contains('"version":2'));
    });
  });
}
