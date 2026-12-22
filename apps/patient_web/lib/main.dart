import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'demo_api.dart';
import 'home_screen.dart';
import 'link_screen.dart';

export 'link_screen.dart' show PatientLinkScreen;

/// Patient pages opened from WhatsApp links: `/p/<token>`. Every call goes
/// through the patient-link edge function, which checks the token (and a
/// one-time code for plans and documents); this app never reads tables directly.
///
/// Build with --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...;
/// without them it runs on demo data (try /p/demo-plan or /p/demo-documents, code 123456).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy(); // /p/<token>, not /#/p/<token>
  installErrorHandlers();
  await loadThemeMode();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final api = url.isEmpty ? DemoPatientLinkApi(names: DemoPatientLinkApi.teluguNames) : HttpPatientLinkApi(supabaseUrl: url, publishableKey: key);
  runApp(PatientWebApp(api: api, openUrl: (u) async {
    await launchUrl(u, webOnlyWindowName: '_self');
  }));
}

class PatientWebApp extends StatelessWidget {
  const PatientWebApp({super.key, required this.api, required this.openUrl});
  final PatientLinkApi api;
  final OpenUrl openUrl;

  /// The token in `/p/<token>`, or null.
  static String? tokenFrom(String? route) {
    final segments = Uri.parse(route ?? '/').pathSegments;
    return segments.length == 2 && segments.first == 'p' && segments[1].isNotEmpty ? segments[1] : null;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: appThemeMode,
        builder: (context, themeMode, _) => MaterialApp(
          title: 'Dantara',
          theme: DantaraTheme.light(),
          darkTheme: DantaraTheme.dark(),
          themeMode: themeMode,
          debugShowCheckedModeBanner: false,
          // One page per link. The default would also open "/" and "/p" under
          // it, which put a back arrow on the page leading to an empty one.
          onGenerateInitialRoutes: (route) => [_page(RouteSettings(name: route))],
          onGenerateRoute: _page,
        ),
      );

  Route<void> _page(RouteSettings settings) => MaterialPageRoute(
        builder: (_) => switch (tokenFrom(settings.name)) {
          final token? => PatientLinkScreen(token: token, api: api, openUrl: openUrl),
          // The bare address, e.g. from a staff confirmation email: say what the site is.
          null => const HomeScreen(),
        },
        settings: settings,
      );
}
