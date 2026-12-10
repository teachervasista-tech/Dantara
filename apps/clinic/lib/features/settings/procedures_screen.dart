import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

/// Procedure master: price, chair time, tax treatment and recall interval.
class ProceduresScreen extends ConsumerWidget {
  const ProceduresScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Procedure? p]) async {
    final saved = await showDialog<Procedure>(
      context: context,
      builder: (_) => ProcedureDialog(procedure: p),
    );
    if (saved == null) return;
    try {
      await ref.read(repositoryProvider).saveProcedure(saved);
      ref.invalidate(proceduresProvider);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final procedures = ref.watch(proceduresProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Procedure catalogue')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Procedure'),
      ),
      body: asyncView(procedures, (list) {
        final byCategory = <String, List<Procedure>>{};
        for (final p in list) {
          byCategory.putIfAbsent(p.category, () => []).add(p);
        }
        final categories = byCategory.keys.toList()..sort();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            for (final c in categories) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(c[0].toUpperCase() + c.substring(1), style: Theme.of(context).textTheme.titleSmall),
              ),
              for (final p in byCategory[c]!..sort((a, b) => a.name.compareTo(b.name)))
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    key: ValueKey('proc-${p.code}'),
                    title: Text(p.name),
                    subtitle: Text(
                      [
                        p.code,
                        '${p.minutes} min',
                        p.tax.treatment == TaxTreatment.exempt ? 'GST exempt' : 'GST ${p.tax.rateBps ~/ 100}%',
                        if (p.followUpDays != null) 'recall ${p.followUpDays} d',
                      ].join(' · '),
                    ),
                    trailing: Text(inr(p.price), style: Theme.of(context).textTheme.titleSmall),
                    onTap: () => _edit(context, ref, p),
                  ),
                ),
            ],
          ],
        );
      }),
    );
  }
}

class ProcedureDialog extends StatefulWidget {
  const ProcedureDialog({super.key, this.procedure});
  final Procedure? procedure;
  @override
  State<ProcedureDialog> createState() => _ProcedureDialogState();
}

class _ProcedureDialogState extends State<ProcedureDialog> {
  final _form = GlobalKey<FormState>();
  late final Procedure? p = widget.procedure;
  late final _code = TextEditingController(text: p?.code ?? '');
  late final _name = TextEditingController(text: p?.name ?? '');
  late final _category = TextEditingController(text: p?.category ?? 'general');
  late final _price = TextEditingController(
    text: p == null ? '' : (p!.price.paise / 100).toStringAsFixed(p!.price.paise % 100 == 0 ? 0 : 2),
  );
  late final _minutes = TextEditingController(text: '${p?.minutes ?? 30}');
  late final _followUp = TextEditingController(text: p?.followUpDays?.toString() ?? '');
  late final _sac = TextEditingController(text: p?.tax.code ?? '999312');
  late final _aftercare = TextEditingController(text: p?.aftercare ?? '');
  late final _teName = TextEditingController(text: p?.translations['te']?.name ?? '');
  late final _teAftercare = TextEditingController(text: p?.translations['te']?.aftercare ?? '');
  late bool _teChecked = p?.translations['te']?.checked ?? false;
  late int _rateBps = p?.tax.rateBps ?? 0;
  late bool _toothLevel = p?.toothLevel ?? true;

