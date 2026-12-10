import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    appThemeMode.value = ThemeMode.system;
  });

  test('follows the device until someone chooses, then remembers the choice', () async {
    await loadThemeMode();
    expect(appThemeMode.value, ThemeMode.system);
    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await setThemeMode(mode);
      appThemeMode.value = mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark; // As after closing the app.
      await loadThemeMode();
      expect(appThemeMode.value, mode);
    }
  });

  test('a choice we do not know, or storage that fails, never stops the app', () async {
    await SharedPreferencesAsync().setString('dantara.theme_mode', 'sepia');
    await loadThemeMode();
    expect(appThemeMode.value, ThemeMode.system);

    SharedPreferencesAsyncPlatform.instance = _Blocked();
    await loadThemeMode();
    await setThemeMode(ThemeMode.dark);
    expect(appThemeMode.value, ThemeMode.dark, reason: 'still applies for this visit');
  });
}

/// A browser that refuses to store anything.
base class _Blocked extends SharedPreferencesAsyncPlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('storage is blocked');
}
