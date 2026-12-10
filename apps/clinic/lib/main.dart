import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'data/demo_repository.dart';
import 'data/providers.dart';
import 'features/auth/auth_gate.dart';
import 'router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandlers();
  if (AppConfig.demoMode) {
    runApp(
      ProviderScope(overrides: [repositoryProvider.overrideWithValue(DemoRepository())], child: const DantaraApp()),
    );
  } else {
    await Supabase.initialize(url: AppConfig.supabaseUrl, publishableKey: AppConfig.supabasePublishableKey);
    // No ProviderScope here: AuthGate gives each signed-in session its own (SessionScope).
    runApp(const _GatedApp());
  }
}

class _GatedApp extends StatelessWidget {
  const _GatedApp();
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Dantara',
    theme: DantaraTheme.light(),
    darkTheme: DantaraTheme.dark(),
    debugShowCheckedModeBanner: false,
    home: const AuthGate(child: DantaraApp()),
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
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Dantara',
    theme: DantaraTheme.light(),
    darkTheme: DantaraTheme.dark(),
    debugShowCheckedModeBanner: false,
    routerConfig: _router,
  );
}
