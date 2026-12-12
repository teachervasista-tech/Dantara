import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';

DateFormat get _date => DateFormat('d MMM y');

String requestKindLabel(PatientRequestKind kind) => switch (kind) {
  PatientRequestKind.copy => tr.requestKindCopy,
  PatientRequestKind.correction => tr.requestKindCorrection,
  PatientRequestKind.withdrawConsent => tr.requestKindWithdrawConsent,
  PatientRequestKind.deletion => tr.requestKindDeletion,
  PatientRequestKind.complaint => tr.requestKindComplaint,
  PatientRequestKind.other => tr.requestKindOther,
};

/// The register, for owners and managers.
final patientRequestsProvider = FutureProvider.autoDispose<List<PatientRequest>>(
  (ref) => ref.watch(repositoryProvider).patientRequests(),
);

/// Asks what the patient wants and records it. Anyone on the staff may.
Future<void> recordPatientRequest(BuildContext context, WidgetRef ref, Patient patient) async {
  final recorded = await showDialog<DateTime>(
    context: context,
    builder: (_) => _RecordRequestDialog(patient: patient),
  );
  if (recorded != null && context.mounted) {
    ref.invalidate(patientRequestsProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.requestRecorded(_date.format(recorded)))));
  }
}

class _RecordRequestDialog extends ConsumerStatefulWidget {
  const _RecordRequestDialog({required this.patient});
  final Patient patient;

  @override
  ConsumerState<_RecordRequestDialog> createState() => _RecordRequestDialogState();
}

class _RecordRequestDialogState extends ConsumerState<_RecordRequestDialog> {
  final _details = TextEditingController();
  PatientRequestKind? _kind;
  late final DateTime _today = _dateOnly(ref.read(clockProvider)());
  late DateTime _received = _today;
  var _saving = false;
  String? _error;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _received,
      firstDate: _today.subtract(const Duration(days: 30)),
      lastDate: _today,
    );
    if (picked != null) setState(() => _received = _dateOnly(picked));
  }

  Future<void> _save() async {
    final kind = _kind!;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .recordPatientRequest(
            patientId: widget.patient.id,
            kind: kind,
            details: _details.text,
            receivedOn: _received == _today ? null : _received,
          );
      if (mounted) Navigator.of(context).pop(_received.add(Duration(days: kind.daysAllowed)));
    } on StateError catch (e) {
      setState(() => _error = trCore(e.message));
    } catch (e) {
      debugPrint('Recording the request failed: $e');
      setState(() => _error = tr.somethingWentWrongCheckTheInternet);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(tr.recordARequest),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.patient.fullName, style: text.titleSmall),
              const SizedBox(height: 4),
              Text(tr.recordARequestHelp, style: text.bodySmall),
              const SizedBox(height: 16),
              DropdownButtonFormField<PatientRequestKind>(
                key: const Key('request-kind'),
                initialValue: kind,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr.whatDidTheyAskFor),
                items: [
                  for (final k in PatientRequestKind.values)
                    DropdownMenuItem(value: k, child: Text(requestKindLabel(k))),
                ],
                onChanged: (k) => setState(() => _kind = k),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('request-details'),
                controller: _details,
                maxLines: 3,
                maxLength: 2000,
                decoration: InputDecoration(labelText: tr.requestDetails),
              ),
              Row(
                children: [
                  Expanded(child: Text(tr.receivedOn(_date.format(_received)))),
                  TextButton(key: const Key('request-date'), onPressed: _pickDate, child: Text(tr.changeDate)),
                ],
              ),
              if (kind != null)
                Text(
                  tr.requestDueBy(_date.format(_received.add(Duration(days: kind.daysAllowed)))),
                  key: const Key('request-due'),
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr.cancel)),
        FilledButton(
          key: const Key('request-save'),
          onPressed: kind == null || _saving ? null : _save,
          child: Text(tr.record),
        ),
      ],
    );
  }
}

