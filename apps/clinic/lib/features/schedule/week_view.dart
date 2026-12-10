import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';

/// Seven-day overview: bookings and chair utilisation per day. Tap a day to open it.
class WeekView extends ConsumerWidget {
  const WeekView({super.key, required this.onOpenDay});
  final ValueChanged<DateTime> onOpenDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monday = weekStart(ref.watch(selectedDayProvider));
    final appts = ref.watch(weekAppointmentsProvider(monday));
    final chairs = ref.watch(chairsProvider).value ?? const [];
    final hours = ref.watch(hoursProvider);
    final today = dateOnly(ref.watch(clockProvider)());

    return asyncView(appts, (list) {
      final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
      final totalLive = list.where((a) => a.status.blocksChair).length;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr.appointmentsThisWeek(totalLive), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final d in days)
                _DayCard(
                  day: d,
                  isToday: d == today,
                  open: hours.isOpenOn(d),
                  appointments: list.where((a) => dateOnly(a.startsAt) == d && a.status.blocksChair).toList(),
                  utilization: chairUtilization(day: d, appointments: list, chairCount: chairs.length, hours: hours),
                  onTap: () => onOpenDay(d),
                ),
            ],
          ),
        ],
      );
    });
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.isToday,
    required this.open,
    required this.appointments,
    required this.utilization,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool open;
  final List<Appointment> appointments;
  final double utilization;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 220,
      child: Card(
        color: isToday ? scheme.primaryContainer : null,
        child: InkWell(
          key: ValueKey('week-day-${day.day}'),
          borderRadius: BorderRadius.circular(12),
          onTap: open ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat('EEE d MMM').format(day), style: text.titleSmall),
                const SizedBox(height: 6),
                if (!open)
                  Text(tr.closed, style: text.bodySmall)
                else ...[
                  Text(tr.bookedChairs(appointments.length, (utilization * 100).round()), style: text.bodySmall),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: utilization, minHeight: 6, borderRadius: BorderRadius.circular(3)),
                  const SizedBox(height: 8),
                  for (final a in appointments.take(3))
                    Text(
                      '${timeFormat.format(a.startsAt)}  ${a.patientName}',
                      style: text.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (appointments.length > 3) Text(tr.moreCount(appointments.length - 3), style: text.bodySmall),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
