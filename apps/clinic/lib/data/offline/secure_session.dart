import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

import 'encrypted_store.dart';

/// Keeps staff signed in on this device with the session in the system's
/// secret store. Whoever holds the session can read patients from the server,
/// so it needs the same care as the patients themselves.
///
/// Without a working secret store, staff stay signed in until the app closes.
class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({required String supabaseUrl, this.secrets = const SystemSecretStore()})
    : name = 'sb-${Uri.parse(supabaseUrl).host.split('.').first}-auth-token';

  final SecretStore secrets;

  /// The same name Supabase uses for its own, unencrypted, copy.
  final String name;
  String? _session;

  @override
  Future<void> initialize() async {
    try {
      _session = await secrets.read(name);
    } catch (e) {
      debugPrint('Could not read the saved sign-in: ${e.runtimeType}');
    }
    await _moveOldSession();
  }

  /// Earlier versions left the session in plain text: move it, so nobody has
  /// to sign in again, and delete that copy.
  Future<void> _moveOldSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final old = prefs.getString(name);
      if (old == null) return;
      if (_session == null) await persistSession(old);
      await prefs.remove(name);
    } catch (e) {
      debugPrint('Could not move the old sign-in: ${e.runtimeType}');
    }
  }

  @override
  Future<bool> hasAccessToken() async => _session != null;

  @override
  Future<String?> accessToken() async => _session;

  @override
  Future<void> persistSession(String persistSessionString) async {
    _session = persistSessionString;
    try {
      await secrets.write(name, persistSessionString);
    } catch (e) {
      debugPrint('Could not save the sign-in: ${e.runtimeType}');
    }
  }

  @override
  Future<void> removePersistedSession() async {
    _session = null;
    try {
      await secrets.delete(name);
    } catch (e) {
      debugPrint('Could not delete the saved sign-in: ${e.runtimeType}');
    }
  }
}
