import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'strings.dart';
import 'strings_en.dart';

export 'core_texts.dart';
export 'strings.dart';

/// The languages of the staff app, each named in its own letters.
enum AppLanguage {
  en('English'),
  te('తెలుగు');

  const AppLanguage(this.label);
  final String label;
}

/// The staff app's texts in the language chosen on this device.
///
/// Not tied to a [BuildContext], so messages and labels made outside widgets
/// follow the choice too. [LanguageScope] redraws everything when it changes.
L10n get tr => _tr;
L10n _tr = L10nEn();

/// The language of this device. English until staff choose another.
final appLanguage = ValueNotifier(AppLanguage.en);

const _prefsKey = 'dantara.staff_language';

/// Applies the language saved on this device. A missing or unreadable choice
/// leaves the app in English.
Future<void> loadAppLanguage() async {
  try {
    final saved = await SharedPreferencesAsync().getString(_prefsKey);
    _apply(AppLanguage.values.asNameMap()[saved] ?? AppLanguage.en);
  } catch (e) {
    debugPrint('Could not read the saved language: $e');
  }
}

/// Switches the app to [language] and remembers it on this device.
Future<void> setAppLanguage(AppLanguage language) async {
  _apply(language);
  try {
    await SharedPreferencesAsync().setString(_prefsKey, language.name);
  } catch (e) {
    debugPrint('Could not save the language: $e');
  }
}

void _apply(AppLanguage language) {
  final locale = Locale(language.name);
  // Loads the day and month names before anything asks DateFormat for them.
  GlobalMaterialLocalizations.delegate.load(locale);
  Intl.defaultLocale = language.name;
  // Times read "5:00 PM" in every language, as on the patient pages.
  DateFormat('a', language.name).dateSymbols.AMPMS = const ['AM', 'PM'];
  _tr = lookupL10n(locale);
  appLanguage.value = language;
}

/// Builds an app in the chosen language and redraws all of it on a change,
/// keeping the page, scroll positions and anything already typed.
class LanguageScope extends StatefulWidget {
  const LanguageScope({super.key, required this.builder});
  final Widget Function(BuildContext context, Locale locale) builder;

  @override
  State<LanguageScope> createState() => _LanguageScopeState();
}

class _LanguageScopeState extends State<LanguageScope> {
  @override
  void initState() {
    super.initState();
    appLanguage.addListener(_redraw);
  }

  @override
  void dispose() {
    appLanguage.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    setState(() {});
    // `tr` is not an inherited widget, and const widgets skip rebuilds.
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, Locale(appLanguage.value.name));
}
