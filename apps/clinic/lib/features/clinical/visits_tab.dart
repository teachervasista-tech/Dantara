import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

final visitDateFormat = DateFormat('EEE d MMM y, h:mm a');

/// The patient's visit notes, newest first.
class VisitsTab extends ConsumerWidget {
  const VisitsTab({super.key, required this.patient});
  final Patient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final encounters = ref.watch(encountersProvider(patient.id));
    final prescriptions = ref.watch(prescriptionsProvider(patient.id)).value ?? const <Prescription>[];
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-visit',
        onPressed: () => context.go('/patients/${patient.id}/visits/new'),
        icon: const Icon(Icons.note_add_outlined),
        label: const Text('New visit note'),
      ),
      body: asyncView(
        encounters,
        (list) => list.isEmpty
            ? const EmptyState(
                icon: Icons.note_alt_outlined,
                title: 'No visit notes yet.',
                message: 'Start a note to record the complaint, findings and treatment.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final e in list)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        key: ValueKey('visit-${e.id}'),
                        title: Text(
                          e.diagnosis.isNotEmpty
                              ? e.diagnosis
                              : (e.chiefComplaint.isNotEmpty ? e.chiefComplaint : 'Visit'),
                        ),
                        subtitle: Text(
                          [
                            visitDateFormat.format(e.date),
                            if (e.dentistName != null) e.dentistName!,
                            if (e.treatmentDone.isNotEmpty) e.treatmentDone,
                            if (prescriptions.any((p) => p.encounterId == e.id)) 'prescription issued',
                            if (e.addenda.isNotEmpty) '${e.addenda.length} addendum',
                          ].join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: StatusPill(
                          label: e.isSigned ? 'Signed' : 'Draft',
                          tone: e.isSigned ? StatusTone.success : StatusTone.waiting,
                          icon: e.isSigned ? Icons.lock_outline : Icons.edit_outlined,
                        ),
                        onTap: () => context.go('/patients/${patient.id}/visits/${e.id}'),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