/// Settings → Patients' requests: the register, most urgent first.
class PatientRequestsScreen extends ConsumerWidget {
  const PatientRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(patientRequestsProvider);
    final today = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: Text(tr.patientRequests)),
      body: switch (requests) {
        AsyncData(value: final list) when list.isEmpty => Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Text(tr.noRequestsYet, textAlign: TextAlign.center)),
        ),
        AsyncData(value: final list) => ListView(
          key: const Key('request-list'),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
          children: [for (final r in list) _RequestTile(request: r, today: today)],
        ),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(error is StateError ? trCore(error.message) : tr.somethingWentWrongCheckTheInternet),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _RequestTile extends ConsumerWidget {
  const _RequestTile({required this.request, required this.today});
  final PatientRequest request;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = request;
    final colors = Theme.of(context).colorScheme;
    final left = r.daysLeft(today);
    final String due;
    Color? dueColor;
    if (!r.isOpen) {
      due = tr.requestClosedBy(
        r.status == PatientRequestStatus.done ? tr.requestDone : tr.requestRefused,
        r.closedAt == null ? '' : _date.format(r.closedAt!),
        r.closedBy ?? tr.system,
      );
    } else if (left < 0) {
      due = tr.overdueSince(_date.format(r.dueOn));
      dueColor = colors.error;
    } else {
      due = left == 0 ? tr.requestDueToday : tr.dueOn(_date.format(r.dueOn));
      if (left <= 1) dueColor = colors.error;
    }
    return Card(
      key: ValueKey('request-${r.id}'),
      child: ListTile(
        leading: Icon(
          r.isOpen ? Icons.pending_actions_outlined : Icons.task_alt,
          color: r.isOpen ? (dueColor ?? colors.primary) : colors.outline,
        ),
        title: Text('${r.patientName ?? ''} · ${requestKindLabel(r.kind)}'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              due,
              style: TextStyle(color: dueColor, fontWeight: dueColor == null ? null : FontWeight.w600),
            ),
            if (r.details != null) Text(r.details!),
            if (r.outcome != null) Text(r.outcome!, style: const TextStyle(fontStyle: FontStyle.italic)),
            Text(
              tr.requestReceivedBy(_date.format(r.receivedOn), r.recordedBy ?? tr.system),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        isThreeLine: true,
        trailing: r.isOpen
            ? TextButton(
                key: ValueKey('close-${r.id}'),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _CloseRequestDialog(request: r),
                ),
                child: Text(tr.closeRequest),
              )
            : null,
      ),
    );
  }
}

class _CloseRequestDialog extends ConsumerStatefulWidget {
  const _CloseRequestDialog({required this.request});
  final PatientRequest request;

  @override
  ConsumerState<_CloseRequestDialog> createState() => _CloseRequestDialogState();
}

class _CloseRequestDialogState extends ConsumerState<_CloseRequestDialog> {
  final _outcome = TextEditingController();
  var _done = true;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _outcome.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_outcome.text.trim().isEmpty) {
      setState(() => _error = tr.sayWhatWasDone);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(repositoryProvider).closePatientRequest(widget.request.id, done: _done, outcome: _outcome.text);
      ref.invalidate(patientRequestsProvider);
      if (mounted) Navigator.of(context).pop();
      return;
    } on StateError catch (e) {
      setState(() => _error = trCore(e.message));
    } catch (e) {
      debugPrint('Closing the request failed: $e');
      setState(() => _error = tr.somethingWentWrongCheckTheInternet);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final note = switch (r.kind) {
      PatientRequestKind.deletion => tr.deletionNotYetHelp,
      PatientRequestKind.copy => tr.copyRequestHelp,
      _ => null,
    };
    return AlertDialog(
      title: Text(tr.closeRequest),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${r.patientName ?? ''} · ${requestKindLabel(r.kind)}', style: Theme.of(context).textTheme.titleSmall),
              if (note != null)
                Padding(
                  key: const Key('close-note'),
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(note, style: Theme.of(context).textTheme.bodySmall),
                ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                key: const Key('close-status'),
                segments: [
                  ButtonSegment(value: true, label: Text(tr.requestDone)),
                  ButtonSegment(value: false, label: Text(tr.requestRefused)),
                ],
                selected: {_done},
                onSelectionChanged: (s) => setState(() => _done = s.single),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('close-outcome'),
                controller: _outcome,
                maxLines: 3,
                maxLength: 2000,
                decoration: InputDecoration(labelText: tr.whatWasDone, errorText: _error),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr.cancel)),
        FilledButton(
          key: const Key('close-save'),
          onPressed: _saving ? null : _save,
          child: Text(tr.closeRequest),
        ),
      ],
    );
  }
}
