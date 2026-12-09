import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import 'invoice_composer.dart';
import 'payment_dialogs.dart';
import 'receipt_pdf.dart';

final _date = DateFormat('d MMM y');
final _dateTime = DateFormat('d MMM, h:mm a');

/// The branch's invoices with what is still owed, and today's collections.
class BillingScreen extends ConsumerWidget {
  const BillingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(balancesProvider(null));
    final now = ref.watch(clockProvider)();
    final today = ref.watch(dayTakingsProvider(DateTime(now.year, now.month, now.day))).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Billing'),
        actions: [
          TextButton.icon(
            key: const Key('open-cash-up'),
            onPressed: () => context.go('/billing/cash-up'),
            icon: const Icon(Icons.point_of_sale_outlined),
            label: const Text('Cash-up'),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(invoicesProvider(null));
              invalidatePayments(ref, null);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-invoice'),
        onPressed: () => context.go('/billing/new'),
        icon: const Icon(Icons.add),
        label: const Text('New invoice'),
      ),
      body: asyncView(balances, (list) {
        if (list.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No invoices yet.\nBill completed treatment from a patient\'s plan, or start a new invoice.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        final total = Money.sum(list.map((b) => b.invoice.total));
        final owed = Money.sum(list.map((b) => b.outstanding));
        final collected = today == null
            ? null
            : CashUp.compute(now, payments: today.payments, refunds: today.refunds).total;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Figure(label: 'Billed', value: inr(total)),
                _Figure(label: 'Outstanding', value: inr(owed), key: const Key('branch-outstanding')),
                if (collected != null) _Figure(label: 'Collected today', value: inr(collected)),
              ],
            ),
            const SizedBox(height: 8),
            for (final b in list) InvoiceTile(invoice: b.invoice, balance: b, showPatient: true),
          ],
        );
      }),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );
}

String _stateLabel(InvoiceBalance b) => switch (b.state) {
  InvoicePaymentState.paid => 'Paid',
  InvoicePaymentState.partlyPaid => '${inr(b.outstanding)} due',
  InvoicePaymentState.unpaid => 'Unpaid',
};

class InvoiceTile extends ConsumerWidget {
  const InvoiceTile({super.key, required this.invoice, this.balance, this.showPatient = false, this.actions = false});
  final Invoice invoice;
  final InvoiceBalance? balance;
  final bool showPatient;

  /// Show payment actions (on the patient's Billing tab).
  final bool actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = balance;
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        key: ValueKey('invoice-${invoice.number}'),
        leading: Icon(
          b?.state == InvoicePaymentState.paid ? Icons.check_circle_outline : Icons.receipt_long_outlined,
          color: b?.state == InvoicePaymentState.paid ? Colors.green.shade700 : null,
        ),
        title: Text(showPatient ? '${invoice.number} · ${invoice.patientName}' : invoice.number),
        subtitle: Text(
          [
            _date.format(invoice.date),
            '${invoice.lines.length} ${invoice.lines.length == 1 ? 'item' : 'items'}',
            if (invoice.hasTaxableLines) 'GST ${inr(invoice.totalTax)}',
            if (b != null && !b.credited.isZero) 'credited ${inr(b.credited)}',
          ].join(' · '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(inr(invoice.total), style: Theme.of(context).textTheme.titleSmall),
                if (b != null)
                  Text(
                    _stateLabel(b),
                    key: ValueKey('invoice-state-${invoice.number}'),
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: b.state == InvoicePaymentState.paid ? Colors.green.shade700 : colors.error),
                  ),
              ],
            ),
            if (actions && b != null)
              PopupMenuButton<String>(
                key: ValueKey('invoice-menu-${invoice.number}'),
                tooltip: 'Invoice actions',
                onSelected: (v) async {
                  final balances = ref.read(balancesProvider(invoice.patientId)).value ?? [b];
                  switch (v) {
                    case 'pay':
                      await showRecordPayment(context, patientId: invoice.patientId, balances: balances, against: b);
                    case 'link':
                      await showPaymentLink(context, b);
                    case 'credit':
                      await showCreditNote(context, b);
                    case 'print':
                      await printInvoice(ref, invoice);
                  }
                },
                itemBuilder: (_) => [
                  if (!b.outstanding.isZero) ...[
                    const PopupMenuItem(value: 'pay', child: Text('Record payment')),
                    const PopupMenuItem(value: 'link', child: Text('Payment link / QR')),
                  ],
                  const PopupMenuItem(value: 'credit', child: Text('Credit note')),
                  const PopupMenuItem(value: 'print', child: Text('Print invoice')),
                ],
              )
            else
              IconButton(
                tooltip: 'Print',
                onPressed: () => printInvoice(ref, invoice),
                icon: const Icon(Icons.print_outlined),
              ),
          ],
        ),
      ),
    );
  }
}

