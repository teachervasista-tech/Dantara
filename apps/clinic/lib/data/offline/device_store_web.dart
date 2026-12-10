import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;
import 'package:web/web.dart' as web;

import 'offline_store.dart';

OfflineStore openDeviceStore() => TabOfflineStore();

/// Null: Supabase's own storage, so staff stay signed in between visits.
LocalStorage? openSessionStorage(String supabaseUrl) => null;

/// A browser has no safe place for a key, so no patient data is left in it:
/// saved copies live in memory only. Changes waiting to be sent also go to the
/// tab's own storage, so a reload does not lose them; they go when the tab is
/// closed, and the browser asks first.
class TabOfflineStore implements OfflineStore {
  TabOfflineStore({OfflineStore? old}) : _old = old ?? PrefsOfflineStore();

  /// Where earlier versions kept everything, in plain text.
  final OfflineStore _old;
  static const _name = 'dantara.offline.outbox';
  final _memory = MemoryOfflineStore();
  late final Future<void> _ready = _load();
  late final JSFunction _ask = ((web.BeforeUnloadEvent e) {
    e.preventDefault();
    e.returnValue = 'unsent'; // Older browsers; the text itself is never shown.
  }).toJS;

  Future<void> _load() async {
    try {
      final waiting = web.window.sessionStorage.getItem(_name) ?? await _old.read(OfflineStore.outbox);
      if (waiting != null) await _save(waiting);
      await _old.clear();
    } catch (e) {
      debugPrint('Could not read the changes waiting in this tab: ${e.runtimeType}');
    }
  }

  Future<void> _save(String waiting) async {
    await _memory.write(OfflineStore.outbox, waiting);
    web.window.addEventListener('beforeunload', _ask);
    try {
      web.window.sessionStorage.setItem(_name, waiting);
    } catch (e) {
      debugPrint('Changes are kept in memory only: ${e.runtimeType}');
    }
  }

  void _forget() {
    web.window.removeEventListener('beforeunload', _ask);
    web.window.sessionStorage.removeItem(_name);
  }

  @override
  Future<String?> read(String key) async {
    await _ready;
    return _memory.read(key);
  }

  @override
  Future<void> write(String key, String value) async {
    await _ready;
    await (key == OfflineStore.outbox ? _save(value) : _memory.write(key, value));
  }

  @override
  Future<void> remove(String key) async {
    await _ready;
    if (key == OfflineStore.outbox) _forget();
    await _memory.remove(key);
  }

  @override
  Future<Set<String>> keys() async {
    await _ready;
    return _memory.keys();
  }

  @override
  Future<void> clear() async {
    await _ready;
    _forget();
    await _memory.clear();
  }
}
