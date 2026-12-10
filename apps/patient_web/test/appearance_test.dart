import 'package:dantara_patient_web/demo_api.dart';
import 'package:dantara_patient_web/main.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('the patient can switch the page to dark and back', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    addTearDown(() => appThemeMode.value = ThemeMode.system);
    tester.view.physicalSize = const Size(320, 700); // The narrowest phones.
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.defaultRouteNameTestValue = '/p/demo-appointment';
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(PatientWebApp(api: DemoPatientLinkApi(), openUrl: (_) async {}));
    await tester.pumpAndSettle();
    Brightness shown() => Theme.of(tester.element(find.byType(Scaffold))).brightness;
    Future<void> choose(ThemeMode mode) async {
      await tester.tap(find.byKey(const Key('appearance')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('appearance-${mode.name}')));
      await tester.pumpAndSettle();
    }

    expect(find.text('Hello Asha'), findsOneWidget);
    expect(shown(), Brightness.light);
    await choose(ThemeMode.dark);
    expect(shown(), Brightness.dark);
    expect(find.text('Hello Asha'), findsOneWidget, reason: 'the page is not loaded again');
    await choose(ThemeMode.light);
    expect(shown(), Brightness.light);
  });
}
