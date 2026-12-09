import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../billing/payment_dialogs.dart' show sendOnWhatsApp;
import '../common/formatting.dart';

/// Details and actions for one appointment: status changes, opening the
/// patient and, once the visit is completed, sending after-care instructions.
Future<void> showAppointmentSheet(BuildContext context, Appointment a) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (_) => _AppointmentSheet(appointment: a),
);

class _AppointmentSheet extends ConsumerWidget {
  const _AppointmentSheet({required this.appointment});
  final Appointment appointment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final text = Theme.of(context).textTheme;
    final moves = AppointmentStatus.values.where(a.status.canMoveTo).toList();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a.patientName, style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${timeFormat.format(a.startsAt)}–${timeFormat.format(a.endsAt)} · ${dayFormat.format(a.startsAt)}',
              style: text.bodyMedium,
            ),
            Text([a.procedureName, a.chairName, a.dentistName].nonNulls.join(' · '), style: text.bodySmall),
            if (a.notes != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(a.notes!)),
            const SizedBox(height: 8),
            Chip(label: Text(statusLabel(a.status))),
            if (!a.status.isTerminal)
              Text('Tip: long-press an appointment on the grid and drag it to move it.', style: text.bodySmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in moves)
                  FilledButton.tonal(
                    key: Key('move-${s.name}'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      Navigator.pop(context);
                      try {
                        await ref.read(repositoryProvider).setAppointmentStatus(a, s);
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text('$e')));
                      }
                      invalidateSchedule(ref);
                    },
                    child: Text(actionLabel(s)),
                  ),
                if (a.status == AppointmentStatus.completed)
                  OutlinedButton.icon(
                    key: const Key('send-aftercare'),
                    icon: const Icon(Icons.healing_outlined),
                    label: const Text('Send after-care on WhatsApp'),
                    onPressed: () async {
                      // Close only after queueing: the sheet's ref is gone once it closes.
                      await sendOnWhatsApp(
                        context,
                        ref,
                        patientId: a.patientId,
                        kind: MessageKind.postOp,
                        what: 'After-care link',
                        relatedType: 'appointment',
                        relatedId: a.id,
                        vars: {'procedure': a.procedureName ?? 'visit'},
                      );
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.person_outline),
                  label: const Text('Open patient'),
                  onPressed: () {
                    Navigator.pop(context);
                    context.go('/patients/${a.patientId}');
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
