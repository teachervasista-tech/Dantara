@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/offline/encrypted_store.dart';
import 'package:dantara_clinic/data/offline/offline_repository.dart';
import 'package:dantara_clinic/data/offline/offline_store.dart';
import 'package:dantara_clinic/data/offline/secure_session.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'offline_test.dart' show FlakyRepository, now;

class FakeSecrets implements SecretStore {
  final values = <String, String>{};
  var broken = false;

  void _check() {
    if (broken) throw StateError('no keystore');
  }

  @override
  Future<String?> read(String name) async {
    _check();
    return values[name];
  }

  @override
  Future<void> write(String name, String value) async {
    _check();
    values[name] = value;
  }

  @override
  Future<void> delete(String name) async {
    _check();
    values.remove(name);
  }
}

void main() {
  late MemoryOfflineStore disk;
  late FakeSecrets secrets;
  EncryptedOfflineStore open() => EncryptedOfflineStore(disk, secrets);

  setUp(() {
    disk = MemoryOfflineStore();
    secrets = FakeSecrets();
  });

  group('patient data', () {
    test('is unreadable on the disk and comes back after a restart', () async {
      const text = '{"name":"Asha Rao","హిందీ":"आशा"}';
      await open().write('patient.1', text);
      expect(disk.values['patient.1'], isNot(contains('Asha')));
      expect(
        utf8.decode(base64Decode(disk.values['patient.1']!.substring(3)), allowMalformed: true),
        isNot(contains('Asha')),
      );
      expect(await open().read('patient.1'), text);
      expect(await open().keys(), {'patient.1'});
    });

    test('the same text is never saved the same way twice', () async {
      final store = open();
      await store.write('a', 'same');
      final first = disk.values['a'];
      await store.write('a', 'same');
      expect(disk.values['a'], isNot(first));
    });

    test('data that was changed, swapped or left without its key is dropped', () async {
      final store = open();
      await store.write('a', 'one');
      await store.write('b', 'two');
      disk.values['a'] = disk.values['b']!;
      expect(await store.read('a'), isNull, reason: 'an entry belongs to its name');
      expect(disk.values, isNot(contains('a')));

      final b = disk.values['b']!;
      disk.values['b'] = '${b.substring(0, 10)}${b[10] == 'A' ? 'B' : 'A'}${b.substring(11)}';
      expect(await store.read('b'), isNull, reason: 'changed');

      disk.values['c'] = '{"planted":true}';
      expect(await store.read('c'), isNull, reason: 'plain text is not trusted');

      await store.write('d', 'three');
      secrets.values.clear();
      expect(await open().read('d'), isNull, reason: 'the key is gone');
    });

    test('sign-out removes the data and the key', () async {
      final store = open();
      await store.write('a', 'one');
      final key = secrets.values[EncryptedOfflineStore.keyName];
      await store.clear();
      expect(disk.values, isEmpty);
      expect(secrets.values, isEmpty);
      await store.write('a', 'two');
      expect(
        secrets.values[EncryptedOfflineStore.keyName],
        allOf(isNotNull, isNot(key)),
        reason: 'a new key for the next person',
      );
    });

    test('a save that began before sign-out does not outlive it', () async {
      final store = open();
      unawaited(store.write('a', 'one'));
      await store.clear();
      await store.keys();
      expect(disk.values, isEmpty);
    });

    test('plain text from an earlier version: waiting changes are kept encrypted, copies are deleted', () async {
      disk.values.addAll({'outbox': '[{"type":"status"}]', 'patient.1': '{"fullName":"Asha Rao"}'});
      final store = open();
      expect(await store.read('outbox'), '[{"type":"status"}]');
      expect(disk.values.keys, ['outbox']);
      expect(disk.values['outbox'], isNot(contains('status')));
    });

    test('with no safe place for the key, nothing reaches the disk', () async {
      secrets.broken = true;
      final store = open();
      await store.write('patient.1', 'Asha Rao');
      expect(disk.values, isEmpty);
      expect(await store.read('patient.1'), 'Asha Rao', reason: 'kept until the app closes');
      await store.clear();
      expect(await store.read('patient.1'), isNull);
    });

    test('a busy day saves quickly', () async {
      final store = open();
      await store.write('warm', 'up');
      final text = 'x' * 100000; // About 200 appointments.
      final watch = Stopwatch()..start();
      await store.write('day', text);
      expect(await store.read('day'), text);
      expect(watch.elapsedMilliseconds, lessThan(2000));
    });

    test('the offline outbox works through it, and survives a restart', () async {
      final server = FlakyRepository(DemoRepository(today: now));
      var repo = OfflineRepository(server, open(), clock: () => now, retryEvery: null);
      final booked = (await repo.appointmentsOn(now)).firstWhere((a) => a.status == AppointmentStatus.booked);
      server.down = true;
      await repo.setAppointmentStatus(booked, AppointmentStatus.arrived);
      expect(disk.values.values.join(), isNot(contains(booked.patientName)));

      repo = OfflineRepository(server, open(), clock: () => now, retryEvery: null);
      expect(await repo.pendingCount(), 1);
      server.down = false;
      await repo.sync();
      expect(
        (await server.demo.appointmentsOn(now)).firstWhere((a) => a.id == booked.id).status,
        AppointmentStatus.arrived,
      );
    });

    test('an answer that arrives after sign-out is not saved', () async {
      final server = _SlowRepository(DemoRepository(today: now));
      final repo = OfflineRepository(server, open(), clock: () => now, retryEvery: null);
      final asha = (await server.searchPatients('Asha')).first;
      final reading = repo.getPatient(asha.id);
      unawaited(repo.clearDevice());
      repo.dispose();
      server.answer.complete();
      await reading;
      await Future<void>.delayed(Duration.zero);
      expect(disk.values, isEmpty);
    });
  });

  group('sign-in', () {
    const name = 'sb-abc-auth-token';
    SecureSessionStorage session() => SecureSessionStorage(supabaseUrl: 'https://abc.supabase.co', secrets: secrets);

    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('is kept in the secret store only', () async {
      final s = session();
      await s.initialize();
      expect(await s.hasAccessToken(), isFalse);
      await s.persistSession('token');
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

      final next = session();
      await next.initialize();
      expect(await next.accessToken(), 'token');
      await next.removePersistedSession();
      expect(await next.hasAccessToken(), isFalse);
      expect(secrets.values, isEmpty);
    });

    test('from an earlier version is moved, so nobody signs in again', () async {
      SharedPreferences.setMockInitialValues({name: 'old token'});
      final s = session();
      await s.initialize();
      expect(await s.accessToken(), 'old token');
      expect(secrets.values[name], 'old token');
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    test('lasts until the app closes when there is no secret store', () async {
      secrets.broken = true;
      final s = session();
      await s.initialize();
      await s.persistSession('token');
      expect(await s.accessToken(), 'token');
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      await s.removePersistedSession();
      expect(await s.hasAccessToken(), isFalse);
    });
  });
}

class _SlowRepository extends FlakyRepository {
  _SlowRepository(super.inner);
  final answer = Completer<void>();

  @override
  Future<Patient> getPatient(String id) async {
    await answer.future;
    return super.getPatient(id);
  }
}
