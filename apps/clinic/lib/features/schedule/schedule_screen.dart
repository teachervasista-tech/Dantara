import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import '../common/page.dart';
import 'booking_sheet.dart';
import 'day_grid.dart';
import 'queues.dart';
import 'week_view.dart';

class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});
  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this)..addListener(() => setState(() {}));
  var _mode = GridMode.chairs;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(selectedDayProvider);
    final waiting = ref.watch(waitlistProvider).value?.length;
    final today = ref.watch(clockProvider)();
    final recallsDue = ref
        .watch(recallsProvider)
        .value
        ?.where((r) => r.isOpen && recallBucket(r.dueDate, today) != RecallBucket.later)
        .length;

    return PageScaffold(
      title: tr.schedule,
      actions: [
        IconButton(
          tooltip: tr.refresh,
          icon: const Icon(Icons.refresh),
          onPressed: () {
            ref.invalidate(chairsProvider);
            invalidateSchedule(ref);
          },
        ),
      ],
      primary: _tabs.index <= 1
          ? PageAction(
              onPressed: () => showBookingSheet(context, day: day.isBefore(dateOnly(today)) ? today : day),
              icon: Icons.add,
              label: tr.book,
            )
          : null,
      bottom: TabBar(
        controller: _tabs,
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        tabs: [
          Tab(text: tr.day),
          Tab(text: tr.week),
          Tab(text: tr.waitlist(waiting == null || waiting == 0 ? '' : ' ($waiting)')),
          Tab(text: tr.recalls(recallsDue == null || recallsDue == 0 ? '' : ' ($recallsDue)')),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        physics: const NeverScrollableScrollPhysics(), // horizontal drags belong to the grid
        children: [
          Column(
            children: [
              _DateBar(stepDays: 1, mode: _mode, onMode: (m) => setState(() => _mode = m)),
              Expanded(
                child: _DayTab(day: day, mode: _mode),
              ),
            ],
          ),
          Column(
            children: [
              const _DateBar(stepDays: 7),
              Expanded(
                child: WeekView(
                  onOpenDay: (d) {
                    ref.read(selectedDayProvider.notifier).set(d);
                    _tabs.animateTo(0);
                  },
                ),
              ),
            ],
          ),
          const WaitlistTab(),
          const RecallsTab(),
        ],
      ),
    );
  }
}

class _DateBar extends ConsumerWidget {
  const _DateBar({required this.stepDays, this.mode, this.onMode});
  final int stepDays;
  final GridMode? mode;
  final ValueChanged<GridMode>? onMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDayProvider);
    final today = dateOnly(ref.watch(clockProvider)());
    final notifier = ref.read(selectedDayProvider.notifier);
    final label = stepDays == 7
        ? tr.weekOf(DateFormat('d MMM').format(weekStart(day)))
        : (day == today ? tr.todayDate(DateFormat('d MMM').format(day)) : DateFormat('EEE, d MMM y').format(day));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          IconButton(
            key: const Key('date-prev'),
            tooltip: tr.previous,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => notifier.shift(-stepDays),
          ),
          TextButton(
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: day,
                firstDate: DateTime(today.year - 1),
                lastDate: DateTime(today.year + 2),
              );
              if (d != null) notifier.set(d);
            },
            child: Text(label, style: Theme.of(context).textTheme.titleSmall),
          ),
          IconButton(
            key: const Key('date-next'),
            tooltip: tr.next,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => notifier.shift(stepDays),
          ),
          if (day != today) TextButton(onPressed: () => notifier.set(today), child: Text(tr.today)),
          if (mode != null)
            SegmentedButton<GridMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: GridMode.chairs, label: Text(tr.chairs), icon: Icon(Icons.chair_alt_outlined)),
                ButtonSegment(value: GridMode.dentists, label: Text(tr.dentists), icon: Icon(Icons.person_outline)),
              ],
              selected: {mode!},
              onSelectionChanged: (s) => onMode!(s.first),
            ),
          if (mode != null && ScreenSize.of(context) == ScreenSize.expanded) const _ColourKey(),
        ],
      ),
    );
  }
}

/// What the block colours on the day grid mean.
class _ColourKey extends StatelessWidget {
  const _ColourKey();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12),
    child: Wrap(
      spacing: 12,
      children: [
        for (final s in const [
          AppointmentStatus.booked,
          AppointmentStatus.confirmed,
          AppointmentStatus.arrived,
          AppointmentStatus.inChair,
          AppointmentStatus.completed,
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(statusIcon(s), size: 16, color: statusColors(context, s).foreground),
              const SizedBox(width: 4),
              Text(statusLabel(s), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
      ],
    ),
  );
}

class _DayTab extends ConsumerWidget {
  const _DayTab({required this.day, required this.mode});
  final DateTime day;
  final GridMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appts = ref.watch(dayAppointmentsProvider(day));
    final chairs = ref.watch(chairsProvider);
    final dentists = ref.watch(dentistsProvider);
    return asyncView(
      chairs,
      (chairList) => asyncView(
        dentists,
        (dentistList) => asyncView(
          appts,
          (list) => DayGrid(
            key: ValueKey('grid-$day-$mode'),
            day: day,
            mode: mode,
            appointments: list,
            chairs: chairList,
            dentists: dentistList,
          ),
        ),
      ),
    );
  }
}
