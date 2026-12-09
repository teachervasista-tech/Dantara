import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Schedule'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(chairsProvider);
              invalidateSchedule(ref);
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            const Tab(text: 'Day'),
            const Tab(text: 'Week'),
            Tab(text: 'Waitlist${waiting == null || waiting == 0 ? '' : ' ($waiting)'}'),
            Tab(text: 'Recalls${recallsDue == null || recallsDue == 0 ? '' : ' ($recallsDue)'}'),
          ],
        ),
      ),
      floatingActionButton: _tabs.index <= 1
          ? FloatingActionButton.extended(
              heroTag: 'schedule-book',
              onPressed: () => showBookingSheet(context, day: day.isBefore(dateOnly(today)) ? today : day),
              icon: const Icon(Icons.add),
              label: const Text('Book'),
            )
          : null,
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
        ? 'Week of ${DateFormat('d MMM').format(weekStart(day))}'
        : (day == today ? 'Today, ${DateFormat('d MMM').format(day)}' : DateFormat('EEE, d MMM y').format(day));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: [
          IconButton(
            key: const Key('date-prev'),
            tooltip: 'Previous',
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
            tooltip: 'Next',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => notifier.shift(stepDays),
          ),
          if (day != today) TextButton(onPressed: () => notifier.set(today), child: const Text('Today')),
          if (mode != null)
            SegmentedButton<GridMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: GridMode.chairs, label: Text('Chairs'), icon: Icon(Icons.chair_alt_outlined)),
                ButtonSegment(value: GridMode.dentists, label: Text('Dentists'), icon: Icon(Icons.person_outline)),
              ],
              selected: {mode!},
              onSelectionChanged: (s) => onMode!(s.first),
            ),
        ],
      ),
    );
  }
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
