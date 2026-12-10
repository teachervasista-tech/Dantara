import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

/// The usual next steps of a visit, in order.
const _forward = [
  AppointmentStatus.confirmed,
  AppointmentStatus.arrived,
  AppointmentStatus.inChair,
  AppointmentStatus.completed,
];

/// Forward moves from [s], the most likely first.
List<AppointmentStatus> forwardMoves(AppointmentStatus s) => _forward.where(s.canMoveTo).toList();

/// Moves that end the visit without treatment. They cannot be undone.
List<AppointmentStatus> endingMoves(AppointmentStatus s) =>
    [AppointmentStatus.noShow, AppointmentStatus.cancelled].where(s.canMoveTo).toList();

/// Moves an appointment to [next], asking first when it cannot be undone.
/// Returns whether it moved.
Future<bool> moveAppointment(BuildContext context, WidgetRef ref, Appointment a, AppointmentStatus next) async {
  if (next == AppointmentStatus.noShow || next == AppointmentStatus.cancelled) {
    final cancelling = next == AppointmentStatus.cancelled;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: Text(cancelling ? 'Cancel this appointment?' : 'Mark as no-show?'),
          content: Text(
            '${a.patientName}, ${timeFormat.format(a.startsAt)} on ${dayFormat.format(a.startsAt)}. '
            'The chair time is freed and this cannot be undone.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep appointment')),
            FilledButton(
              key: const Key('confirm-end-visit'),
              style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(cancelling ? 'Cancel appointment' : 'Mark no-show'),
            ),
          ],
        );
      },
    );
    if (ok != true || !context.mounted) return false;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await ref.read(repositoryProvider).setAppointmentStatus(a, next);
    return true;
  } catch (e) {
    if (context.mounted) showMessage(context, friendlyError(e));
    return false;
  } finally {
    // Refresh either way: a refusal usually means someone else changed it.
    refreshSchedule(container);
  }
}
