import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

final day = DateTime(2026, 12, 8); // a Tuesday
const c1 = Chair(id: 'c1', name: 'Chair 1');
const c2 = Chair(id: 'c2', name: 'Chair 2');

Appointment appt(String id, String chair, int h, int m, int minutes,
        {AppointmentStatus status = AppointmentStatus.booked}) =>
    Appointment(
      id: id,
      patientId: 'p$id',
      patientName: 'Patient $id',
      startsAt: DateTime(2026, 12, 8, h, m),
      endsAt: DateTime(2026, 12, 8, h, m).add(Duration(minutes: minutes)),
      chairId: chair,
      status: status,
    );

void main() {
  test('test day is a working day', () => expect(day.weekday, DateTime.tuesday));

  group('ClinicHours', () {
    const hours = ClinicHours();
    test('morning and evening sessions', () {
      expect(hours.openMinutesOn(day), 270 + 270);
      expect(hours.fits(DateTime(2026, 12, 8, 13, 0), const Duration(minutes: 30)), isTrue);
      expect(hours.fits(DateTime(2026, 12, 8, 13, 15), const Duration(minutes: 30)), isFalse);
      expect(hours.fits(DateTime(2026, 12, 8, 14, 0), const Duration(minutes: 15)), isFalse);
    });
    test('closed on Sunday', () {
      final sunday = DateTime(2026, 12, 13);
      expect(sunday.weekday, DateTime.sunday);
      expect(hours.openMinutesOn(sunday), 0);
      expect(freeSlots(day: sunday, appointments: const [], chairId: 'c1', length: const Duration(minutes: 30)), isEmpty);
    });
  });

  group('conflicts', () {
    final existing = [
      appt('a', 'c1', 10, 0, 30),
      appt('b', 'c1', 11, 0, 30, status: AppointmentStatus.cancelled),
    ];
    test('same chair overlapping clashes, touching does not', () {
      expect(findChairConflict(existing, chairId: 'c1', start: DateTime(2026, 12, 8, 10, 15), end: DateTime(2026, 12, 8, 10, 45))?.id, 'a');
      expect(findChairConflict(existing, chairId: 'c1', start: DateTime(2026, 12, 8, 10, 30), end: DateTime(2026, 12, 8, 11)), isNull);
    });
    test('other chair, cancelled slot and the moved appointment itself are ignored', () {
      expect(findChairConflict(existing, chairId: 'c2', start: DateTime(2026, 12, 8, 10), end: DateTime(2026, 12, 8, 10, 30)), isNull);
      expect(findChairConflict(existing, chairId: 'c1', start: DateTime(2026, 12, 8, 11), end: DateTime(2026, 12, 8, 11, 30)), isNull);
      expect(
        findChairConflict(existing, chairId: 'c1', start: DateTime(2026, 12, 8, 10, 15), end: DateTime(2026, 12, 8, 10, 45), excludeId: 'a'),
        isNull,
      );
    });
  });

  test('free slots skip booked time and respect notBefore', () {
    final slots = freeSlots(
      day: day,
      appointments: [appt('a', 'c1', 9, 0, 60)],
      chairId: 'c1',
      length: const Duration(minutes: 30),
      notBefore: DateTime(2026, 12, 8, 9, 30),
    );
    expect(slots.first, DateTime(2026, 12, 8, 10));
    expect(slots.contains(DateTime(2026, 12, 8, 13, 0)), isTrue);
    expect(slots.contains(DateTime(2026, 12, 8, 13, 15)), isFalse); // would run past 13:30
    expect(slots.contains(DateTime(2026, 12, 8, 16, 30)), isTrue);
  });

  group('soonestFreeChair', () {
    test('picks the chair free soonest', () {
      final r = soonestFreeChair(
        now: DateTime(2026, 12, 8, 10, 2),
        chairs: [c1, c2],
        appointments: [appt('a', 'c1', 10, 0, 30), appt('b', 'c2', 10, 0, 45)],
        length: const Duration(minutes: 20),
      );
      expect(r?.chair, c1);
      expect(r?.start, DateTime(2026, 12, 8, 10, 30));
    });
    test('takes an idle chair right away, rounded to 5 minutes', () {
      final r = soonestFreeChair(
        now: DateTime(2026, 12, 8, 10, 2),
        chairs: [c1, c2],
        appointments: [appt('a', 'c1', 10, 0, 30)],
        length: const Duration(minutes: 20),
      );
      expect(r?.chair, c2);
      expect(r?.start, DateTime(2026, 12, 8, 10, 5));
    });
    test('none during the lunch break that fits', () {
      final r = soonestFreeChair(
        now: DateTime(2026, 12, 8, 13, 20),
        chairs: [c1],
        appointments: const [],
        length: const Duration(minutes: 30),
      );
      expect(r, isNull);
    });
  });

  test('utilisation counts live chair bookings only', () {
    final u = chairUtilization(
      day: day,
      chairCount: 2,
      appointments: [
        appt('a', 'c1', 10, 0, 270),
        appt('b', 'c2', 10, 0, 270, status: AppointmentStatus.noShow),
        appt('c', 'c2', 17, 0, 270),
      ],
    );
    expect(u, closeTo(540 / 1080, 1e-9));
  });

  test('lanes split overlapping appointments', () {
    final lanes = layoutLanes([
      appt('a', 'x', 10, 0, 60),
      appt('b', 'x', 10, 30, 60),
      appt('c', 'x', 11, 0, 30),
      appt('d', 'x', 13, 0, 30),
    ]);
    expect(lanes['a'], (lane: 0, lanes: 2));
    expect(lanes['b'], (lane: 1, lanes: 2));
    expect(lanes['c'], (lane: 0, lanes: 2));
    expect(lanes['d'], (lane: 0, lanes: 1));
  });

  test('moving keeps the duration and can change chair', () {
    final moved = appt('a', 'c1', 10, 0, 45).movedTo(DateTime(2026, 12, 8, 17), chair: c2);
    expect(moved.endsAt, DateTime(2026, 12, 8, 17, 45));
    expect(moved.chairId, 'c2');
  });

  test('recall buckets', () {
    final today = DateTime(2026, 12, 8, 15);
    expect(recallBucket(DateTime(2026, 12, 7), today), RecallBucket.overdue);
    expect(recallBucket(DateTime(2026, 12, 8), today), RecallBucket.thisWeek);
    expect(recallBucket(DateTime(2026, 12, 14), today), RecallBucket.thisWeek);
    expect(recallBucket(DateTime(2026, 12, 15), today), RecallBucket.later);
  });
}
