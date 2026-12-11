import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/demo_repository.dart';
import 'data/offline/device_store.dart';
import 'data/providers.dart';
import 'data/second_step.dart';
import 'features/auth/auth_gate.dart';
import 'l10n/l10n.dart';
import 'router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandlers();
  await loadAppLanguage();
  await loadThemeMode();
  if (AppConfig.demoMode) {
    runApp(
      ProviderScope(overrides: [repositoryProvider.overrideWithValue(DemoRepository())], child: const DantaraApp()),
    );
  } else {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
      httpClient: SecondStepClient(http.Client(), secondStep.needed.call),
      authOptions: FlutterAuthClientOptions(localStorage: openSessionStorage(AppConfig.supabaseUrl)),
    );
    // No ProviderScope here: AuthGate gives each signed-in session its own (SessionScope).
    runApp(const _GatedApp());
  }
}

class _GatedApp extends StatelessWidget {
  const _GatedApp();
  @override
  Widget build(BuildContext context) => LanguageScope(
    builder: (context, locale) => ValueListenableBuilder(
      valueListenable: appThemeMode,
      builder: (context, themeMode, _) => MaterialApp(
        title: 'Dantara',
        locale: locale,
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        theme: DantaraTheme.light(),
        darkTheme: DantaraTheme.dark(),
        themeMode: themeMode,
        debugShowCheckedModeBanner: false,
        home: const AuthGate(child: DantaraApp()),
      ),
    ),
  );
}

class DantaraApp extends StatefulWidget {
  const DantaraApp({super.key});
  @override
  State<DantaraApp> createState() => _DantaraAppState();
}

class _DantaraAppState extends State<DantaraApp> {
  final _router = buildRouter();

  @override
  Widget build(BuildContext context) => LanguageScope(
    builder: (context, locale) => ValueListenableBuilder(
      valueListenable: appThemeMode,
      builder: (context, themeMode, _) => MaterialApp.router(
        title: 'Dantara',
        locale: locale,
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        theme: DantaraTheme.light(),
        darkTheme: DantaraTheme.dark(),
        themeMode: themeMode,
        debugShowCheckedModeBanner: false,
        routerConfig: _router,
      ),
    ),
  );
}
