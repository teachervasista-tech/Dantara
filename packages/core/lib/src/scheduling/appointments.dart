enum AppointmentStatus { booked, confirmed, arrived, inChair, completed, noShow, cancelled }

enum AppointmentSource { walkIn, phone, whatsapp, patientLink, staff }

const _transitions = <AppointmentStatus, Set<AppointmentStatus>>{
  AppointmentStatus.booked: {
    AppointmentStatus.confirmed,
    AppointmentStatus.arrived,
    AppointmentStatus.noShow,
    AppointmentStatus.cancelled,
  },
  AppointmentStatus.confirmed: {
    AppointmentStatus.arrived,
    AppointmentStatus.noShow,
    AppointmentStatus.cancelled,
  },
  AppointmentStatus.arrived: {AppointmentStatus.inChair, AppointmentStatus.cancelled},
  AppointmentStatus.inChair: {AppointmentStatus.completed},
  AppointmentStatus.completed: {},
  AppointmentStatus.noShow: {},
  AppointmentStatus.cancelled: {},
};

extension AppointmentStatusX on AppointmentStatus {
  bool canMoveTo(AppointmentStatus next) => _transitions[this]!.contains(next);
  bool get isTerminal => _transitions[this]!.isEmpty;
  bool get isActive => !isTerminal;

  /// Whether the appointment still occupies its chair slot.
  bool get blocksChair => this != AppointmentStatus.cancelled && this != AppointmentStatus.noShow;
}

AppointmentStatus transition(AppointmentStatus from, AppointmentStatus to) {
  if (!from.canMoveTo(to)) {
    throw StateError('Cannot change appointment from ${from.name} to ${to.name}');
  }
  return to;
}

/// True when two half-open time ranges [aStart, aEnd) and [bStart, bEnd) overlap.
bool overlaps(DateTime aStart, DateTime aEnd, DateTime bStart, DateTime bEnd) =>
    aStart.isBefore(bEnd) && bStart.isBefore(aEnd);

/// The recall due date after a procedure with a follow-up interval
/// (e.g. scaling every 180 days). Returns null when no follow-up is set.
DateTime? recallDueDate(DateTime completedOn, int? followUpDays) {
  if (followUpDays == null || followUpDays <= 0) return null;
  // Calendar arithmetic, not Duration: adding 24h steps drifts across DST changes.
  return DateTime(completedOn.year, completedOn.month, completedOn.day + followUpDays);
}

/// No-show rate as a fraction 0..1 over finished appointments.
double noShowRate(Iterable<AppointmentStatus> statuses) {
  final finished = statuses.where((s) => s == AppointmentStatus.completed || s == AppointmentStatus.noShow);
  if (finished.isEmpty) return 0;
  return finished.where((s) => s == AppointmentStatus.noShow).length / finished.length;
}
