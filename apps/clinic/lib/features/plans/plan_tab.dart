import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../common/document_preview.dart';
import '../../data/providers.dart';
import '../common/formatting.dart';
import '../common/pdf_theme.dart';
import '../billing/payment_dialogs.dart' show sendOnWhatsApp;
import 'plan_dialogs.dart';
import 'plan_pdf.dart';

/// The patient's treatment plans: build the open one (visits, alternatives,
/// discounts), present it for signature, and follow accepted plans to billing.
class PlanTab extends ConsumerWidget {
  const PlanTab({super.key, required this.patient});
  final Patient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider(patient.id));
    final profile = ref.watch(clinicProfileProvider);
    return asyncView(plans, (list) {
      return asyncView(profile, (clinic) {
        final supply = supplyTypeFor(branchStateCode: clinic.stateCode, patientStateCode: patient.stateCode);
        final hasOpen = list.any((p) => p.isEditable);
        return ListView(
          key: const Key('plan-list'),
          padding: const EdgeInsets.all(16),
          children: [
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.assignment_outlined,
                title: 'No planned treatment yet.',
                message: 'On the Chart tab, tap a tooth and choose "Plan treatment", or add a procedure here.',
              ),
            if (!hasOpen)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('add-procedure'),
                  onPressed: () => _addProcedure(context, ref),
                  icon: const Icon(Icons.add),
                  label: Text(list.isEmpty ? 'Add procedure' : 'Start a new plan'),
                ),
              ),
            for (final plan in list) _PlanSection(patient: patient, plan: plan, supply: supply),
          ],
        );
      });
    });
  }

  Future<void> _addProcedure(BuildContext context, WidgetRef ref) async {
    final proc = await pickProcedure(context);
    if (proc == null) return;
    await ref.read(repositoryProvider).addPlanItem(patient.id, _itemFor(proc));
    invalidatePlans(ref, patient.id);
  }
}

PlanItem _itemFor(Procedure proc) => PlanItem(
  id: 'new-${DateTime.now().microsecondsSinceEpoch}',
  procedureCode: proc.code,
  description: proc.name,
  price: proc.price,
  tax: proc.tax,
  chairMinutes: proc.minutes,
);