/// The Billing tab on a patient's record: what is owed, invoices, payments.
class PatientBillingTab extends ConsumerWidget {
  const PatientBillingTab({super.key, required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(balancesProvider(patientId));
    final payments = ref.watch(paymentsProvider(patientId)).value ?? const <Payment>[];
    final notes = ref.watch(creditNotesProvider(patientId)).value ?? const <CreditNote>[];
    final plans = ref.watch(plansProvider(patientId)).value ?? const <TreatmentPlan>[];
    final billed = ref.watch(billedPlanItemsProvider(patientId)).value ?? const <String>{};
    final ready = [
      for (final p in plans)
        for (final i in p.items)
          if (i.status == PlanItemStatus.completed && !billed.contains(i.id)) i,
    ];
    return asyncView(balances, (list) {
      final owed = Money.sum(list.map((b) => b.outstanding));
      final advance = Money.sum(payments.where((p) => p.isAdvance).map((p) => p.net));
      final text = Theme.of(context).textTheme;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                owed.isZero ? 'Nothing due' : '${inr(owed)} due',
                key: const Key('patient-due'),
                style: text.titleMedium?.copyWith(color: owed.isZero ? null : Theme.of(context).colorScheme.error),
              ),
              if (!advance.isZero) Text('Advance held ${inr(advance)}', style: text.bodyMedium),
              FilledButton.tonalIcon(
                key: const Key('record-payment'),
                onPressed: () => showRecordPayment(context, patientId: patientId, balances: list),
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Record payment'),
              ),
              FilledButton.icon(
                key: const Key('patient-new-invoice'),
                onPressed: () => context.push('/patients/$patientId/invoice'),
                icon: const Icon(Icons.add),
                label: const Text('New invoice'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ready.isEmpty ? 'No completed treatment waiting to be billed.' : '${ready.length} done, not yet billed',
            style: text.titleSmall,
          ),
          for (final i in ready) Text('• ${i.displayName}'),
          const Divider(height: 32),
          Text(list.isEmpty ? 'No invoices yet.' : 'Invoices', style: text.titleSmall),
          for (final b in list) InvoiceTile(invoice: b.invoice, balance: b, actions: true),
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Payments', style: text.titleSmall),
            for (final p in payments)
              _PaymentTile(payment: p, invoices: {for (final b in list) b.invoice.id: b.invoice}),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Credit notes', style: text.titleSmall),
            for (final c in notes)
              ListTile(
                dense: true,
                leading: const Icon(Icons.remove_circle_outline),
                title: Text('${c.number} · ${inr(c.amount)}'),
                subtitle: Text('${_date.format(c.at)} · ${c.reason}'),
              ),
          ],
        ],
      );
    });
  }
}

class _PaymentTile extends ConsumerWidget {
  const _PaymentTile({required this.payment, required this.invoices});
  final Payment payment;
  final Map<String, Invoice> invoices;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = payment;
    final towards = p.invoiceId == null ? 'Advance' : (invoices[p.invoiceId]?.number ?? 'Invoice');
    final status = switch (p.status) {
      PaymentStatus.pending => 'Link sent, not paid yet',
      PaymentStatus.failed => 'Link cancelled or expired',
      PaymentStatus.captured => p.refunded.isZero ? null : 'Refunded ${inr(p.refunded)}',
    };
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        key: ValueKey('payment-${p.id}'),
        leading: Icon(switch (p.status) {
          PaymentStatus.pending => Icons.hourglass_top,
          PaymentStatus.failed => Icons.link_off,
          PaymentStatus.captured => Icons.payments_outlined,
        }),
        title: Text('${inr(p.amount)} · ${methodLabel(p.method)}'),
        subtitle: Text(
          [_dateTime.format(p.receivedAt), towards, if (p.reference != null) 'ref ${p.reference}', ?status].join(' · '),
        ),
        trailing: PopupMenuButton<String>(
          key: ValueKey('payment-menu-${p.id}'),
          tooltip: 'Payment actions',
          onSelected: (v) async {
            switch (v) {
              case 'receipt':
                await printReceipt(ref, p);
              case 'refund':
                await showRefund(context, p);
              case 'show-link':
                final balance = (ref.read(balancesProvider(p.patientId)).value ?? const [])
                    .where((b) => b.invoice.id == p.invoiceId)
                    .firstOrNull;
                if (balance != null && context.mounted) {
                  await showDialog<void>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text('Scan to pay ${inr(p.amount)}'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QrView(data: p.paymentUrl!, size: 220),
                          const SizedBox(height: 8),
                          SelectableText(p.paymentUrl!),
                        ],
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                    ),
                  );
                }
              case 'resend':
                await sendOnWhatsApp(
                  context,
                  ref,
                  patientId: p.patientId,
                  kind: MessageKind.paymentLink,
                  what: 'Payment link',
                  relatedType: 'payment',
                  relatedId: p.id,
                  vars: {'link': p.paymentUrl!, 'amount': inr(p.amount)},
                );
              case 'cancel':
                try {
                  await ref.read(repositoryProvider).cancelPaymentLink(p);
                } on Object catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(e is ArgumentError ? '${e.message}' : '$e')));
                  }
                }
                invalidatePayments(ref, p.patientId);
            }
          },
          itemBuilder: (_) => [
            if (p.isCaptured) ...[
              const PopupMenuItem(value: 'receipt', child: Text('Print receipt')),
              if (!p.refundable.isZero) const PopupMenuItem(value: 'refund', child: Text('Refund')),
            ],
            if (p.status == PaymentStatus.pending && p.paymentUrl != null) ...[
              const PopupMenuItem(value: 'show-link', child: Text('Show QR')),
              const PopupMenuItem(value: 'resend', child: Text('Send again on WhatsApp')),
              const PopupMenuItem(value: 'cancel', child: Text('Cancel link')),
            ],
          ],
        ),
      ),
    );
  }
}
