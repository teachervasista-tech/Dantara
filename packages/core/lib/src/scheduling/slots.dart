import 'package:meta/meta.dart';

import '../records/records.dart';
import 'appointments.dart';

/// Opening hours for a branch day. Many Indian clinics run a morning and an
/// evening session, so hours are a list of sessions in minutes from midnight.
@immutable
class ClinicHours {
  const ClinicHours({
    this.sessions = const [(open: 9 * 60, close: 13 * 60 + 30), (open: 16 * 60 + 30, close: 21 * 60)],
    this.slotMinutes = 15,
    this.closedWeekdays = const {DateTime.sunday},
  });

  final List<({int open, int close})> sessions;
  final int slotMinutes;
  final Set<int> closedWeekdays;

  int get firstMinute => sessions.map((s) => s.open).reduce((a, b) => a < b ? a : b);
  int get lastMinute => sessions.map((s) => s.close).reduce((a, b) => a > b ? a : b);

  bool isOpenOn(DateTime day) => !closedWeekdays.contains(day.weekday);

  /// Total bookable minutes in a day per chair.
  int openMinutesOn(DateTime day) =>
      isOpenOn(day) ? sessions.fold(0, (sum, s) => sum + (s.close - s.open)) : 0;

  /// Whether [start, start+length) lies entirely inside one session.
  bool fits(DateTime start, Duration length) {
    if (!isOpenOn(start)) return false;
    final from = start.hour * 60 + start.minute;
    final to = from + length.inMinutes;
    return sessions.any((s) => from >= s.open && to <= s.close);
  }

  /// Slot lengths offered in Settings.
  static const slotChoices = [10, 15, 20, 30];

  /// Why these hours can't be saved, or an empty list. The database checks the
  /// same rules.
  List<String> problems() {
    final out = <String>[];
    if (sessions.isEmpty) out.add('Add at least one session.');
    if (sessions.length > 3) out.add('Use at most three sessions a day.');
    final sorted = [...sessions]..sort((a, b) => a.open.compareTo(b.open));
    for (final (i, s) in sorted.indexed) {
      if (s.open < 0 || s.close > 24 * 60) out.add('Sessions must be within the day.');
      if (s.close <= s.open) out.add('Session ${i + 1} must close after it opens.');
      if (i > 0 && s.open < sorted[i - 1].close) out.add('Sessions $i and ${i + 1} overlap.');
    }
    if (![5, ...slotChoices].contains(slotMinutes)) out.add('Choose a slot length.');
    if (closedWeekdays.length >= 7) out.add('The clinic must be open at least one day a week.');
    if (closedWeekdays.any((d) => d < DateTime.monday || d > DateTime.sunday)) out.add('Unknown weekday.');
    return out;
  }

  ClinicHours copyWith({List<({int open, int close})>? sessions, int? slotMinutes, Set<int>? closedWeekdays}) =>
      ClinicHours(
        sessions: sessions ?? this.sessions,
        slotMinutes: slotMinutes ?? this.slotMinutes,
        closedWeekdays: closedWeekdays ?? this.closedWeekdays,
      );

  /// The `branches.opening_hours` JSON.
  Map<String, Object?> toJson() => {
        'sessions': [
          for (final s in [...sessions]..sort((a, b) => a.open.compareTo(b.open))) {'open': s.open, 'close': s.close},
        ],
        'slot_minutes': slotMinutes,
        'closed_weekdays': [...closedWeekdays]..sort(),
      };

