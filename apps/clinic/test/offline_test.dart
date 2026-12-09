import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/offline/codec.dart';
import 'package:dantara_clinic/data/offline/delegating_repository.dart';
import 'package:dantara_clinic/data/offline/offline_repository.dart';
import 'package:dantara_clinic/data/offline/offline_store.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

final now = DateTime(2026, 12, 8, 10, 40);

/// The demo repository behind a switchable "network".
class FlakyRepository extends DelegatingRepository {
  FlakyRepository(DemoRepository super.inner);
  var down = false;
  DemoRepository get demo => inner as DemoRepository;

  Future<T> _net<T>(Future<T> Function() call) {
    if (down) throw http.ClientException('Connection refused');
    return call();
  }

  @override
  Future<List<Appointment>> appointmentsOn(DateTime day) => _net(() => super.appointmentsOn(day));
  @override
  Future<Patient> getPatient(String id) => _net(() => super.getPatient(id));
  @override
  Future<Appointment> setAppointmentStatus(Appointment a, AppointmentStatus next) =>
      _net(() => super.setAppointmentStatus(a, next));
  @override
  Future<Encounter> encounter(String patientId, String encounterId) =>
      _net(() => super.encounter(patientId, encounterId));
  @override
  Future<List<Encounter>> encounters(String patientId) => _net(() => super.encounters(patientId));
  @override
  Future<Encounter> saveEncounter(Encounter e) => _net(() => super.saveEncounter(e));
  @override
  Future<Encounter> addAddendum(Encounter e, String text) => _net(() => super.addAddendum(e, text));
}

