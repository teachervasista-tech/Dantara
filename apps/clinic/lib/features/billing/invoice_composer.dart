import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../common/document_preview.dart';
import '../common/formatting.dart';
import '../common/pdf_theme.dart';
import '../patients/patient_picker.dart';
import '../plans/plan_dialogs.dart';

/// Shows an issued invoice on the clinic letterhead, ready to print or save.
Future<void> previewInvoice(BuildContext context, WidgetRef ref, Invoice invoice) => previewDocument(
  context,
  name: '${invoice.number} ${invoice.patientName}',
  load: () async => buildInvoicePdf(
    clinic: await ref.read(clinicProfileProvider.future),
    invoice: invoice,
    theme: await ref.read(pdfThemeProvider.future),
  ),
);

/// Builds an invoice from completed, unbilled treatment plus any extra items,
/// shows the GST split, and issues it with the next number in the series.
class InvoiceComposerScreen extends ConsumerStatefulWidget {
  const InvoiceComposerScreen({super.key, this.patientId});
  final String? patientId;
  @override
  ConsumerState<InvoiceComposerScreen> createState() => _InvoiceComposerScreenState();
}

class _ExtraLine {
  _ExtraLine(this.procedure);
  final Procedure procedure;
}

class _InvoiceComposerScreenState extends ConsumerState<InvoiceComposerScreen> {
  late String? _patientId = widget.patientId;
  final _unticked = <String>{};
  final _extras = <_ExtraLine>[];
  final _gstin = TextEditingController();
  var _issuing = false;

