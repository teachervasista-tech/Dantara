import 'dart:async';
import 'dart:convert';

import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthRetryableFetchException;

import '../second_step.dart';
import 'codec.dart';
import 'delegating_repository.dart';
import 'offline_store.dart';

/// What the offline banner shows.
@immutable
class SyncStatus {
  const SyncStatus({this.pending = 0, this.offline = false, this.conflicts = const [], this.syncing = false});

  /// Changes saved on this device that the server has not seen yet.
  final int pending;

  /// The last call to the server failed for lack of a connection.
  final bool offline;

  /// Queued changes the server refused; they were dropped.
  final List<String> conflicts;
  final bool syncing;

  SyncStatus copyWith({int? pending, bool? offline, List<String>? conflicts, bool? syncing}) => SyncStatus(
    pending: pending ?? this.pending,
    offline: offline ?? this.offline,
    conflicts: conflicts ?? this.conflicts,
    syncing: syncing ?? this.syncing,
  );
}

/// True for errors that mean "no connection" rather than "the server said no".
bool isConnectionError(Object e) =>
    e is http.ClientException ||
    e is TimeoutException ||
    e is AuthRetryableFetchException ||
    e.toString().contains('SocketException') ||
    e.toString().contains('Failed host lookup');

/// Keeps the front desk working through a dropped connection.
///
/// Reads of today's appointments, patients and visit notes are cached on the
/// device and served from the cache when the server can't be reached.
/// Appointment status changes, edits to draft visit notes and addenda are
/// queued in an outbox and sent in order when the connection returns:
/// the latest status wins (if the move is still legal), the newest draft
/// replaces older queued saves, and addenda are only ever appended.
/// Everything else goes straight to the server.
class OfflineRepository extends DelegatingRepository {
  OfflineRepository(
    super.inner,
    this.store, {
    this.isOffline = isConnectionError,
    DateTime Function()? clock,
    this.retryEvery = const Duration(seconds: 30),
  }) : _now = clock ?? DateTime.now;

  final OfflineStore store;
  final bool Function(Object error) isOffline;
  final DateTime Function() _now;

  /// How often to retry while changes are pending; null turns retries off.
  final Duration? retryEvery;

  final status = ValueNotifier(const SyncStatus());

  List<Map<String, Object?>>? _outbox;
  Future<void>? _syncing;
  Timer? _retry;

  /// After sign-out nothing more is saved, even if an answer is still on its way.
  var _closed = false;

  Future<List<Map<String, Object?>>> _ops() async {
    if (_outbox != null) return _outbox!;
    final raw = await store.read(OfflineStore.outbox);
    _outbox = raw == null ? [] : (jsonDecode(raw) as List).cast<Map<String, Object?>>();
    status.value = status.value.copyWith(pending: _outbox!.length);
    return _outbox!;
  }

  Future<void> _saveOps() async {
    if (_closed) return;
    final ops = _outbox ?? [];
    if (ops.isEmpty) {
      await store.remove(OfflineStore.outbox);
    } else {
      await store.write(OfflineStore.outbox, jsonEncode(ops));
    }
    status.value = status.value.copyWith(pending: ops.length);
    _scheduleRetry();
  }

  /// Changes waiting to be sent.
  Future<int> pendingCount() async => (await _ops()).length;

  void _scheduleRetry() {
    final every = retryEvery;
    if (every == null) return;
    if ((_outbox ?? const []).isEmpty) {
      _retry?.cancel();
      _retry = null;
    } else {
      _retry ??= Timer.periodic(every, (_) => sync());
    }
  }

  void dispose() {
    _closed = true;
    _retry?.cancel();
    status.dispose();
  }

  void _online() {
    if (!_closed && status.value.offline) status.value = status.value.copyWith(offline: false);
  }

  void _offline() {
    if (!_closed && !status.value.offline) status.value = status.value.copyWith(offline: true);
  }

  void dismissConflicts() => status.value = status.value.copyWith(conflicts: const []);

  /// The change itself is fine: keep it until the connection is back, or until
  /// this person has finished signing in.
  bool _keep(Object e) {
    if (isOffline(e)) {
      _offline();
      return true;
    }
    return isSecondStepError(e);
  }

  /// Calls the server; when it can't be reached, falls back to [cached].
  Future<T> _read<T>(Future<T> Function() remote, Future<T?> Function() cached, Future<void> Function(T) save) async {
    try {
      final value = await remote();
      _online();
      await save(value);
      if (status.value.pending > 0) unawaited(sync());
      return value;
    } catch (e) {
      if (!isOffline(e)) rethrow;
      _offline();
      final value = await cached();
      if (value == null) rethrow;
      return value;
    }
  }