  factory ClinicHours.fromJson(Map<String, Object?>? j) {
    if (j == null) return const ClinicHours();
    return ClinicHours(
      sessions: [
        for (final s in (j['sessions'] as List).cast<Map<String, Object?>>())
          (open: (s['open'] as num).toInt(), close: (s['close'] as num).toInt()),
      ],
      slotMinutes: (j['slot_minutes'] as num?)?.toInt() ?? 15,
      closedWeekdays: {for (final d in (j['closed_weekdays'] as List?) ?? const []) (d as num).toInt()},
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ClinicHours &&
      other.slotMinutes == slotMinutes &&
      other.closedWeekdays.length == closedWeekdays.length &&
      other.closedWeekdays.containsAll(closedWeekdays) &&
      other.sessions.length == sessions.length &&
      [for (var i = 0; i < sessions.length; i++) sessions[i] == other.sessions[i]].every((x) => x);

  @override
  int get hashCode => Object.hash(slotMinutes, Object.hashAllUnordered(closedWeekdays), Object.hashAll(sessions));
}

/// Thrown when a booking would double-book a chair.
class SlotConflictException implements Exception {
  const SlotConflictException(this.existing);
  final Appointment? existing;
  @override
  String toString() => existing == null
      ? 'That chair is already booked at this time.'
      : 'That chair is booked for ${existing!.patientName} at this time.';
}

DateTime _at(DateTime day, int minute) => DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);

/// The first appointment that would clash in [chairId] for [start, end),
/// ignoring cancelled/no-show appointments and [excludeId] (the one being moved).
Appointment? findChairConflict(
  Iterable<Appointment> existing, {
  required String chairId,
  required DateTime start,
  required DateTime end,
  String? excludeId,
}) {
  for (final a in existing) {
    if (a.id == excludeId || a.chairId != chairId || !a.status.blocksChair) continue;
    if (overlaps(start, end, a.startsAt, a.endsAt)) return a;
  }
  return null;
}

/// Free start times in [chairId] on [day] that can hold [length].
List<DateTime> freeSlots({
  required DateTime day,
  required Iterable<Appointment> appointments,
  required String chairId,
  required Duration length,
  ClinicHours hours = const ClinicHours(),
  DateTime? notBefore,
}) {
  if (!hours.isOpenOn(day)) return const [];
  final result = <DateTime>[];
  for (final s in hours.sessions) {
    for (var m = s.open; m + length.inMinutes <= s.close; m += hours.slotMinutes) {
      final start = _at(day, m);
      if (notBefore != null && start.isBefore(notBefore)) continue;
      if (findChairConflict(appointments, chairId: chairId, start: start, end: start.add(length)) == null) {
        result.add(start);
      }
    }
  }
  return result;
}

/// For walk-ins: the chair and time that can take the patient soonest at or after [now].
({Chair chair, DateTime start})? soonestFreeChair({
  required DateTime now,
  required List<Chair> chairs,
  required Iterable<Appointment> appointments,
  required Duration length,
  ClinicHours hours = const ClinicHours(),
}) {
  // Round up to the next 5 minutes so the slot is realistic.
  final rounded = now.add(Duration(minutes: (5 - now.minute % 5) % 5)).copyWith(second: 0, millisecond: 0, microsecond: 0);
  ({Chair chair, DateTime start})? best;
  for (final chair in chairs) {
    // Candidate starts: now, and the end of every appointment in this chair.
    final candidates = <DateTime>{rounded, for (final a in appointments) if (a.chairId == chair.id && a.status.blocksChair && a.endsAt.isAfter(rounded)) a.endsAt}
        .toList()
      ..sort();
    for (final start in candidates) {
      if (!hours.fits(start, length)) continue;
      if (findChairConflict(appointments, chairId: chair.id, start: start, end: start.add(length)) == null) {
        if (best == null || start.isBefore(best.start)) best = (chair: chair, start: start);
        break;
      }
    }
  }
  return best;
}

/// Booked chair minutes ÷ open chair minutes for [day], from 0 to 1.
double chairUtilization({
  required DateTime day,
  required Iterable<Appointment> appointments,
  required int chairCount,
  ClinicHours hours = const ClinicHours(),
}) {
  final open = hours.openMinutesOn(day) * chairCount;
  if (open == 0) return 0;
  bool same(DateTime d) => d.year == day.year && d.month == day.month && d.day == day.day;
  final booked = appointments
      .where((a) => same(a.startsAt) && a.status.blocksChair && a.chairId != null)
      .fold<int>(0, (sum, a) => sum + a.duration.inMinutes);
  return (booked / open).clamp(0, 1).toDouble();
}

/// Lays out overlapping appointments side by side: returns, per appointment id,
/// its lane index and the number of lanes in its overlap cluster.
Map<String, ({int lane, int lanes})> layoutLanes(List<Appointment> column) {
  final sorted = [...column]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  final result = <String, ({int lane, int lanes})>{};
  var cluster = <Appointment>[];
  var laneEnds = <DateTime>[];
  DateTime? clusterEnd;

  void flush() {
    for (final a in cluster) {
      result[a.id] = (lane: result[a.id]!.lane, lanes: laneEnds.length);
    }
    cluster = [];
    laneEnds = [];
    clusterEnd = null;
  }

  for (final a in sorted) {
    if (clusterEnd != null && !a.startsAt.isBefore(clusterEnd!)) flush();
    var lane = laneEnds.indexWhere((end) => !a.startsAt.isBefore(end));
    if (lane == -1) {
      lane = laneEnds.length;
      laneEnds.add(a.endsAt);
    } else {
      laneEnds[lane] = a.endsAt;
    }
    result[a.id] = (lane: lane, lanes: 0);
    cluster.add(a);
    if (clusterEnd == null || a.endsAt.isAfter(clusterEnd!)) clusterEnd = a.endsAt;
  }
  flush();
  return result;
}

/// Recall buckets for the follow-up queue.
enum RecallBucket { overdue, thisWeek, later }

RecallBucket recallBucket(DateTime due, DateTime today) {
  final d = DateTime(today.year, today.month, today.day);
  if (due.isBefore(d)) return RecallBucket.overdue;
  if (due.isBefore(DateTime(d.year, d.month, d.day + 7))) return RecallBucket.thisWeek;
  return RecallBucket.later;
}
