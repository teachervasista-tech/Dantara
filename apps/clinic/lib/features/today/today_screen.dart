import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import '../schedule/booking_sheet.dart';

/// Front-desk home: today's chairs, who is waiting, and one-tap status changes.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final appointments = ref.watch(todayAppointmentsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Today'),
            Text(dayFormat.format(now), style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(todayAppointmentsProvider),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showBookingSheet(context, kind: BookingKind.walkIn),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Walk-in'),
      ),
      body: asyncView(appointments, (list) => _TodayBody(appointments: list)),
    );
  }
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({required this.appointments});
  final List<Appointment> appointments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    int count(AppointmentStatus s) => appointments.where((a) => a.status == s).length;
    final stats = [
      ('Booked', appointments.where((a) => a.status.blocksChair).length, Icons.event),
      ('Waiting', count(AppointmentStatus.arrived), Icons.chair_alt_outlined),
      ('In chair', count(AppointmentStatus.inChair), Icons.medical_services_outlined),
      ('Done', count(AppointmentStatus.completed), Icons.check_circle_outline),
    ];
    return RefreshIndicator(
      onRefresh: () => ref.refresh(todayAppointmentsProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final (label, n, icon) in stats)
                SizedBox(
                  width: 150,
                  child: Card(
                    child: ListTile(
                      leading: Icon(icon),
                      title: Text('$n', style: Theme.of(context).textTheme.headlineSmall),
                      subtitle: Text(label),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (appointments.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: Text('No appointments today.')),
            )
          else
            for (final a in appointments) _AppointmentTile(appointment: a),
        ],
      ),
    );
  }
}

class _AppointmentTile extends ConsumerWidget {
  const _AppointmentTile({required this.appointment});
  final Appointment appointment;

  static const _primaryNext = [
    AppointmentStatus.confirmed,
    AppointmentStatus.arrived,
    AppointmentStatus.inChair,
    AppointmentStatus.completed,
  ];

  Future<void> _move(BuildContext context, WidgetRef ref, AppointmentStatus next) async {
    try {
      await ref.read(repositoryProvider).setAppointmentStatus(appointment, next);
      invalidateSchedule(ref);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final scheme = Theme.of(context).colorScheme;
    final next = _primaryNext.where(a.status.canMoveTo).toList();
    final secondary = [AppointmentStatus.noShow, AppointmentStatus.cancelled].where(a.status.canMoveTo).toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.go('/patients/${a.patientId}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, box) {
              final time = SizedBox(
                width: 72,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(timeFormat.format(a.startsAt), style: Theme.of(context).textTheme.titleSmall),
                    Text('${a.duration.inMinutes} min', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              );
              final who = Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.patientName, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      [a.procedureName, a.chairName, a.dentistName].nonNulls.join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              );
              final controls = <Widget>[
                Chip(
                  label: Text(statusLabel(a.status)),
                  labelStyle: TextStyle(color: statusColor(a.status, scheme)),
                  side: BorderSide(color: statusColor(a.status, scheme)),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
                if (next.isNotEmpty)
                  FilledButton.tonal(
                    onPressed: () => _move(context, ref, next.first),
                    child: Text(actionLabel(next.first)),
                  ),
                if (secondary.isNotEmpty)
                  PopupMenuButton<AppointmentStatus>(
                    tooltip: 'More',
                    onSelected: (s) => _move(context, ref, s),
                    itemBuilder: (_) => [
                      for (final s in [...next.skip(1), ...secondary])
                        PopupMenuItem(value: s, child: Text(actionLabel(s))),
                    ],
                  ),
              ];
              if (box.maxWidth >= 560) return Row(children: [time, who, ...controls]);
              return Column(
                children: [
                  Row(children: [time, who]),
                  const SizedBox(height: 8),
                  Row(children: [...controls.take(1), const Spacer(), ...controls.skip(2)]),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