  Future<Map<String, Object?>?> _readJson(String key) async {
    final raw = await store.read(key);
    return raw == null ? null : jsonDecode(raw) as Map<String, Object?>;
  }

  Future<void> _writeJson(String key, Object value) async {
    if (!_closed) await store.write(key, jsonEncode(value));
  }

  static String _dayKey(DateTime d) => 'day.${isoDate(d)}';

  // ------------------------------------------------------------------ reads

  @override
  Future<List<Appointment>> appointmentsOn(DateTime day) async {
    final list = await _read(
      () => inner.appointmentsOn(day),
      () async {
        final j = await _readJson(_dayKey(day));
        return j == null
            ? null
            : [for (final a in (j['items'] as List).cast<Map<String, Object?>>()) appointmentFromJson(a)];
      },
      (list) => _writeJson(_dayKey(day), {
        'items': [for (final a in list) appointmentToJson(a)],
      }),
    );
    return _withPendingStatuses(list);
  }

  Future<List<Appointment>> _withPendingStatuses(List<Appointment> list) async {
    final latest = <String, AppointmentStatus>{};
    for (final op in await _ops()) {
      if (op['type'] == 'status') latest[op['id'] as String] = AppointmentStatus.values.byName(op['next'] as String);
    }
    if (latest.isEmpty) return list;
    return [for (final a in list) latest.containsKey(a.id) ? a.copyWith(status: latest[a.id]) : a];
  }

  @override
  Future<Patient> getPatient(String id) => _read(() => inner.getPatient(id), () async {
    final j = await _readJson('patient.$id');
    return j == null ? null : patientFromJson(j);
  }, (p) => _writeJson('patient.$id', patientToJson(p)));

  @override
  Future<Encounter> encounter(String patientId, String encounterId) async {
    final e = await _read(() => inner.encounter(patientId, encounterId), () async {
      final j = await _readJson('encounter.$encounterId');
      if (j != null) return encounterFromJson(j);
      // Seen only in the patient's list of visits.
      final list = await _readJson('encounters.$patientId');
      final item = (list?['items'] as List?)
          ?.cast<Map<String, Object?>>()
          .where((x) => x['id'] == encounterId)
          .firstOrNull;
      return item == null ? null : encounterFromJson(item);
    }, (e) => _writeJson('encounter.$encounterId', encounterToJson(e)));
    return _withPendingEdits(e);
  }

  @override
  Future<List<Encounter>> encounters(String patientId) async {
    final list = await _read(
      () => inner.encounters(patientId),
      () async {
        final j = await _readJson('encounters.$patientId');
        return j == null
            ? null
            : [for (final e in (j['items'] as List).cast<Map<String, Object?>>()) encounterFromJson(e)];
      },
      (list) => _writeJson('encounters.$patientId', {
        'items': [for (final e in list) encounterToJson(e)],
      }),
    );
    return [for (final e in list) await _withPendingEdits(e)];
  }

  /// Applies queued draft saves and addenda the server hasn't seen yet.
  Future<Encounter> _withPendingEdits(Encounter e) async {
    var out = e;
    for (final op in await _ops()) {
      if (op['encounterId'] != e.id) continue;
      if (op['type'] == 'encounter' && !out.isSigned) {
        out = encounterFromJson(op['encounter'] as Map<String, Object?>);
      } else if (op['type'] == 'addendum') {
        out = out.copyWith(
          addenda: [
            ...out.addenda,
            Addendum(text: op['text'] as String, at: DateTime.parse(op['at'] as String)),
          ],
        );
      }
    }
    return out;
  }

  // ----------------------------------------------------------------- writes

  /// Sends [op] now if possible, otherwise queues it behind earlier changes.
  Future<void> _send(Map<String, Object?> op) async {
    final ops = await _ops();
    if (ops.isEmpty) {
      try {
        await _apply(op);
        _online();
        return;
      } catch (e) {
        if (!_keep(e)) rethrow;
      }
    }
    if (op['type'] == 'encounter') {
      ops.removeWhere((o) => o['type'] == 'encounter' && o['encounterId'] == op['encounterId']);
    }
    ops.add(op);
    await _saveOps();
  }

