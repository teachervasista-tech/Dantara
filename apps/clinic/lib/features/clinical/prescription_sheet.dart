import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';

/// Writes a prescription: quick picks for common dental medicines, editable
/// dose lines, and live allergy / interaction warnings from the patient's alerts.
Future<({List<PrescriptionItem> items, String notes})?> showPrescriptionSheet(BuildContext context, Patient patient) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _PrescriptionSheet(patient: patient),
    );

class _Line {
  _Line(PrescriptionItem i)
    : drug = TextEditingController(text: i.drug),
      dose = TextEditingController(text: i.dose),
      frequency = TextEditingController(text: i.frequency),
      duration = TextEditingController(text: i.duration),
      instructions = TextEditingController(text: i.instructions);
  final TextEditingController drug, dose, frequency, duration, instructions;

  PrescriptionItem get item => PrescriptionItem(
    drug: drug.text.trim(),
    dose: dose.text.trim(),
    frequency: frequency.text.trim(),
    duration: duration.text.trim(),
    instructions: instructions.text.trim(),
  );

  void dispose() {
    for (final c in [drug, dose, frequency, duration, instructions]) {
      c.dispose();
    }
  }
}

class _PrescriptionSheet extends StatefulWidget {
  const _PrescriptionSheet({required this.patient});
  final Patient patient;
  @override
  State<_PrescriptionSheet> createState() => _PrescriptionSheetState();
}

class _PrescriptionSheetState extends State<_PrescriptionSheet> {
  final _lines = <_Line>[];
  final _notes = TextEditingController();
  var _reviewed = false;

  @override
  void dispose() {
    for (final l in _lines) {
      l.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  void _add(PrescriptionItem item) => setState(() {
    _lines.add(_Line(item));
    _reviewed = false;
  });

  @override
  Widget build(BuildContext context) {
    final items = _lines.map((l) => l.item).where((i) => i.drug.isNotEmpty).toList();
    final warnings = prescriptionWarnings(items, widget.patient.alerts);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Prescription for ${widget.patient.fullName}', style: text.titleLarge),
            if (widget.patient.alerts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Alerts: ${widget.patient.alerts.map((a) => a.description).join(', ')}',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            const SizedBox(height: 12),
            Text('Quick add', style: text.labelLarge),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in drugTemplates) ActionChip(label: Text(t.drug), onPressed: () => _add(t)),
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('Other medicine'),
                  onPressed: () => _add(const PrescriptionItem(drug: '')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final (i, l) in _lines.indexed)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: Key('rx-drug-$i'),
                              controller: l.drug,
                              decoration: InputDecoration(labelText: 'Medicine ${i + 1}'),
                              onChanged: (_) => setState(() => _reviewed = false),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => setState(() => _lines.removeAt(i).dispose()),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: l.dose,
                              decoration: const InputDecoration(labelText: 'Dose'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: l.frequency,
                              decoration: const InputDecoration(labelText: 'How often'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: l.duration,
                              decoration: const InputDecoration(labelText: 'For'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: l.instructions,
                        decoration: const InputDecoration(labelText: 'Instructions'),
                      ),
                    ],
                  ),
                ),
              ),
            if (warnings.isNotEmpty)
              Card(
                color: scheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final w in warnings)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.warning_amber_rounded, color: scheme.error, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(w, style: TextStyle(color: scheme.onErrorContainer)),
                              ),
                            ],
                          ),
                        ),
                      CheckboxListTile(
                        key: const Key('rx-reviewed'),
                        contentPadding: EdgeInsets.zero,
                        value: _reviewed,
                        onChanged: (v) => setState(() => _reviewed = v!),
                        title: const Text('I have reviewed these warnings and want to prescribe anyway'),
                      ),
                    ],
                  ),
                ),
              ),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Advice (optional)'),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('rx-issue'),
              icon: const Icon(Icons.check),
              label: const Text('Issue prescription'),
              onPressed: items.isEmpty || (warnings.isNotEmpty && !_reviewed)
                  ? null
                  : () => Navigator.pop(context, (items: items, notes: _notes.text.trim())),
            ),
          ],
        ),
      ),
    );
  }
}
