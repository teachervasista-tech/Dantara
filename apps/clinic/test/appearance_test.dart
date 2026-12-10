import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'ux_test.dart' show pump, tap, phone;

void main() {
  testWidgets('Settings switches between light, dark and the same as the device', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    addTearDown(() => appThemeMode.value = ThemeMode.system);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(tester, phone);
    Brightness shown() => Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

    await tap(tester, find.text('More').first);
    await tap(tester, find.text('Settings').last);
    expect(shown(), Brightness.light);

    await tap(tester, find.text('Dark'));
    expect(shown(), Brightness.dark);
    expect(find.text('Staff and roles'), findsOneWidget, reason: 'stays on the page');

    await tap(tester, find.text('Light'));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(shown(), Brightness.light, reason: 'the choice wins over the device');

    await tap(tester, find.text('Device'));
    expect(shown(), Brightness.dark);
  });
}