  @override
  Future<Appointment> setAppointmentStatus(Appointment appointment, AppointmentStatus next) async {
    final updated = appointment.withStatus(next); // throws on an illegal move, online or not
    await _send({
      'type': 'status',
      'id': appointment.id,
      'appointment': appointmentToJson(appointment),
      'next': next.name,
      'label': '${appointment.patientName}: ${appointment.status.name} → ${next.name}',
    });
    await _updateCachedAppointment(updated);
    return updated;
  }

  Future<void> _updateCachedAppointment(Appointment a) async {
    final key = _dayKey(a.startsAt);
    final j = await _readJson(key);
    if (j == null) return;
    final items = [
      for (final x in (j['items'] as List).cast<Map<String, Object?>>()) x['id'] == a.id ? appointmentToJson(a) : x,
    ];
    await _writeJson(key, {'items': items});
  }

  @override
  Future<Encounter> saveEncounter(Encounter encounter) async {
    // A new note needs its id from the server.
    if (encounter.id.isEmpty) return inner.saveEncounter(encounter);
    if (encounter.isSigned) throw StateError('A signed visit note cannot be edited; add an addendum.');
    await _send({
      'type': 'encounter',
      'encounterId': encounter.id,
      'encounter': encounterToJson(encounter),
      'label': 'Visit note draft (${isoDate(encounter.date)})',
    });
    await _writeJson('encounter.${encounter.id}', encounterToJson(encounter));
    return encounter;
  }

  @override
  Future<Encounter> addAddendum(Encounter encounter, String text) async {
    if (text.trim().isEmpty) throw ArgumentError('Write the addendum first.');
    final ops = await _ops();
    if (ops.isEmpty) {
      try {
        final saved = await inner.addAddendum(encounter, text);
        _online();
        return saved;
      } catch (e) {
        if (!_keep(e)) rethrow;
      }
    }
    final at = _now();
    ops.add({
      'type': 'addendum',
      'encounterId': encounter.id,
      'encounter': encounterToJson(encounter),
      'text': text,
      'at': at.toIso8601String(),
      'label': 'Addendum to visit note (${isoDate(encounter.date)})',
    });
    await _saveOps();
    return encounter.copyWith(
      addenda: [
        ...encounter.addenda,
        Addendum(text: text, at: at),
      ],
    );
  }

  // ------------------------------------------------------------------- sync

  Future<void> _apply(Map<String, Object?> op) async {
    switch (op['type']) {
      case 'status':
        final queued = appointmentFromJson(op['appointment'] as Map<String, Object?>);
        final next = AppointmentStatus.values.byName(op['next'] as String);
        try {
          await inner.setAppointmentStatus(queued, next);
        } on StateError {
          // Someone else moved it meanwhile: last write wins if the move is still legal.
          final current = (await inner.appointmentsOn(queued.startsAt)).where((a) => a.id == queued.id).firstOrNull;
          if (current == null) throw StateError('The appointment no longer exists.');
          if (current.status == next) return;
          await inner.setAppointmentStatus(current, next);
        }
      case 'encounter':
        await inner.saveEncounter(encounterFromJson(op['encounter'] as Map<String, Object?>));
      case 'addendum':
        await inner.addAddendum(encounterFromJson(op['encounter'] as Map<String, Object?>), op['text'] as String);
      default:
        throw StateError('Unknown queued change ${op['type']}.');
    }
  }

  /// Sends queued changes in order. Stops at the first connection failure, or
  /// when the second step of signing in is missing;
  /// a change the server refuses is dropped and reported in [status].
  Future<void> sync() => _syncing ??= _drain().whenComplete(() => _syncing = null);

  Future<void> _drain() async {
    final ops = await _ops();
    if (ops.isEmpty) return;
    status.value = status.value.copyWith(syncing: true);
    final conflicts = [...status.value.conflicts];
    try {
      while (ops.isNotEmpty && !_closed) {
        final op = ops.first;
        try {
          await _apply(op);
          _online();
        } catch (e) {
          if (_keep(e)) return;
          conflicts.add('${op['label']} was not saved: ${e is StateError ? e.message : e}');
        }
        ops.removeAt(0);
        await _saveOps();
      }
    } finally {
      if (!_closed) status.value = status.value.copyWith(syncing: false, conflicts: conflicts);
    }
  }

  /// Forgets everything kept on the device (on sign-out).
  Future<void> clearDevice() async {
    _closed = true;
    _outbox = [];
    _retry?.cancel();
    _retry = null;
    status.value = const SyncStatus();
    await store.clear();
  }
}
