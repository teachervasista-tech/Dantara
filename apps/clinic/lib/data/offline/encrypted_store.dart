import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart';

import 'offline_store.dart';

/// The system's safe place for small secrets: Keystore on Android, the
/// user's data protection on Windows.
abstract interface class SecretStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
  Future<void> delete(String name);
}

class SystemSecretStore implements SecretStore {
  const SystemSecretStore();
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String name) => _storage.read(key: name);
  @override
  Future<void> write(String name, String value) => _storage.write(key: name, value: value);
  @override
  Future<void> delete(String name) => _storage.delete(key: name);
}

/// Encrypts everything (AES-256-GCM) before it reaches [disk]. The key is made
/// on this device, kept in [secrets] and thrown away on sign-out.
///
/// When the system has no working secret store, nothing is written to the disk:
/// the data lives in memory until the app closes.
class EncryptedOfflineStore implements OfflineStore {
  EncryptedOfflineStore(this.disk, this.secrets);

  final OfflineStore disk;
  final SecretStore secrets;

  static const keyName = 'dantara.offline.key';
  static const _mark = 'v1.';

  final _random = Random.secure();
  final _memory = MemoryOfflineStore();
  Future<Uint8List?>? _key;
  Future<void> _tail = Future.value();

  /// One change at a time, so a save that started before sign-out cannot land
  /// after it.
  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// The key, or null when it can only be kept in memory.
  Future<Uint8List?> _open() => _key ??= () async {
    try {
      final saved = await secrets.read(keyName);
      var key = saved == null ? null : base64Decode(saved);
      if (key == null || key.length != 32) {
        key = _bytes(32);
        await secrets.write(keyName, base64Encode(key));
      }
      await _encryptOldData(key);
      return key;
    } catch (e) {
      debugPrint('No safe place for the key, keeping offline data in memory: ${e.runtimeType}');
      return null;
    }
  }();

  /// Earlier versions saved plain text. Changes waiting to be sent are kept;
  /// the rest is only a copy of what the server has.
  Future<void> _encryptOldData(Uint8List key) async {
    for (final name in await disk.keys()) {
      final value = await disk.read(name);
      if (value == null || value.startsWith(_mark)) continue;
      if (name == OfflineStore.outbox) {
        await disk.write(name, _encrypt(key, name, value));
      } else {
        await disk.remove(name);
      }
    }
  }

  Uint8List _bytes(int n) => Uint8List.fromList([for (var i = 0; i < n; i++) _random.nextInt(256)]);

  /// [name] is authenticated too, so one entry cannot be passed off as another.
  GCMBlockCipher _cipher(bool encrypt, Uint8List key, Uint8List nonce, String name) =>
      GCMBlockCipher(AESEngine())..init(encrypt, AEADParameters(KeyParameter(key), 128, nonce, utf8.encode(name)));

  String _encrypt(Uint8List key, String name, String value) {
    final nonce = _bytes(12);
    final sealed = _cipher(true, key, nonce, name).process(utf8.encode(value));
    return '$_mark${base64Encode([...nonce, ...sealed])}';
  }

  String _decrypt(Uint8List key, String name, String value) {
    final bytes = base64Decode(value.substring(_mark.length));
    final nonce = Uint8List.sublistView(bytes, 0, 12);
    return utf8.decode(_cipher(false, key, nonce, name).process(Uint8List.sublistView(bytes, 12)));
  }

  @override
  Future<String?> read(String key) => _inTurn(() async {
    final secret = await _open();
    if (secret == null) return _memory.read(key);
    final value = await disk.read(key);
    if (value == null) return null;
    try {
      if (!value.startsWith(_mark)) throw const FormatException('not encrypted');
      return _decrypt(secret, key, value);
    } catch (e) {
      // Changed, or written with a key this device no longer has.
      debugPrint('Dropped saved data that could not be read: ${e.runtimeType}');
      await disk.remove(key);
      return null;
    }
  });

  @override
  Future<void> write(String key, String value) => _inTurn(() async {
    final secret = await _open();
    await (secret == null ? _memory.write(key, value) : disk.write(key, _encrypt(secret, key, value)));
  });

  @override
  Future<void> remove(String key) => _inTurn(() async {
    await _memory.remove(key);
    await disk.remove(key);
  });

  @override
  Future<Set<String>> keys() => _inTurn(() async => {...await _memory.keys(), ...await disk.keys()});

  @override
  Future<void> clear() => _inTurn(() async {
    _key = null;
    await _memory.clear();
    try {
      await disk.clear();
    } finally {
      // Without its key, anything the disk still holds is unreadable.
      try {
        await secrets.delete(keyName);
      } catch (e) {
        debugPrint('Could not delete the key: ${e.runtimeType}');
      }
    }
  });
}
