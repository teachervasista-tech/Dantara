import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/consent_texts.dart';
import '../../data/providers.dart';
import '../common/formatting.dart';
import 'signature_pad.dart';

final planVersionProvider = FutureProvider.autoDispose.family<PlanVersion, (String, int)>(
  (ref, key) => ref.watch(repositoryProvider).planVersion(key.$1, key.$2),
);

/// The plan as the patient sees it on the clinic tablet: choose between
/// alternatives, untick anything they do not want now, read the consent and sign.
/// Everything shown comes from the stored version, so it matches what they sign.
class PresentPlanScreen extends ConsumerWidget {
  const PresentPlanScreen({super.key, required this.patientId, required this.planId, required this.version});
  final String patientId;
  final String planId;
  final int version;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(planVersionProvider((planId, version)));
    final patient = ref.watch(patientProvider(patientId));
    return asyncView(v, (v) => asyncView(patient, (p) => _Presentation(version: v, patient: p)));
  }
}

class _Presentation extends ConsumerStatefulWidget {
  const _Presentation({required this.version, required this.patient});
  final PlanVersion version;
  final Patient patient;
  @override
  ConsumerState<_Presentation> createState() => _PresentationState();
}

class _PresentationState extends ConsumerState<_Presentation> {
  late final Map<String, String> _selection = widget.version.plan.resolveSelection();
  final _declined = <String>{};
  late final _name = TextEditingController(text: widget.patient.fullName);
  final _signature = SignatureController();
  var _saving = false;
  String? _error;

  /// The wording shown is the wording recorded, in the patient's language once approved.
  late final _consentVersion = ConsentTexts.versionFor('treatment_plan', 'v1', widget.patient.language);

  TreatmentPlan get _plan => widget.version.plan;

  @override
  void initState() {
    super.initState();
    _signature.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _signature.dispose();
    super.dispose();
  }

  Future<void> _record({required bool declineAll}) async {
    final decision = decidePlan(
      _plan,
      at: DateTime.now(),
      selection: _selection,
      declined: declineAll ? const {} : _declined,
      declineAll: declineAll,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .recordPlanDecision(
            widget.patient.id,
            declineAll ? decision : decision.signed(name: _name.text.trim()),
            signatureSvg: declineAll ? null : _signature.toSvg(),
            consentVersion: _consentVersion,
          );
      invalidatePlans(ref, widget.patient.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (decision.status) {
            PlanStatus.declined => 'Recorded: the patient declined the plan.',
            PlanStatus.partiallyAccepted => 'Plan accepted in part and signed.',
            _ => 'Plan accepted and signed.',
          }),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      setState(() {
        _saving = false;
        _error = friendlyError(e);
      });
    }
  }

