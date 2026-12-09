import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

/// Picks a procedure from the catalogue (search by name or code).
Future<Procedure?> pickProcedure(BuildContext context, {String title = 'Add procedure'}) => showDialog<Procedure>(
  context: context,
  builder: (_) => _ProcedurePicker(title: title),
);

class _ProcedurePicker extends ConsumerStatefulWidget {
  const _ProcedurePicker({required this.title});
  final String title;
  @override
  ConsumerState<_ProcedurePicker> createState() => _ProcedurePickerState();
}

class _ProcedurePickerState extends ConsumerState<_ProcedurePicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final procs = ref.watch(proceduresProvider);
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          children: [
            TextField(
              key: const Key('procedure-search'),
              autofocus: true,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name or code'),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
            Expanded(
              child: asyncView(procs, (list) {
                final shown = list
                    .where(
                      (p) => _query.isEmpty || p.name.toLowerCase().contains(_query) || p.code.toLowerCase() == _query,
                    )
                    .toList();
                return ListView(
                  children: [
                    for (final p in shown)
                      ListTile(
                        title: Text(p.name),
                        subtitle: Text(
                          [
                            p.code,
                            '${p.minutes} min',
                            if (p.tax.treatment == TaxTreatment.taxable) 'GST ${p.tax.rateBps / 100}%',
                          ].join(' · '),
                        ),
                        trailing: Text(inr(p.price)),
                        onTap: () => Navigator.pop(context, p),
                      ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}

/// Asks for a rupee amount. Returns null on cancel.
Future<Money?> askAmount(BuildContext context, {required String title, Money initial = Money.none, String? help}) =>
    showDialog<Money>(
      context: context,
      builder: (_) => _AmountDialog(title: title, initial: initial, help: help),
    );

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({required this.title, required this.initial, this.help});
  final String title;
  final Money initial;
  final String? help;
  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _controller = TextEditingController(
    text: widget.initial.isZero
        ? ''
        : (widget.initial.paise / 100).toStringAsFixed(widget.initial.paise % 100 == 0 ? 0 : 2),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    final value = text.isEmpty ? 0.0 : double.tryParse(text);
    if (value == null || value < 0) {
      setState(() => _error = 'Enter an amount in rupees');
      return;
    }
    Navigator.pop(context, Money.rupees(value));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const Key('amount'),
      controller: _controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      decoration: InputDecoration(prefixText: '₹ ', helperText: widget.help, errorText: _error),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('amount-ok'), onPressed: _save, child: const Text('Save')),
    ],
  );
}

/// What the item sheet decided.
sealed class PlanItemEdit {}

class SaveItem extends PlanItemEdit {
  SaveItem(this.item);
  final PlanItem item;
}

class RemoveItem extends PlanItemEdit {}

/// Edits an item's visit, discount and alternative option.
Future<PlanItemEdit?> editPlanItem(BuildContext context, PlanItem item, {required List<String> existingGroups}) =>
    showModalBottomSheet<PlanItemEdit>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PlanItemSheet(item: item, existingGroups: existingGroups),
    );

class _PlanItemSheet extends StatefulWidget {
  const _PlanItemSheet({required this.item, required this.existingGroups});
  final PlanItem item;
  final List<String> existingGroups;
  @override
  State<_PlanItemSheet> createState() => _PlanItemSheetState();
}

class _PlanItemSheetState extends State<_PlanItemSheet> {
  late var _phase = widget.item.phase;
  late final _discount = TextEditingController(
    text: widget.item.discount.isZero ? '' : (widget.item.discount.paise / 100).toStringAsFixed(0),
  );
  late var _isAlternative = widget.item.isAlternative;
  late final _group = TextEditingController(
    text: widget.item.optionGroup ?? (widget.item.tooth != null ? 'Tooth ${widget.item.tooth!.fdi}' : ''),
  );
  late var _key = widget.item.optionKey ?? 'A';
  late final _label = TextEditingController(text: widget.item.optionLabel ?? '');
  String? _error;

  @override
  void dispose() {
    _discount.dispose();
    _group.dispose();
    _label.dispose();
    super.dispose();
  }

  void _save() {
    final rupees = _discount.text.trim().isEmpty ? 0.0 : double.tryParse(_discount.text.trim());
    if (rupees == null) {
      setState(() => _error = 'Enter the discount in rupees');
      return;
    }
    final updated = _isAlternative
        ? widget.item.copyWith(
            phase: _phase,
            discount: Money.rupees(rupees),
            optionGroup: _group.text.trim(),
            optionKey: _key,
            optionLabel: _label.text.trim(),
          )
        : widget.item.copyWith(phase: _phase, discount: Money.rupees(rupees), clearOption: true);
    if (updated.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(context, SaveItem(updated));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.item.displayName, style: text.titleMedium),
            Text('${inr(widget.item.price)} · ${widget.item.chairMinutes} min', style: text.bodySmall),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Text('Visit')),
                IconButton(
                  key: const Key('phase-down'),
                  onPressed: _phase > 1 ? () => setState(() => _phase--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$_phase', key: const Key('phase'), style: text.titleMedium),
                IconButton(
                  key: const Key('phase-up'),
                  onPressed: () => setState(() => _phase++),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            TextField(
              key: const Key('item-discount'),
              controller: _discount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              decoration: const InputDecoration(labelText: 'Discount', prefixText: '₹ '),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('alternative'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Offer as an alternative'),
              subtitle: const Text('The patient chooses one option in each set, e.g. root canal + crown or implant.'),
              value: _isAlternative,
              onChanged: (v) => setState(() => _isAlternative = v),
            ),
            if (_isAlternative) ...[
              TextField(
                key: const Key('option-group'),
                controller: _group,
                decoration: const InputDecoration(
                  labelText: 'Set of alternatives',
                  helperText: 'Items in the same set are alternatives',
                ),
              ),
              if (widget.existingGroups.isNotEmpty)
                Wrap(
                  spacing: 6,
                  children: [
                    for (final g in widget.existingGroups)
                      ActionChip(label: Text(g), onPressed: () => setState(() => _group.text = g)),
                  ],
                ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: [
                  for (final k in ['A', 'B', 'C', 'D']) ButtonSegment(value: k, label: Text('Option $k')),
                ],
                selected: {_key},
                onSelectionChanged: (s) => setState(() => _key = s.first),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('option-label'),
                controller: _label,
                decoration: const InputDecoration(
                  labelText: 'Option name shown to the patient',
                  hintText: 'e.g. Save the tooth',
                ),
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.item.status == PlanItemStatus.planned)
                  TextButton.icon(
                    key: const Key('remove-item'),
                    onPressed: () => Navigator.pop(context, RemoveItem()),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Remove'),
                  ),
                const Spacer(),
                FilledButton(key: const Key('save-item'), onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
