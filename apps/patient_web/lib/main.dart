import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'demo_api.dart';
import 'link_screen.dart';

export 'link_screen.dart' show PatientLinkScreen;

/// Patient pages opened from WhatsApp links: `/p/<token>`. Every call goes
/// through the patient-link edge function, which checks the token (and a
/// one-time code for plans and documents); this app never reads tables directly.
///
/// Build with --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...;
/// without them it runs on demo data (try /p/demo-plan or /p/demo-documents, code 123456).
void main() {
  usePathUrlStrategy(); // /p/<token>, not /#/p/<token>
  installErrorHandlers();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final api = url.isEmpty ? DemoPatientLinkApi() : HttpPatientLinkApi(supabaseUrl: url, publishableKey: key);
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
  Widget build(BuildContext context) => MaterialApp(
        title: 'Dantara',
        theme: DantaraTheme.light(),
        debugShowCheckedModeBanner: false,
        onGenerateRoute: (settings) => MaterialPageRoute(
          builder: (_) => PatientLinkScreen(token: tokenFrom(settings.name), api: api, openUrl: openUrl),
          settings: settings,
        ),
      );
}