void main() {
  late FlakyRepository server;
  late MemoryOfflineStore store;
  late OfflineRepository repo;

  OfflineRepository open() => OfflineRepository(server, store, clock: () => now, retryEvery: null);

  setUp(() {
    server = FlakyRepository(DemoRepository(today: now));
    store = MemoryOfflineStore();
    repo = open();
  });

  Future<Appointment> booked() async =>
      (await repo.appointmentsOn(now)).firstWhere((a) => a.status == AppointmentStatus.booked);

  test('codecs round-trip', () async {
    final a = (await server.demo.appointmentsOn(now)).first;
    expect(appointmentToJson(appointmentFromJson(appointmentToJson(a))), appointmentToJson(a));
    final p = await server.demo.getPatient(a.patientId);
    expect(patientToJson(patientFromJson(patientToJson(p))), patientToJson(p));
    final e = (await server.demo.encounters(p.id)).first;
    expect(encounterToJson(encounterFromJson(encounterToJson(e))), encounterToJson(e));
  });

  test('serves today and patients from the cache when offline', () async {
    final online = await repo.appointmentsOn(now);
    final patient = await repo.getPatient(online.first.patientId);
    server.down = true;
    final cached = await repo.appointmentsOn(now);
    expect(cached.map((a) => a.id), online.map((a) => a.id));
    expect((await repo.getPatient(patient.id)).fullName, patient.fullName);
    expect(repo.status.value.offline, isTrue);
    // Nothing cached for another day: the connection error comes through.
    await expectLater(repo.appointmentsOn(now.add(const Duration(days: 3))), throwsA(isA<http.ClientException>()));
  });

  test('queues status changes offline and sends them on reconnect', () async {
    final a = await booked();
    server.down = true;
    final updated = await repo.setAppointmentStatus(a, AppointmentStatus.arrived);
    expect(updated.status, AppointmentStatus.arrived);
    expect(repo.status.value.pending, 1);
    // The cached day shows the change.
    expect((await repo.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.arrived);
    // An illegal move is refused even offline.
    expect(() => repo.setAppointmentStatus(updated, AppointmentStatus.booked), throwsStateError);

    // The outbox survives a restart.
    repo = open();
    expect(await repo.pendingCount(), 1);

    server.down = false;
    await repo.sync();
    expect(repo.status.value.pending, 0);
    expect(repo.status.value.offline, isFalse);
    expect((await server.demo.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.arrived);
  });

  test('the latest status wins when someone else changed it meanwhile', () async {
    final a = await booked();
    server.down = true;
    await repo.setAppointmentStatus(a, AppointmentStatus.arrived);
    // Reception on another device confirmed it while this one was offline.
    await server.demo.setAppointmentStatus(a, AppointmentStatus.confirmed);
    server.down = false;
    await repo.sync();
    expect((await server.demo.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.arrived);
    expect(repo.status.value.conflicts, isEmpty);
  });

  test('a queued change the server can no longer accept is dropped and reported', () async {
    final a = await booked();
    server.down = true;
    await repo.setAppointmentStatus(a, AppointmentStatus.arrived);
    await server.demo.setAppointmentStatus(a, AppointmentStatus.cancelled);
    server.down = false;
    await repo.sync();
    expect(repo.status.value.pending, 0);
    expect(repo.status.value.conflicts, hasLength(1));
    expect(repo.status.value.conflicts.single, contains('was not saved'));
    expect((await server.demo.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.cancelled);
    repo.dismissConflicts();
    expect(repo.status.value.conflicts, isEmpty);
  });

  test('draft edits replace each other; addenda are appended in order', () async {
    final asha = (await server.demo.searchPatients('Asha')).single;
    final a = (patientId: asha.id);
    final draft = await repo.saveEncounter(Encounter(id: '', patientId: a.patientId, date: now, dentistId: 'd1'));
    final signed = (await repo.encounters(a.patientId)).firstWhere((e) => e.isSigned);

    server.down = true;
    await repo.saveEncounter(draft.copyWith(chiefComplaint: 'Sensitivity'));
    final latest = await repo.saveEncounter(
      draft.copyWith(chiefComplaint: 'Sensitivity on cold', diagnosis: 'Caries 26'),
    );
    final withNote = await repo.addAddendum(signed, 'BP rechecked: 120/80');
    expect(withNote.addenda.last.text, 'BP rechecked: 120/80');
    expect(repo.status.value.pending, 2, reason: 'two drafts collapse into one queued save');
    // A new note still needs the server.
    expect(
      () => repo.saveEncounter(Encounter(id: '', patientId: a.patientId, date: now)),
      throwsA(isA<http.ClientException>()),
    );
    // Reading back offline shows the queued edits.
    expect((await repo.encounter(a.patientId, draft.id)).diagnosis, 'Caries 26');
    expect((await repo.encounter(a.patientId, signed.id)).addenda.last.text, 'BP rechecked: 120/80');

    server.down = false;
    await repo.sync();
    expect(repo.status.value.pending, 0);
    final saved = await server.demo.encounter(a.patientId, draft.id);
    expect(saved.chiefComplaint, latest.chiefComplaint);
    expect(saved.diagnosis, 'Caries 26');
    expect(
      (await server.demo.encounter(a.patientId, signed.id)).addenda.map((x) => x.text),
      contains('BP rechecked: 120/80'),
    );
  });

  test('changes made while others are queued wait their turn', () async {
    final a = await booked();
    server.down = true;
    await repo.setAppointmentStatus(a, AppointmentStatus.arrived);
    server.down = false;
    // Back online, but the earlier change has not been sent yet: send it first.
    final next = await repo.setAppointmentStatus(
      a.copyWith(status: AppointmentStatus.arrived),
      AppointmentStatus.inChair,
    );
    await repo.sync();
    expect(next.status, AppointmentStatus.inChair);
    expect((await server.demo.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.inChair);
  });

  test('sign-out clears the device', () async {
    await repo.appointmentsOn(now);
    server.down = true;
    await repo.setAppointmentStatus(await booked(), AppointmentStatus.arrived);
    expect(store.values, isNotEmpty);
    await repo.clearDevice();
    expect(store.values, isEmpty);
    expect(repo.status.value.pending, 0);
  });
}