class _PlanSection extends ConsumerWidget {
  const _PlanSection({required this.patient, required this.plan, required this.supply});
  final Patient patient;
  final TreatmentPlan plan;
  final SupplyType supply;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
    try {
      await action();
    } on StateError catch (e) {
      if (context.mounted) _snack(context, e.message);
    } on ArgumentError catch (e) {
      if (context.mounted) _snack(context, '${e.message}');
    }
    invalidatePlans(ref, patient.id);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, PlanItem item) async {
    final result = await editPlanItem(context, item, existingGroups: plan.optionGroups.keys.toList());
    if (result == null || !context.mounted) return;
    final repo = ref.read(repositoryProvider);
    await _run(
      context,
      ref,
      () => switch (result) {
        SaveItem(:final item) => repo.updatePlanItem(plan.id, item),
        RemoveItem() => repo.removePlanItem(plan.id, item),
      },
    );
  }

  Future<void> _discount(BuildContext context, WidgetRef ref) async {
    final amount = await askAmount(
      context,
      title: 'Discount on the whole plan',
      initial: plan.planDiscount,
      help: 'Shared across the treatments in proportion to their price',
    );
    if (amount == null || !context.mounted) return;
    await _run(context, ref, () => ref.read(repositoryProvider).setPlanDiscount(plan.id, amount));
  }

  /// Records the version the patient sees, then opens the patient-facing screen.
  Future<void> _present(BuildContext context, WidgetRef ref) async {
    try {
      final v = await ref.read(repositoryProvider).presentPlan(plan, supply: supply);
      invalidatePlans(ref, patient.id);
      if (context.mounted) await context.push('/patients/${patient.id}/plans/${plan.id}/present/${v.version}');
    } on StateError catch (e) {
      if (context.mounted) _snack(context, e.message);
    }
  }

  /// Sends the patient a link to review and approve the plan themselves (after
  /// a one-time code). A draft is presented first so the link shows a fixed version.
  Future<void> _share(BuildContext context, WidgetRef ref) => _run(context, ref, () async {
    if (plan.status == PlanStatus.draft) await ref.read(repositoryProvider).presentPlan(plan, supply: supply);
    if (!context.mounted) return;
    await sendOnWhatsApp(
      context,
      ref,
      patientId: patient.id,
      kind: MessageKind.planShare,
      what: 'Treatment plan',
      relatedType: 'treatment_plan',
      relatedId: plan.id,
    );
  });

  /// For a plan not yet signed this records a version, and shows that version.
  Future<void> _print(BuildContext context, WidgetRef ref) => previewDocument(
    context,
    name: 'Treatment plan ${patient.fullName}',
    load: () async {
      final repo = ref.read(repositoryProvider);
      final decision = plan.isEditable ? null : await repo.planDecision(plan.id);
      final version = plan.isEditable
          ? await repo.presentPlan(plan, supply: supply)
          : await repo.planVersion(plan.id, decision?.version ?? plan.version);
      final bytes = await buildPlanPdf(
        clinic: await ref.read(clinicProfileProvider.future),
        patient: patient,
        version: version,
        today: ref.read(clockProvider)(),
        decision: decision,
        signatureSvg: decision == null ? null : await repo.signatureSvg(decision),
        theme: await ref.read(pdfThemeProvider.future),
      );
      invalidatePlans(ref, patient.id);
      return bytes;
    },
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final estimate = plan.estimate(supply: supply);
    final billed = ref.watch(billedPlanItemsProvider(patient.id)).value ?? const <String>{};
    final toBill = plan.items.where((i) => i.status == PlanItemStatus.completed && !billed.contains(i.id)).length;
    final groups = plan.optionGroups;
    final byPhase = plan.isEditable ? plan.allByPhase() : plan.byPhase();
    final declined = plan.isEditable
        ? const <PlanItem>[]
        : plan.items.where((i) => i.status == PlanItemStatus.declined).toList();

    return Card(
      key: ValueKey('plan-${plan.id}'),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(plan.title, style: text.titleMedium)),
                _StatusChip(plan: plan),
              ],
            ),
            if (plan.status == PlanStatus.draft && plan.version > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Changed since version ${plan.version} was shown. Present it again before the patient signs.',
                  style: text.bodySmall?.copyWith(color: scheme.tertiary),
                ),
              ),
            for (final MapEntry(key: phase, value: items) in byPhase.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text('Visit $phase', style: text.titleSmall),
              ),
              for (final i in items)
                ListTile(
                  key: ValueKey('item-${i.id}'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: _itemIcon(
                    i,
                    scheme,
                    billed: billed.contains(i.id),
                    done: DantaraStatusColors.of(context)[StatusTone.success].foreground,
                  ),
                  title: Text(i.displayName),
                  subtitle: Text(
                    [
                      '${i.chairMinutes} min',
                      if (i.tax.treatment == TaxTreatment.taxable) 'GST ${i.tax.rateBps / 100}%',
                      if (i.isAlternative) '${plan.optionLabel(i.optionGroup!, i.optionKey!)} (${i.optionGroup})',
                      if (!i.discount.isZero) 'discount ${inr(i.discount)}',
                      if (billed.contains(i.id)) 'billed',
                    ].join(' · '),
                  ),
                  trailing: Text(inr(i.price - i.discount), style: text.titleSmall),
                  onTap: plan.isEditable ? () => _edit(context, ref, i) : null,
                ),
            ],
            if (declined.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text('Not accepted', style: text.titleSmall),
              ),
              for (final i in declined)
                Text(
                  i.displayName,
                  style: text.bodyMedium?.copyWith(decoration: TextDecoration.lineThrough, color: scheme.outline),
                ),
            ],
            const Divider(height: 24),
            if (groups.isNotEmpty && plan.isEditable)
              Text('Totals use the first option in each set of alternatives.', style: text.bodySmall),
            _Row('Subtotal', inr(estimate.subtotal)),
            if (!estimate.itemDiscounts.isZero) _Row('Item discounts', '- ${inr(estimate.itemDiscounts)}'),
            if (!estimate.planDiscount.isZero || plan.isEditable)
              _Row(
                'Plan discount',
                estimate.planDiscount.isZero ? '—' : '- ${inr(estimate.planDiscount)}',
                onEdit: plan.isEditable ? () => _discount(context, ref) : null,
              ),
            if (!estimate.tax.totalTax.isZero) ...[
              if (supply == SupplyType.intraState) ...[
                _Row('CGST', inr(estimate.tax.cgst)),
                _Row('SGST', inr(estimate.tax.sgst)),
              ] else
                _Row('IGST', inr(estimate.tax.igst)),
            ],
            _Row(plan.isEditable ? 'Estimated total' : 'Accepted total', inr(estimate.total), bold: true),
            _Row('Visits · chair time', '${estimate.visits} · ${estimate.chairMinutes} min'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (plan.isEditable) ...[
                  FilledButton.icon(
                    key: const Key('present-plan'),
                    onPressed: plan.selectedItems().isEmpty ? null : () => _present(context, ref),
                    icon: const Icon(Icons.draw_outlined),
                    label: const Text('Present & sign'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('add-procedure'),
                    onPressed: () => _addToPlan(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('Add procedure'),
                  ),
                ],
                OutlinedButton.icon(
                  key: const Key('print-plan'),
                  onPressed: plan.isEditable && plan.selectedItems().isEmpty ? null : () => _print(context, ref),
                  icon: const Icon(Icons.print_outlined),
                  label: Text(switch (plan.status) {
                    PlanStatus.draft || PlanStatus.presented => 'Print estimate',
                    PlanStatus.declined => 'Print plan',
                    _ => 'Print signed plan',
                  }),
                ),
                if (plan.isEditable)
                  OutlinedButton.icon(
                    key: const Key('share-plan'),
                    onPressed: !patient.whatsappConsent || plan.selectedItems().isEmpty
                        ? null
                        : () => _share(context, ref),
                    icon: const Icon(Icons.chat_outlined),
                    label: Text(patient.whatsappConsent ? 'Send on WhatsApp' : 'No WhatsApp consent'),
                  ),
                if (toBill > 0)
                  FilledButton.tonalIcon(
                    key: const Key('bill-plan'),
                    onPressed: () => context.push('/patients/${patient.id}/invoice'),
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: Text('Bill $toBill done ${toBill == 1 ? 'treatment' : 'treatments'}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToPlan(BuildContext context, WidgetRef ref) async {
    final proc = await pickProcedure(context);
    if (proc == null || !context.mounted) return;
    await _run(context, ref, () => ref.read(repositoryProvider).addPlanItem(patient.id, _itemFor(proc)));
  }
}

Widget _itemIcon(PlanItem i, ColorScheme scheme, {required bool billed, required Color done}) => switch (i.status) {
  PlanItemStatus.completed => Icon(billed ? Icons.receipt_long : Icons.check_circle, color: done),
  PlanItemStatus.scheduled => Icon(Icons.event, color: scheme.primary),
  PlanItemStatus.declined => Icon(Icons.block, color: scheme.outline),
  PlanItemStatus.planned => Icon(
    i.isAlternative ? Icons.alt_route : Icons.radio_button_unchecked,
    color: scheme.outline,
  ),
};

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.plan});
  final TreatmentPlan plan;
  @override
  Widget build(BuildContext context) {
    final (label, tone, icon) = switch (plan.status) {
      PlanStatus.draft => ('Draft', StatusTone.neutral, Icons.edit_outlined),
      PlanStatus.presented => ('Shown to patient · v${plan.version}', StatusTone.waiting, Icons.hourglass_top),
      PlanStatus.accepted => ('Accepted · v${plan.version}', StatusTone.success, Icons.check_circle_outline),
      PlanStatus.partiallyAccepted => (
        'Accepted in part · v${plan.version}',
        StatusTone.success,
        Icons.check_circle_outline,
      ),
      PlanStatus.declined => ('Declined · v${plan.version}', StatusTone.danger, Icons.block),
      PlanStatus.completed => ('Completed', StatusTone.success, Icons.done_all),
    };
    return StatusPill(label: label, tone: tone, icon: icon);
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false, this.onEdit});
  final String label;
  final String value;
  final bool bold;
  final VoidCallback? onEdit;
  @override
  Widget build(BuildContext context) {
    final style = bold ? Theme.of(context).textTheme.titleLarge : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          if (onEdit != null)
            IconButton(
              key: Key('edit-$label'),
              visualDensity: VisualDensity.compact,
              tooltip: 'Change',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
            ),
          Text(value, style: style),
        ],
      ),
    );
  }
}

void _snack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
