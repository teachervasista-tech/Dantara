import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/repository.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 8, 10, 40);
  late DemoRepository repo;
  setUp(() => repo = DemoRepository(today: today));

  test('booking into a taken chair throws, a free slot works', () async {
    final patient = (await repo.searchPatients('Priya')).single;
    final chair = DemoRepository.chairList.first;
    expect(
      () => repo.book(NewAppointment(patientId: patient.id, startsAt: DateTime(2026, 12, 8, 10, 45), minutes: 30, chair: chair)),
      throwsA(isA<SlotConflictException>()),
    );
    final a = await repo.book(NewAppointment(patientId: patient.id, startsAt: DateTime(2026, 12, 8, 17), minutes: 30, chair: chair));
    expect(a.endsAt, DateTime(2026, 12, 8, 17, 30));
    expect((await repo.appointmentsOn(today)).length, 6);
  });

  test('reschedule moves with the same length and checks conflicts', () async {
    final appts = await repo.appointmentsOn(today);
    final priya = appts.firstWhere((a) => a.patientName == 'Priya Nair');
    final moved = await repo.reschedule(priya, DateTime(2026, 12, 8, 18), DemoRepository.chairList[2]);
    expect(moved.chairName, 'Chair 3');
    expect(moved.duration, priya.duration);
    final rahul = appts.firstWhere((a) => a.patientName == 'Rahul Mehta');
    expect(() => repo.reschedule(moved, rahul.startsAt, DemoRepository.chairList[0]), throwsA(isA<SlotConflictException>()));
  });

  test('completing scaling opens a 180-day recall', () async {
    final rahul = (await repo.appointmentsOn(today)).firstWhere((a) => a.patientName == 'Rahul Mehta');
    final before = (await repo.recalls()).length;
    await repo.setAppointmentStatus(rahul, AppointmentStatus.completed);
    final recalls = await repo.recalls();
    expect(recalls.length, before + 1);
    final r = recalls.firstWhere((r) => r.patientName == 'Rahul Mehta');
    expect(r.dueDate, DateTime(2027, 6, 6));
    expect(r.reason, 'Scaling & polishing');
  });

  test('booking from a recall marks it booked, completing closes it', () async {
    final recall = (await repo.recalls()).firstWhere((r) => r.patientName == 'Venkat Iyer');
    final scaling = (await repo.procedures()).firstWhere((p) => p.code == 'SCL');
    final a = await repo.book(NewAppointment(
      patientId: recall.patientId,
      startsAt: DateTime(2026, 12, 9, 17),
      minutes: 30,
      chair: DemoRepository.chairList[1],
      procedure: scaling,
      recallId: recall.id,
      status: AppointmentStatus.arrived,
    ));
    expect((await repo.recalls()).firstWhere((r) => r.id == recall.id).status, RecallStatus.booked);
    await repo.setAppointmentStatus(a, AppointmentStatus.inChair);
    await repo.setAppointmentStatus(a.copyWith(status: AppointmentStatus.inChair), AppointmentStatus.completed);
    final open = (await repo.recalls()).where((r) => r.patientName == 'Venkat Iyer').toList();
    expect(open.single.status, RecallStatus.due);
    expect(open.single.id, isNot(recall.id));
  });

  test('catalogue edits are saved and codes stay unique', () async {
    final scl = (await repo.procedures()).firstWhere((p) => p.code == 'SCL');
    await repo.saveProcedure(scl.copyWith(price: Money.rupees(1800)));
    expect((await repo.procedures()).firstWhere((p) => p.code == 'SCL').price, Money.rupees(1800));
    expect(
      () => repo.saveProcedure(const Procedure(id: '', code: 'SCL', name: 'dup', price: Money(1))),
      throwsArgumentError,
    );
  });
}
