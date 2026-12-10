import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../billing/payment_dialogs.dart' show sendOnWhatsApp;
import '../common/formatting.dart';
import '../patients/patient_picker.dart';
import 'booking_sheet.dart';

final _short = DateFormat('d MMM');

/// Patients waiting for an earlier or suitable slot.
class WaitlistTab extends ConsumerWidget {
  const WaitlistTab({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final patient = await showDialog<Patient>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add to waitlist'),
        content: SizedBox(width: 420, child: PatientPicker(onSelected: (p) => Navigator.pop(ctx, p))),
      ),
    );
    if (patient == null || !context.mounted) return;
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(patient.fullName),
        content: TextField(
          controller: note,
          decoration: const InputDecoration(labelText: 'Preference (e.g. evenings, Saturday)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(repositoryProvider).addToWaitlist(patientId: patient.id, note: note.text.trim());
      invalidateSchedule(ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(waitlistProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'waitlist-add',
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.playlist_add),
        label: const Text('Add'),
      ),
      body: asyncView(
        entries,
        (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.playlist_add_check,
                title: 'Nobody is waiting.',
                message: 'Add patients who want an earlier slot, then book them when one opens.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final w in list)
                    Card(
                      child: ListTile(
                        title: Text(w.patientName),
                        subtitle: Text(
                          [
                            if (w.procedureName != null) w.procedureName!,
                            if (w.note?.isNotEmpty == true) w.note!,
                            'since ${_short.format(w.createdAt)}',
                          ].join(' · '),
                        ),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'Remove',
                              icon: const Icon(Icons.close),
                              onPressed: () async {
                                await ref.read(repositoryProvider).resolveWaitlist(w.id);
                                invalidateSchedule(ref);
                              },
                            ),
                            FilledButton.tonal(
                              onPressed: () => showBookingSheet(context, waitlistEntry: w),
                              child: const Text('Book'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Follow-ups that are due: cleanings, post-op checks, ortho adjustments.
class RecallsTab extends ConsumerWidget {
  const RecallsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recalls = ref.watch(recallsProvider);
    final today = ref.watch(clockProvider)();
    return asyncView(recalls, (list) {
      final open = list.where((r) => r.isOpen).toList();
      if (open.isEmpty) return const EmptyState(icon: Icons.notifications_none, title: 'No recalls due.');
      final groups = {
        for (final b in RecallBucket.values) b: open.where((r) => recallBucket(r.dueDate, today) == b).toList(),
      };
      const titles = {
        RecallBucket.overdue: 'Overdue',
        RecallBucket.thisWeek: 'Due this week',
        RecallBucket.later: 'Later',
      };
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final MapEntry(key: bucket, value: items) in groups.entries)
            if (items.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  '${titles[bucket]} (${items.length})',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: bucket == RecallBucket.overdue ? Theme.of(context).colorScheme.error : null),
                ),
              ),
              for (final r in items) _RecallTile(recall: r, today: today),
            ],
          const SizedBox(height: 8),
          Text(
            'Patients who agreed to WhatsApp get a recall message automatically a week before the due date. '
            'Send one now, or call and mark them contacted.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    });
  }
}

class _RecallTile extends ConsumerWidget {
  const _RecallTile({required this.recall, required this.today});
  final Recall recall;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = recall;
    final days = dateOnly(r.dueDate).difference(dateOnly(today)).inDays;
    final when = days < 0 ? '${-days} days overdue' : (days == 0 ? 'due today' : 'due in $days days');
    Future<void> set(RecallStatus s) async {
      await ref.read(repositoryProvider).setRecallStatus(r.id, s);
      invalidateSchedule(ref);
    }

    Future<void> whatsApp() async {
      final status = await sendOnWhatsApp(
        context,
        ref,
        patientId: r.patientId,
        kind: MessageKind.recall,
        what: 'Recall',
        relatedType: 'recall',
        relatedId: r.id,
        vars: {'reason': r.reason},
      );
      if (status == MessageStatus.queued) await set(RecallStatus.messaged);
    }

    return Card(
      child: ListTile(
        title: Text(r.patientName),
        subtitle: Text([r.reason, when, if (r.patientPhone != null) r.patientPhone!].join(' · ')),
        leading: r.status == RecallStatus.messaged
            ? const Tooltip(message: 'Contacted', child: Icon(Icons.mark_chat_read_outlined))
            : const Icon(Icons.notifications_active_outlined),
        trailing: Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (r.status == RecallStatus.due)
              IconButton(
                key: ValueKey('recall-whatsapp-${r.id}'),
                tooltip: 'Send on WhatsApp',
                onPressed: whatsApp,
                icon: const Icon(Icons.chat_outlined),
              ),
            PopupMenuButton<RecallStatus>(
              tooltip: 'More',
              onSelected: set,
              itemBuilder: (_) => [
                if (r.status == RecallStatus.due)
                  const PopupMenuItem(value: RecallStatus.messaged, child: Text('Mark contacted')),
                const PopupMenuItem(value: RecallStatus.dismissed, child: Text('Dismiss')),
              ],
            ),
            FilledButton.tonal(
              key: ValueKey('recall-book-${r.id}'),
              onPressed: () => showBookingSheet(context, recall: r, day: today),
              child: const Text('Book'),
            ),
          ],
        ),
      ),
    );
  }
}