  @override
  void dispose() {
    _gstin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New invoice')),
      body: _patientId == null
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: PatientPicker(onSelected: (p) => setState(() => _patientId = p.id)),
            )
          : _body(_patientId!),
    );
  }

  Widget _body(String patientId) {
    final patient = ref.watch(patientProvider(patientId));
    final plans = ref.watch(plansProvider(patientId));
    final billed = ref.watch(billedPlanItemsProvider(patientId));
    final profile = ref.watch(clinicProfileProvider);
    return asyncView(patient, (p) {
      return asyncView(plans, (plans) {
        return asyncView(billed, (billed) {
          return asyncView(profile, (clinic) => _composer(p, plans, billed, clinic));
        });
      });
    });
  }

  Widget _composer(Patient patient, List<TreatmentPlan> plans, Set<String> billed, ClinicProfile clinic) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final ready = [
      for (final plan in plans)
        for (final i in plan.items)
          if (i.status == PlanItemStatus.completed && !billed.contains(i.id)) (plan, i),
    ];

    final billables = <BillableLine>[
      for (final plan in plans)
        ...billablePlanItems(plan, [
          for (final (p, i) in ready)
            if (p.id == plan.id && !_unticked.contains(i.id)) i.id,
        ]),
      for (final e in _extras)
        BillableLine(
          InvoiceLineInput(description: e.procedure.name, unitPrice: e.procedure.price, tax: e.procedure.tax),
        ),
    ];
    final gstinText = _gstin.text.trim();
    final draft = draftInvoice(
      patientId: patient.id,
      patientName: patient.fullName,
      patientCode: patient.code,
      date: dateOnly(ref.watch(clockProvider)()),
      branchStateCode: clinic.stateCode,
      patientStateCode: patient.stateCode,
      customerGstin: gstinText.length == 15 ? gstinText : null,
      billables: billables,
    );
    final problem = gstinText.isNotEmpty && gstinText.length != 15
        ? 'A GSTIN has 15 characters.'
        : invoiceProblem(draft, branchGstin: clinic.gstin, alreadyBilled: billed);
    final title = invoiceDocumentTitle(gstRegistered: clinic.gstRegistered, hasTaxableLines: draft.hasTaxableLines);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          key: const Key('composer-list'),
          padding: const EdgeInsets.all(16),
          children: [
            Text(patient.fullName, style: text.titleLarge),
            Text('${patient.code} · +91 ${patient.phone}', style: text.bodySmall),
            const SizedBox(height: 16),
            Text('Completed treatment', style: text.titleMedium),
            if (ready.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Nothing done is waiting to be billed.'),
              ),
            for (final (_, i) in ready)
              CheckboxListTile(
                key: ValueKey('bill-${i.id}'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: !_unticked.contains(i.id),
                onChanged: (v) => setState(() => v == true ? _unticked.remove(i.id) : _unticked.add(i.id)),
                title: Text(i.displayName),
                secondary: Text(inr(i.price - i.discount)),
              ),
            const SizedBox(height: 8),
            Text('Other items', style: text.titleMedium),
            for (final (n, e) in _extras.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(e.procedure.name),
                subtitle: e.procedure.tax.treatment == TaxTreatment.taxable
                    ? Text('GST ${e.procedure.tax.rateBps / 100}%')
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(inr(e.procedure.price)),
                    IconButton(
                      tooltip: 'Remove',
                      onPressed: () => setState(() => _extras.removeAt(n)),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('add-line'),
                onPressed: () async {
                  final proc = await pickProcedure(context, title: 'Add to invoice');
                  if (proc != null) setState(() => _extras.add(_ExtraLine(proc)));
                },
                icon: const Icon(Icons.add),
                label: const Text('Add item'),
              ),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Business customer (GSTIN)'),
              children: [
                TextField(
                  key: const Key('customer-gstin'),
                  controller: _gstin,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 15,
                  decoration: const InputDecoration(labelText: 'Customer GSTIN (optional)'),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            const Divider(height: 24),
            Text(title, style: text.titleMedium),
            Text('Place of supply ${stateLabel(draft.placeOfSupply)}', style: text.bodySmall),
            const SizedBox(height: 8),
            if (!draft.discount.isZero) _Line('Discounts', '- ${inr(draft.discount)}'),
            if (draft.hasTaxableLines) _Line('Taxable value', inr(draft.taxableValue - draft.exemptValue)),
            if (!draft.exemptValue.isZero) _Line('Exempt from GST', inr(draft.exemptValue)),
            if (!draft.cgst.isZero) _Line('CGST', inr(draft.cgst)),
            if (!draft.sgst.isZero) _Line('SGST', inr(draft.sgst)),
            if (!draft.igst.isZero) _Line('IGST', inr(draft.igst)),
            _Line('Total', inr(draft.total), key: const Key('invoice-total'), bold: true),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  problem,
                  key: const Key('invoice-problem'),
                  style: TextStyle(color: scheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('issue-invoice'),
              onPressed: problem != null || _issuing ? null : () => _issue(draft, title),
              icon: const Icon(Icons.receipt_long),
              label: Text('Issue $title'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _issue(Invoice draft, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Issue this $title?'),
        content: Text(
          '${inr(draft.total)} for ${draft.patientName}. Issued invoices cannot be edited or deleted; '
          'mistakes are corrected with a credit note.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Back')),
          FilledButton(
            key: const Key('confirm-issue'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Issue'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _issuing = true);
    try {
      final issued = await ref.read(repositoryProvider).issueInvoice(draft);
      invalidateBilling(ref, draft.patientId);
      if (!mounted) return;
      final print = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${issued.number} issued'),
          content: Text('${inr(issued.total)} billed to ${issued.patientName}. Payments are recorded from week 5.'),
          actions: [
            TextButton(
              key: const Key('issued-done'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Done'),
            ),
            FilledButton.icon(
              key: const Key('issued-print'),
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.print_outlined),
              label: const Text('Print'),
            ),
          ],
        ),
      );
      if (print == true && mounted) await previewInvoice(context, ref, issued);
      if (mounted) context.canPop() ? context.pop() : context.go('/billing');
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() => _issuing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${e.message}')));
    }
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {super.key, this.bold = false});
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) {
    final style = bold ? Theme.of(context).textTheme.titleMedium : Theme.of(context).textTheme.bodyMedium;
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
