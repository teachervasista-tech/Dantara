import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../billing/payment_dialogs.dart' show sendOnWhatsApp;
import '../common/formatting.dart';
import '../patients/patient_picker.dart';
import 'booking_sheet.dart';

DateFormat get _short => DateFormat('d MMM');

/// Patients waiting for an earlier or suitable slot.
class WaitlistTab extends ConsumerWidget {
  const WaitlistTab({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final patient = await showDialog<Patient>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.addToWaitlist),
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
          decoration: InputDecoration(labelText: tr.preferenceEGEveningsSaturday),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr.cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr.add)),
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
        label: Text(tr.add),
      ),
      body: asyncView(
        entries,
        (list) => list.isEmpty
            ? EmptyState(
                icon: Icons.playlist_add_check,
                title: tr.nobodyIsWaiting,
                message: tr.addPatientsWhoWantAnEarlier,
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
                            tr.since(_short.format(w.createdAt)),
                          ].join(' · '),
                        ),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: tr.remove,
                              icon: const Icon(Icons.close),
                              onPressed: () async {
                                await ref.read(repositoryProvider).resolveWaitlist(w.id);
                                invalidateSchedule(ref);
                              },
                            ),
                            FilledButton.tonal(
                              onPressed: () => showBookingSheet(context, waitlistEntry: w),
                              child: Text(tr.book),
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
      if (open.isEmpty) return EmptyState(icon: Icons.notifications_none, title: tr.noRecallsDue);
      final groups = {
        for (final b in RecallBucket.values) b: open.where((r) => recallBucket(r.dueDate, today) == b).toList(),
      };
      final titles = {
        RecallBucket.overdue: tr.overdue,
        RecallBucket.thisWeek: tr.dueThisWeek,
        RecallBucket.later: tr.later,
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
          Text(tr.patientsWhoAgreedToWhatsappGet, style: Theme.of(context).textTheme.bodySmall),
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
    final when = days < 0 ? tr.daysOverdue(-days) : (days == 0 ? tr.dueToday : tr.dueInDays(days));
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
        what: tr.recall,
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
            ? Tooltip(message: tr.contacted, child: Icon(Icons.mark_chat_read_outlined))
            : const Icon(Icons.notifications_active_outlined),
        trailing: Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (r.status == RecallStatus.due)
              IconButton(
                key: ValueKey('recall-whatsapp-${r.id}'),
                tooltip: tr.sendOnWhatsapp,
                onPressed: whatsApp,
                icon: const Icon(Icons.chat_outlined),
              ),
            PopupMenuButton<RecallStatus>(
              tooltip: tr.more,
              onSelected: set,
              itemBuilder: (_) => [
                if (r.status == RecallStatus.due)
                  PopupMenuItem(value: RecallStatus.messaged, child: Text(tr.markContacted)),
                PopupMenuItem(value: RecallStatus.dismissed, child: Text(tr.dismiss)),
              ],
            ),
            FilledButton.tonal(
              key: ValueKey('recall-book-${r.id}'),
              onPressed: () => showBookingSheet(context, recall: r, day: today),
              child: Text(tr.book),
            ),
          ],
        ),
      ),
    );
  }
}
