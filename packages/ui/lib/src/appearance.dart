import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark, or the same as the device, as chosen on this device. Follows
/// the device until someone chooses. Pass it to MaterialApp's `themeMode`.
final appThemeMode = ValueNotifier(ThemeMode.system);

const _prefsKey = 'dantara.theme_mode';

/// Applies the choice saved on this device. A missing or unreadable one
/// leaves the app following the device.
Future<void> loadThemeMode() async {
  try {
    final saved = await SharedPreferencesAsync().getString(_prefsKey);
    appThemeMode.value = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  } catch (e) {
    debugPrint('Could not read the saved appearance: $e');
  }
}

/// Switches the app to [mode] at once and remembers it on this device.
Future<void> setThemeMode(ThemeMode mode) async {
  appThemeMode.value = mode;
  try {
    await SharedPreferencesAsync().setString(_prefsKey, mode.name);
  } catch (e) {
    debugPrint('Could not save the appearance: $e');
  }
}