  @override
  void dispose() {
    for (final c in [_code, _name, _category, _price, _minutes, _followUp, _sac, _aftercare, _teName, _teAftercare]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The Telugu was checked against the old English, so it needs checking again.
  void _englishChanged(String _) {
    if (_teChecked) setState(() => _teChecked = false);
  }

  bool get _hasTelugu => _teName.text.trim().isNotEmpty || _teAftercare.text.trim().isNotEmpty;

  Map<String, ProcedureTranslation> get _translations => {
    for (final MapEntry(:key, :value) in (p?.translations ?? const {}).entries)
      if (key != 'te') key: value,
    if (_hasTelugu)
      'te': ProcedureTranslation(name: _teName.text.trim(), aftercare: _teAftercare.text.trim(), checked: _teChecked),
  };

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return AlertDialog(
      title: Text(p == null ? 'New procedure' : p!.name),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: TextFormField(
                        controller: _code,
                        enabled: p == null,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(labelText: 'Code'),
                        validator: (v) =>
                            RegExp(r'^[A-Z0-9]{2,8}$').hasMatch(v!.trim().toUpperCase()) ? null : '2–8 letters',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        key: const Key('proc-name'),
                        controller: _name,
                        onChanged: _englishChanged,
                        decoration: const InputDecoration(labelText: 'Name'),
                        validator: _required,
                      ),
                    ),
                  ],
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const Key('proc-price'),
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ '),
                        validator: (v) => (double.tryParse(v!) ?? -1) < 0 ? 'Enter a price' : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _minutes,
                        inputFormatters: digits,
                        decoration: const InputDecoration(labelText: 'Chair time', suffixText: 'min'),
                        validator: (v) => (int.tryParse(v!) ?? 0) < 5 ? 'At least 5' : null,
                      ),
                    ),
                  ],
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _category,
                        decoration: const InputDecoration(labelText: 'Category'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _followUp,
                        inputFormatters: digits,
                        decoration: const InputDecoration(
                          labelText: 'Recall after',
                          suffixText: 'days',
                          hintText: 'none',
                        ),
                      ),
                    ),
                  ],
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _rateBps,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'GST'),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Exempt (healthcare)')),
                          DropdownMenuItem(value: 500, child: Text('5%')),
                          DropdownMenuItem(value: 1200, child: Text('12%')),
                          DropdownMenuItem(value: 1800, child: Text('18%')),
                        ],
                        onChanged: (v) => setState(() {
                          _rateBps = v!;
                          if (v == 0 && _sac.text == '999722') _sac.text = '999312';
                          if (v > 0 && _sac.text == '999312') _sac.text = '999722';
                        }),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 130,
                      child: TextFormField(
                        controller: _sac,
                        inputFormatters: digits,
                        decoration: const InputDecoration(labelText: 'SAC / HSN'),
                        validator: (v) => v!.length < 4 ? '4–8 digits' : null,
                      ),
                    ),
                  ],
                ),
                gap,
                TextFormField(
                  key: const Key('proc-aftercare'),
                  controller: _aftercare,
                  onChanged: _englishChanged,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: 4000,
                  decoration: const InputDecoration(
                    labelText: 'After-care for the patient',
                    hintText: 'One instruction per line',
                    helperText: 'Shown on the patient documents page after a completed visit.',
                    alignLabelWithHint: true,
                  ),
                ),
                ExpansionTile(
                  key: const Key('proc-telugu'),
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
                  shape: const Border(),
                  maintainState: true,
                  title: const Text('Telugu for patients'),
                  subtitle: Text(
                    !_hasTelugu
                        ? 'Not written: patients see English'
                        : _teChecked
                        ? 'Shown to patients who read Telugu'
                        : 'Draft: patients see English until it is checked',
                  ),
                  children: [
                    TextFormField(
                      key: const Key('proc-te-name'),
                      controller: _teName,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Name in Telugu',
                        helperText: 'The English name is shown beneath it. Bills stay in English.',
                        helperMaxLines: 2,
                      ),
                    ),
                    gap,
                    TextFormField(
                      key: const Key('proc-te-aftercare'),
                      controller: _teAftercare,
                      onChanged: (_) => setState(() {}),
                      minLines: 3,
                      maxLines: 8,
                      maxLength: 4000,
                      decoration: const InputDecoration(
                        labelText: 'After-care in Telugu',
                        hintText: 'One instruction per line',
                        alignLabelWithHint: true,
                      ),
                    ),
                    SwitchListTile(
                      key: const Key('proc-te-checked'),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Checked: show to patients'),
                      subtitle: const Text('Turns off when the English name or after-care changes.'),
                      value: _hasTelugu && _teChecked,
                      onChanged: _hasTelugu ? (v) => setState(() => _teChecked = v) : null,
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Done on a specific tooth'),
                  value: _toothLevel,
                  onChanged: (v) => setState(() => _toothLevel = v),
                ),
                Text(
                  'Confirm GST treatment with your CA. Clinical dental treatment is usually exempt; cosmetic work is usually taxable.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('proc-save'),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            final followUp = int.tryParse(_followUp.text);
            final tax = _rateBps == 0
                ? TaxProfile.exempt(code: _sac.text)
                : TaxProfile.taxable(rateBps: _rateBps, code: _sac.text);
            Navigator.pop(
              context,
              Procedure(
                id: p?.id ?? '',
                code: _code.text.trim().toUpperCase(),
                name: _name.text.trim(),
                category: _category.text.trim().isEmpty ? 'general' : _category.text.trim().toLowerCase(),
                price: Money.rupees(double.parse(_price.text)),
                minutes: int.parse(_minutes.text),
                followUpDays: (followUp ?? 0) > 0 ? followUp : null,
                toothLevel: _toothLevel,
                tax: tax,
                aftercare: _aftercare.text.trim(),
                translations: _translations,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
