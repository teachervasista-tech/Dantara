/// Build-time configuration, passed with --dart-define:
///
/// ```sh
/// flutter run -d chrome \
///   --dart-define=SUPABASE_URL=https://YOUR-REF.supabase.co \
///   --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR-PUBLISHABLE-KEY
/// ```
///
/// Without these, the app runs in demo mode on in-memory sample data.
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static bool get demoMode => supabaseUrl.isEmpty || supabasePublishableKey.isEmpty;
}
