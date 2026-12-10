import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/document_preview.dart';
import '../common/formatting.dart';
import '../common/pdf_theme.dart';
import 'files_tab.dart';
import 'prescription_sheet.dart';
import 'upload.dart';
import 'visits_tab.dart';

/// A visit note: complaint, diagnosis, treatment done (ticking plan items),
/// prescriptions and files. Drafts are editable; signed notes take addenda only.
class EncounterScreen extends ConsumerStatefulWidget {
  const EncounterScreen({super.key, required this.patientId, required this.encounterId});
  final String patientId;

  /// 'new' for a new note.
  final String encounterId;

  @override
  ConsumerState<EncounterScreen> createState() => _EncounterScreenState();
}

class _EncounterScreenState extends ConsumerState<EncounterScreen> {
  Encounter? _enc;
  StaffMember? _dentist;
  final _cc = TextEditingController();
  final _dx = TextEditingController();
  final _notes = TextEditingController();
  final _done = TextEditingController();
  final _materials = TextEditingController();
  final _next = TextEditingController();
  final _bp = TextEditingController();
  final _doneItems = <String>{};
  var _busy = false;
  String? _error;

  List<TextEditingController> get _controllers => [_cc, _dx, _notes, _done, _materials, _next, _bp];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(repositoryProvider);
    try {
      final dentists = await repo.dentists();
      final me = await repo.me();
      final enc = widget.encounterId == 'new'
          ? Encounter(
              id: '',
              patientId: widget.patientId,
              date: ref.read(clockProvider)(),
              dentistId: dentists.any((d) => d.id == me.id) ? me.id : null,
              dentistName: dentists.any((d) => d.id == me.id) ? me.name : null,
            )
          : await repo.encounter(widget.patientId, widget.encounterId);
      if (!mounted) return;
      setState(() => _show(enc, dentists));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  void _show(Encounter e, List<StaffMember> dentists) {
    _enc = e;
    _dentist = dentists.where((d) => d.id == e.dentistId).firstOrNull;
    _cc.text = e.chiefComplaint;
    _dx.text = e.diagnosis;
    _notes.text = e.notes;
    _done.text = e.treatmentDone;
    _materials.text = e.materialsUsed;
    _next.text = e.nextVisitPlan;
    _bp.text = e.bloodPressure ?? '';
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  Encounter _fromForm() => _enc!.copyWith(
    chiefComplaint: _cc.text.trim(),
    diagnosis: _dx.text.trim(),
    notes: _notes.text.trim(),
    treatmentDone: _done.text.trim(),
    materialsUsed: _materials.text.trim(),
    nextVisitPlan: _next.text.trim(),
    bloodPressure: _bp.text.trim(),
    dentistId: _dentist?.id,
    dentistName: _dentist?.name,
  );

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  /// Saves the draft, completes ticked plan items, and optionally signs.
  Future<Encounter?> _save({bool sign = false, bool quiet = false}) async {
    final repo = ref.read(repositoryProvider);
    setState(() => _busy = true);
    try {
      var e = _fromForm();
      if (sign) {
        final problems = e.signingProblems();
        if (problems.isNotEmpty) {
          _snack(problems.join(' '));
          return null;
        }
      }
      e = await repo.saveEncounter(e);
      final items = ref.read(planItemsProvider(widget.patientId)).value ?? const <PlanItem>[];
      for (final item in items.where((i) => _doneItems.contains(i.id))) {
        await repo.completePlanItem(widget.patientId, item, encounterId: e.id);
      }
      _doneItems.clear();
      if (sign) e = await repo.signEncounter(e);
      invalidatePatientRecords(ref, widget.patientId);
      if (mounted) setState(() => _enc = e);
      if (!quiet) _snack(sign ? 'Visit note signed.' : 'Draft saved.');
      return e;
    } on StateError catch (err) {
      _snack(err.message);
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmSign() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign visit note?'),
        content: const Text(
          'A signed note becomes part of the medical record and cannot be edited. '
          'Later corrections are added as addenda.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            key: const Key('confirm-sign'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign'),
          ),
        ],
      ),
    );
    if (ok == true) await _save(sign: true);
  }

  Future<void> _addendum() async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add addendum'),
        content: TextField(key: const Key('addendum-text'), controller: c, maxLines: 4, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            key: const Key('addendum-save'),
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    final updated = await ref.read(repositoryProvider).addAddendum(_enc!, text);
    invalidatePatientRecords(ref, widget.patientId);
    setState(() => _enc = updated);
  }

  Future<String?> _ensureSaved() async {
    if (_enc!.id.isNotEmpty) return _enc!.id;
    // Saved automatically before attaching files or prescriptions; no snackbar,
    // which would cover the sheet that opens next.
    return (await _save(quiet: true))?.id;
  }

  Future<void> _writePrescription(Patient patient) async {
    final id = await _ensureSaved();
    if (id == null || !mounted) return;
    final result = await showPrescriptionSheet(context, patient);
    if (result == null) return;
    await ref
        .read(repositoryProvider)
        .issuePrescription(
          Prescription(
            id: '',
            patientId: patient.id,
            encounterId: id,
            date: ref.read(clockProvider)(),
            items: result.items,
            notes: result.notes,
          ),
        );
    ref.invalidate(prescriptionsProvider(patient.id));
  }

  Future<void> _print(Patient patient, Prescription rx) => previewDocument(
    context,
    name: 'Prescription ${patient.fullName}',
    load: () async => buildPrescriptionPdf(
      clinic: await ref.read(clinicProfileProvider.future),
      patient: patient,
      prescription: rx,
      today: ref.read(clockProvider)(),
      theme: await ref.read(pdfThemeProvider.future),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(patientProvider(widget.patientId)).value;
    final enc = _enc;
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(_error!)),
      );
    }
    if (enc == null || patient == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final locked = enc.isSigned;
    final dentists = ref.watch(dentistsProvider).value ?? const <StaffMember>[];
    final plan = ref.watch(planItemsProvider(widget.patientId)).value ?? const <PlanItem>[];
    final open = plan.where((i) => i.status == PlanItemStatus.planned || i.status == PlanItemStatus.scheduled).toList();
    final rxs = (ref.watch(prescriptionsProvider(widget.patientId)).value ?? const <Prescription>[])
        .where((p) => enc.id.isNotEmpty && p.encounterId == enc.id)
        .toList();
    final files = (ref.watch(attachmentsProvider(widget.patientId)).value ?? const <Attachment>[])
        .where((a) => enc.id.isNotEmpty && a.encounterId == enc.id)
        .toList();
    final text = Theme.of(context).textTheme;
    final bpWarning = bloodPressureWarning(_bp.text);
    const gap = SizedBox(height: 12);

    Widget field(String label, TextEditingController c, {String? key, int lines = 1}) => TextField(
      key: key == null ? null : Key(key),
      controller: c,
      enabled: !locked,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 8,
      decoration: InputDecoration(labelText: label),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('${patient.fullName} · ${enc.id.isEmpty ? 'New visit' : visitDateFormat.format(enc.date)}'),
        actions: [
          if (!locked) ...[
            TextButton(key: const Key('save-draft'), onPressed: _busy ? null : _save, child: const Text('Save draft')),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                key: const Key('sign'),
                onPressed: _busy ? null : _confirmSign,
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Sign'),
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                key: const Key('add-addendum'),
                onPressed: _addendum,
                icon: const Icon(Icons.post_add),
                label: const Text('Addendum'),
              ),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: SingleChildScrollView(
            key: const Key('encounter-scroll'),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (locked)
                  Card(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: Text('Signed by ${enc.dentistName ?? 'dentist'}'),
                      subtitle: Text(visitDateFormat.format(enc.signedAt!)),
                    ),
                  ),
                if (patient.alerts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Alerts: ${patient.alerts.map((a) => a.description).join(', ')}',
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<StaffMember>(
                        initialValue: _dentist,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Treating dentist'),
                        items: [for (final d in dentists) DropdownMenuItem(value: d, child: Text(d.name))],
                        onChanged: locked ? null : (d) => setState(() => _dentist = d),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        key: const Key('bp'),
                        controller: _bp,
                        enabled: !locked,
                        decoration: const InputDecoration(labelText: 'BP (mmHg)', hintText: '120/80'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                if (bpWarning != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(bpWarning, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                gap,
                field('Chief complaint', _cc, key: 'cc'),
                gap,
                field('Diagnosis', _dx, key: 'dx'),
                if (!locked)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final d in commonDiagnoses)
                          ActionChip(
                            label: Text(d),
                            onPressed: () =>
                                setState(() => _dx.text = _dx.text.trim().isEmpty ? d : '${_dx.text.trim()}; $d'),
                          ),
                      ],
                    ),
                  ),
                gap,
                field('Clinical notes / findings', _notes, key: 'notes', lines: 3),
                const Divider(height: 32),
                Text('Treatment done', style: text.titleMedium),
                if (!locked && open.isNotEmpty) ...[
                  Text('Tick planned items completed in this visit:', style: text.bodySmall),
                  for (final i in open)
                    CheckboxListTile(
                      key: ValueKey('done-${i.id}'),
                      contentPadding: EdgeInsets.zero,
                      value: _doneItems.contains(i.id),
                      title: Text(i.displayName),
                      onChanged: (v) => setState(() {
                        if (v!) {
                          _doneItems.add(i.id);
                          if (!_done.text.contains(i.displayName)) {
                            _done.text = _done.text.trim().isEmpty
                                ? i.displayName
                                : '${_done.text.trim()}\n${i.displayName}';
                          }
                        } else {
                          _doneItems.remove(i.id);
                        }
                      }),
                    ),
                ],
                field('Treatment performed', _done, key: 'done', lines: 2),
                gap,
                field('Materials used', _materials, key: 'materials'),
                gap,
                field('Next visit plan', _next, key: 'next'),
                const Divider(height: 32),
                Row(
                  children: [
                    Expanded(child: Text('Prescriptions', style: text.titleMedium)),
                    TextButton.icon(
                      key: const Key('write-rx'),
                      onPressed: () => _writePrescription(patient),
                      icon: const Icon(Icons.medication_outlined),
                      label: const Text('Write prescription'),
                    ),
                  ],
                ),
                for (final rx in rxs)
                  Card(
                    child: ListTile(
                      title: Text(rx.items.map((i) => i.drug).join(', ')),
                      subtitle: Text('${rx.prescriberName ?? ''} · ${visitDateFormat.format(rx.date)}'),
                      trailing: IconButton(
                        key: ValueKey('print-${rx.id}'),
                        tooltip: 'Print',
                        icon: const Icon(Icons.print_outlined),
                        onPressed: () => _print(patient, rx),
                      ),
                    ),
                  ),
                const Divider(height: 32),
                Row(
                  children: [
                    Expanded(child: Text('Photos and X-rays', style: text.titleMedium)),
                    if (canAddFiles(ref.watch(meProvider).value?.role))
                      TextButton.icon(
                        key: const Key('attach'),
                        onPressed: () async {
                          final id = await _ensureSaved();
                          if (id != null && context.mounted) {
                            await uploadFlow(context, ref, patientId: patient.id, encounterId: id);
                          }
                        },
                        icon: const Icon(Icons.attach_file),
                        label: const Text('Attach'),
                      ),
                  ],
                ),
                if (files.isNotEmpty)
                  SizedBox(
                    height: 130,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final f in files)
                          SizedBox(
                            width: 130,
                            child: AttachmentTile(attachment: f, siblings: files),
                          ),
                      ],
                    ),
                  ),
                if (enc.addenda.isNotEmpty) ...[
                  const Divider(height: 32),
                  Text('Addenda', style: text.titleMedium),
                  for (final a in enc.addenda)
                    ListTile(
                      leading: const Icon(Icons.subdirectory_arrow_right),
                      title: Text(a.text),
                      subtitle: Text('${a.authorName ?? ''} · ${visitDateFormat.format(a.at)}'),
                    ),
                ],
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