  Future<void> _confirmDecline() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Patient declines the plan?'),
        content: const Text('The plan is closed as declined. You can start a new plan later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(
            key: const Key('confirm-decline'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Record decline'),
          ),
        ],
      ),
    );
    if (ok == true) await _record(declineAll: true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final estimate = _plan.estimate(selection: _selection, supply: widget.version.supply);
    final accepted = estimate.items.where((i) => !_declined.contains(i.id)).toList();
    final acceptedTotal = _acceptedTotal(accepted);
    final fixedByPhase = <int, List<PlanItem>>{};
    for (final i in _plan.items.where((i) => !i.isAlternative && i.status != PlanItemStatus.declined)) {
      fixedByPhase.putIfAbsent(i.phase, () => []).add(i);
    }
    final phases = fixedByPhase.keys.toList()..sort();
    final canSign =
        acceptedTotal != null && accepted.isNotEmpty && !_signature.isEmpty && _name.text.trim().isNotEmpty && !_saving;

    return Scaffold(
      appBar: AppBar(
        title: Text('Treatment plan for ${widget.patient.fullName}'),
        actions: [
          TextButton(
            key: const Key('decline-plan'),
            onPressed: _saving ? null : _confirmDecline,
            child: const Text('Patient declines'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: const Key('present-list'),
            padding: const EdgeInsets.all(20),
            children: [
              Text('${_plan.title} · version ${widget.version.version}', style: text.bodySmall),
              const SizedBox(height: 8),
              for (final phase in phases) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: Text('Visit $phase', style: text.titleMedium),
                ),
                for (final i in fixedByPhase[phase]!)
                  CheckboxListTile(
                    key: ValueKey('accept-${i.id}'),
                    contentPadding: EdgeInsets.zero,
                    value: !_declined.contains(i.id),
                    onChanged: i.status == PlanItemStatus.completed
                        ? null
                        : (v) => setState(() => v == true ? _declined.remove(i.id) : _declined.add(i.id)),
                    title: Text(i.displayName),
                    subtitle: i.status == PlanItemStatus.completed ? const Text('Already done') : null,
                    secondary: Text(inr(i.price - i.discount), style: text.titleSmall),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
              ],
              for (final MapEntry(key: group, value: keys) in _plan.optionGroups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 4),
                  child: Text('Choose one: $group', style: text.titleMedium),
                ),
                for (final (n, key) in keys.indexed)
                  _OptionCard(
                    key: ValueKey('option-$group-$key'),
                    label: _plan.optionLabel(group, key),
                    recommended: n == 0,
                    selected: _selection[group] == key,
                    items: _plan.items
                        .where(
                          (i) => i.optionGroup == group && i.optionKey == key && i.status != PlanItemStatus.declined,
                        )
                        .toList(),
                    onTap: () => setState(() {
                      _selection[group] = key;
                      _declined.removeWhere((id) => _plan.items.any((i) => i.id == id && i.optionGroup == group));
                    }),
                  ),
              ],
              const Divider(height: 32),
              _Total('Treatment you are accepting', '${accepted.length} of ${estimate.items.length}'),
              if (acceptedTotal == null)
                Text(
                  'The plan discount is more than the treatment selected. Ask the dentist to adjust the plan.',
                  style: TextStyle(color: scheme.error),
                )
              else ...[
                if (!acceptedTotal.totalTax.isZero) _Total('GST', inr(acceptedTotal.totalTax)),
                _Total('Total', inr(acceptedTotal.grandTotal), key: const Key('present-total'), bold: true),
              ],
              const SizedBox(height: 20),
              Text('Consent', style: text.titleMedium),
              const SizedBox(height: 4),
              Text(ConsentTexts.text('treatment_plan', _consentVersion)),
              const SizedBox(height: 16),
              TextField(
                key: const Key('signed-name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name of patient or guardian'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              SignaturePad(key: const Key('signature'), controller: _signature),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _signature.clear, child: const Text('Clear signature')),
              ),
              if (_error != null) Text(_error!, style: TextStyle(color: scheme.error)),
              if (accepted.isEmpty)
                Text('Tick at least one treatment, or use "Patient declines".', style: TextStyle(color: scheme.error))
              else if (acceptedTotal != null && !canSign && !_saving)
                Text(
                  switch ((_name.text.trim().isEmpty, _signature.isEmpty)) {
                    (true, true) => 'Still needed: name and signature.',
                    (true, false) => 'Still needed: name.',
                    _ => 'Still needed: signature.',
                  },
                  key: const Key('still-needed'),
                  style: text.bodySmall,
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('accept-plan'),
                onPressed: canSign ? () => _record(declineAll: false) : null,
                icon: _saving
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check),
                label: Text(_declined.isEmpty ? 'Accept and sign' : 'Accept selected and sign'),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  /// Totals of the plan as it will stand after this decision (the plan
  /// discount is shared across what is accepted). Null when the plan discount
  /// is more than the treatment accepted.
  InvoiceTotals? _acceptedTotal(List<PlanItem> accepted) {
    if (accepted.isEmpty) return computeInvoice(const [], widget.version.supply);
    try {
      final decision = decidePlan(_plan, at: DateTime.now(), selection: _selection, declined: _declined);
      return applyDecision(_plan, decision).estimate(selection: _selection, supply: widget.version.supply).tax;
    } on ArgumentError {
      return null;
    }
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.label,
    required this.recommended,
    required this.selected,
    required this.items,
    required this.onTap,
  });
  final String label;
  final bool recommended;
  final bool selected;
  final List<PlanItem> items;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final amount = Money.sum(items.map((i) => i.price - i.discount));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? scheme.primaryContainer : null,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: selected ? scheme.primary : scheme.outline,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recommended ? '$label · recommended' : label, style: text.titleSmall),
                    for (final i in items) Text('${i.displayName} · visit ${i.phase}', style: text.bodySmall),
                  ],
                ),
              ),
              Text(inr(amount), style: text.titleSmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.value, {super.key, this.bold = false});
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) {
    final style = bold ? Theme.of(context).textTheme.titleLarge : Theme.of(context).textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
