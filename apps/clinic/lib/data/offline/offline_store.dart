import 'package:shared_preferences/shared_preferences.dart';

/// Key-value storage for the offline cache and outbox. Values are JSON text.
abstract interface class OfflineStore {
  /// The entry holding changes the server has not seen yet. Every other entry
  /// is a copy of something the server has.
  static const outbox = 'outbox';

  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
  Future<Set<String>> keys();

  /// Removes everything this app stored (on sign-out).
  Future<void> clear();
}

class MemoryOfflineStore implements OfflineStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> remove(String key) async => values.remove(key);
  @override
  Future<Set<String>> keys() async => values.keys.toSet();
  @override
  Future<void> clear() async => values.clear();
}

/// Device storage, as plain text: patient data goes through an
/// EncryptedOfflineStore first. Keys are prefixed so [clear] leaves other data alone.
class PrefsOfflineStore implements OfflineStore {
  PrefsOfflineStore({this.prefix = 'dantara.offline.'});
  final String prefix;
  final _prefs = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _prefs.getString('$prefix$key');
  @override
  Future<void> write(String key, String value) => _prefs.setString('$prefix$key', value);
  @override
  Future<void> remove(String key) => _prefs.remove('$prefix$key');
  @override
  Future<Set<String>> keys() async => {
    for (final k in await _prefs.getKeys())
      if (k.startsWith(prefix)) k.substring(prefix.length),
  };
  @override
  Future<void> clear() async {
    final keys = (await _prefs.getKeys()).where((k) => k.startsWith(prefix)).toSet();
    if (keys.isNotEmpty) await _prefs.clear(allowList: keys);
  }
}
