import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers, in this browser only, the key the server gave it for entering
/// the one-time code, so the patient is not asked again for [life]. The server
/// decides whether a key still works; this only keeps old ones from piling up.
///
/// Links are stored as hashes: the saved data does not reveal any link.
class UnlockStore {
  UnlockStore({this.clock = DateTime.now});
  final DateTime Function() clock;

  static const prefsKey = 'dantara.link_unlocks';
  static const life = Duration(hours: 24);

  /// Used when the browser refuses storage, as some private windows do.
  Map<String, Object?> _memory = {};

  static String _id(String token) => sha256.convert(utf8.encode(token)).toString();

  Future<Map<String, Object?>> _load() async {
    var all = _memory;
    try {
      final saved = await SharedPreferencesAsync().getString(prefsKey);
      if (saved != null) all = {..._memory, ...(jsonDecode(saved) as Map).cast<String, Object?>()};
    } catch (e) {
      debugPrint('Could not read the saved unlocks: $e');
    }
    final now = clock().millisecondsSinceEpoch;
    return {
      for (final MapEntry(:key, :value) in all.entries)
        if (value case {'key': String _, 'until': final int until} when until > now) key: value,
    };
  }

  Future<void> _save(Map<String, Object?> all) async {
    _memory = all;
    try {
      await SharedPreferencesAsync().setString(prefsKey, jsonEncode(all));
    } catch (e) {
      debugPrint('Could not save the unlock: $e');
    }
  }

  /// The key for the link with [token], or null when the code is needed.
  Future<String?> read(String token) async => switch ((await _load())[_id(token)]) {
        {'key': final String key} => key,
        _ => null,
      };

  Future<void> write(String token, String key) async =>
      _save({...await _load(), _id(token): {'key': key, 'until': clock().add(life).millisecondsSinceEpoch}});

  Future<void> forget(String token) async => _save({...await _load()}..remove(_id(token)));
}
