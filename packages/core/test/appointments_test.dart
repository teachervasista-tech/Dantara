import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  test('happy path through the chair', () {
    var s = AppointmentStatus.booked;
    s = transition(s, AppointmentStatus.confirmed);
    s = transition(s, AppointmentStatus.arrived);
    s = transition(s, AppointmentStatus.inChair);
    s = transition(s, AppointmentStatus.completed);
    expect(s.isTerminal, isTrue);
  });

  test('illegal transitions throw', () {
    expect(() => transition(AppointmentStatus.booked, AppointmentStatus.completed), throwsStateError);
    expect(() => transition(AppointmentStatus.noShow, AppointmentStatus.arrived), throwsStateError);
    expect(() => transition(AppointmentStatus.inChair, AppointmentStatus.noShow), throwsStateError);
  });

  test('cancelled and no-show free the chair', () {
    expect(AppointmentStatus.cancelled.blocksChair, isFalse);
    expect(AppointmentStatus.noShow.blocksChair, isFalse);
    expect(AppointmentStatus.booked.blocksChair, isTrue);
  });

  test('overlap uses half-open ranges', () {
    final t = DateTime(2026, 12, 8, 10);
    final h = const Duration(hours: 1);
    expect(overlaps(t, t.add(h), t.add(h), t.add(h * 2)), isFalse);
    expect(overlaps(t, t.add(h), t.add(h ~/ 2), t.add(h * 2)), isTrue);
  });

  test('recall due date and no-show rate', () {
    expect(recallDueDate(DateTime(2026, 12, 8, 15, 30), 180), DateTime(2027, 6, 6));
    expect(recallDueDate(DateTime(2026, 12, 8), null), isNull);
    expect(
      noShowRate([
        AppointmentStatus.completed,
        AppointmentStatus.completed,
        AppointmentStatus.noShow,
        AppointmentStatus.cancelled,
        AppointmentStatus.booked,
        AppointmentStatus.completed,
      ]),
      0.25,
    );
  });
}
