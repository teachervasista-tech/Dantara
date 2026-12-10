import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import '../patients/patient_screen.dart';
import '../schedule/booking_sheet.dart';
import '../schedule/status_actions.dart';

/// Front-desk home: who needs attention now, who is coming, and one-tap
/// status changes.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final appointments = ref.watch(todayAppointmentsProvider);
    final compact = ScreenSize.of(context) == ScreenSize.compact;
    final book = OutlinedButton.icon(
      key: const Key('today-book'),
      onPressed: () => showBookingSheet(context, day: now),
      icon: const Icon(Icons.add),
      label: Text(tr.book),
    );
    final walkIn = FilledButton.icon(
      key: const Key('today-walk-in'),
      onPressed: () => showBookingSheet(context, kind: BookingKind.walkIn),
      icon: const Icon(Icons.person_add_alt_1),
      label: Text(tr.walkIn),
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.today),
            Text(dayFormat.format(now), style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          IconButton(
            tooltip: tr.refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(todayAppointmentsProvider),
          ),
          if (!compact) ...[const SizedBox(width: 8), book, const SizedBox(width: 8), walkIn],
          const SizedBox(width: 12),
        ],
      ),
      // A bar, not floating buttons: those covered the actions of the rows below.
      bottomNavigationBar: compact
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(child: book),
                  const SizedBox(width: 12),
                  Expanded(child: walkIn),
                ],
              ),
            )
          : null,
      body: asyncView(
        appointments,
        (list) => _TodayBody(appointments: list, now: now),
        onRetry: () => ref.invalidate(todayAppointmentsProvider),
      ),
    );
  }
}

/// The headline counts; tapping one shows only those visits.
enum _Group {
  coming(StatusTone.neutral, Icons.event_outlined),
  waiting(StatusTone.waiting, Icons.hourglass_top),
  inChair(StatusTone.active, Icons.airline_seat_recline_extra),
  done(StatusTone.success, Icons.check_circle_outline);

  const _Group(this.tone, this.icon);
  final StatusTone tone;
  final IconData icon;

  String get label => switch (this) {
    coming => tr.comingUp,
    waiting => tr.waiting,
    inChair => tr.inChair,
    done => tr.statusDone,
  };

  bool has(Appointment a) => switch (this) {
    coming => a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed,
    waiting => a.status == AppointmentStatus.arrived,
    inChair => a.status == AppointmentStatus.inChair,
    done => a.status == AppointmentStatus.completed,
  };
}

class _TodayBody extends ConsumerStatefulWidget {
  const _TodayBody({required this.appointments, required this.now});
  final List<Appointment> appointments;
  final DateTime now;

  @override
  ConsumerState<_TodayBody> createState() => _TodayBodyState();
}

class _TodayBodyState extends ConsumerState<_TodayBody> {
  _Group? _only;

  @override
  Widget build(BuildContext context) {
    final all = widget.appointments;
    final shown = _only == null ? all : all.where(_only!.has).toList();
    final sections = {
      tr.now: shown.where((a) => _Group.waiting.has(a) || _Group.inChair.has(a)),
      tr.comingUp: shown.where(_Group.coming.has),
      tr.finished: shown.where((a) => a.status.isTerminal),
    };
    return RefreshIndicator(
      onRefresh: () => ref.refresh(todayAppointmentsProvider.future),
      child: ListView(
        key: const Key('today-list'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TileGrid(
            minTileWidth: 140,
            children: [
              for (final g in _Group.values)
                StatTile(
                  key: ValueKey('today-${g.name}'),
                  label: g.label,
                  value: '${all.where(g.has).length}',
                  icon: g.icon,
                  tone: g.tone,
                  selected: _only == g,
                  onTap: () => setState(() => _only = _only == g ? null : g),
                ),
            ],
          ),
          if (_only != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _only = null),
                icon: const Icon(Icons.close, size: 18),
                label: Text(tr.showAllVisits),
              ),
            ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 48),
              child: EmptyState(
                icon: Icons.event_available_outlined,
                title: all.isEmpty ? tr.noAppointmentsToday : tr.nobodyHereRightNow,
                message: all.isEmpty ? tr.bookAVisitOrCheckIn : null,
              ),
            ),
          for (final MapEntry(key: title, value: items) in sections.entries)
            if (items.isNotEmpty) ...[
              SectionHeader(title, count: items.length),
              for (final a in items) _AppointmentTile(key: ValueKey('today-${a.id}'), appointment: a, now: widget.now),
            ],
        ],
      ),
    );
  }
}

class _AppointmentTile extends ConsumerWidget {
  const _AppointmentTile({super.key, required this.appointment, required this.now});
  final Appointment appointment;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final next = forwardMoves(a.status);
    final others = [...next.skip(1), ...endingMoves(a.status)];
    final late = now.difference(a.startsAt).inMinutes;
    final isLate = _Group.coming.has(a) && late > 0;
    // The patient in front of you gets the solid button; the rest stay quiet.
    final urgent = _Group.waiting.has(a) || _Group.inChair.has(a);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openPatient(context, a.patientId),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, box) {
              final time = SizedBox(
                width: 76,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(timeFormat.format(a.startsAt), style: text.titleSmall),
                    Text(tr.minutesCount(a.duration.inMinutes), style: text.bodySmall),
                  ],
                ),
              );
              final who = Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.patientName, style: text.titleMedium),
                    Text([a.procedureName, a.chairName, a.dentistName].nonNulls.join(' · '), style: text.bodySmall),
                    if (isLate) Text(tr.minLate(late), style: text.bodySmall?.copyWith(color: scheme.error)),
                  ],
                ),
              );
              final pill = AppointmentStatusPill(a.status);
              final buttons = <Widget>[
                if (a.status == AppointmentStatus.completed)
                  OutlinedButton.icon(
                    key: ValueKey('bill-${a.id}'),
                    onPressed: () => openPatient(context, a.patientId, tab: PatientTab.billing),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text(tr.bill),
                  ),
                if (next.isNotEmpty)
                  urgent
                      ? FilledButton(
                          onPressed: () => moveAppointment(context, ref, a, next.first),
                          child: Text(actionLabel(next.first)),
                        )
                      : FilledButton.tonal(
                          onPressed: () => moveAppointment(context, ref, a, next.first),
                          child: Text(actionLabel(next.first)),
                        ),
                if (others.isNotEmpty)
                  PopupMenuButton<AppointmentStatus>(
                    tooltip: tr.more,
                    onSelected: (s) => moveAppointment(context, ref, a, s),
                    itemBuilder: (_) => [
                      for (final s in others)
                        PopupMenuItem(
                          value: s,
                          child: Text(
                            actionLabel(s),
                            style: endingMoves(a.status).contains(s) ? TextStyle(color: scheme.error) : null,
                          ),
                        ),
                    ],
                  ),
              ];
              if (box.maxWidth >= 560) {
                return Row(
                  children: [time, who, const SizedBox(width: 8), pill, const SizedBox(width: 12), ...buttons],
                );
              }
              return Column(
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [time, who]),
                  const SizedBox(height: 8),
                  // Wraps when large text leaves no room for both.
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      runSpacing: 4,
                      children: [
                        pill,
                        Row(mainAxisSize: MainAxisSize.min, children: buttons),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
