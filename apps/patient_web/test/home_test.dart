import 'package:dantara_patient_web/demo_api.dart';
import 'package:dantara_patient_web/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder key(String k) => find.byKey(Key(k));

Future<void> openSite(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(PatientWebApp(api: DemoPatientLinkApi(), openUrl: (_) async {}));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the bare address shows the home page, not an error', (tester) async {
    await openSite(tester);
    expect(key('home-title'), findsOneWidget);
    expect(find.text('Your dental clinic, on your phone'), findsOneWidget);
    expect(find.text('Got a message from your clinic?'), findsOneWidget);
    expect(find.textContaining('Vasista Technologies'), findsOneWidget);
    expect(find.textContaining('Please open the link'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the home page reads in Telugu and Hindi', (tester) async {
    await openSite(tester);
    await tester.tap(key('lang'));
    await tester.pumpAndSettle();
    await tester.tap(key('lang-te').last);
    await tester.pumpAndSettle();
    expect(find.text('మీ డెంటల్ క్లినిక్, మీ ఫోన్‌లో'), findsOneWidget);

    await tester.tap(key('lang'));
    await tester.pumpAndSettle();
    await tester.tap(key('lang-hi').last);
    await tester.pumpAndSettle();
    expect(find.text('आपका डेंटल क्लिनिक, आपके फ़ोन पर'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
