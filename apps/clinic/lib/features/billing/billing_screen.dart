import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import '../common/page.dart';
import '../patients/patient_screen.dart';
import 'invoice_composer.dart';
import 'payment_dialogs.dart';
import 'receipt_pdf.dart';

DateFormat get _date => DateFormat('d MMM y');
DateFormat get _dateTime => DateFormat('d MMM, h:mm a');

/// The branch's invoices with what is still owed, and today's collections.
class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

enum _Show { all, due, paid }

class _BillingScreenState extends ConsumerState<BillingScreen> {
  var _show = _Show.all;

  @override
  Widget build(BuildContext context) {
    final balances = ref.watch(balancesProvider(null));
    final now = ref.watch(clockProvider)();
    final today = ref.watch(dayTakingsProvider(DateTime(now.year, now.month, now.day))).value;
    void refresh() {
      ref.invalidate(invoicesProvider(null));
      invalidatePayments(ref, null);
    }

    return PageScaffold(
      title: tr.billing,
      actions: [
        IconButton(tooltip: tr.refresh, onPressed: refresh, icon: const Icon(Icons.refresh)),
        TextButton.icon(
          key: const Key('open-cash-up'),
          onPressed: () => context.go('/billing/cash-up'),
          icon: const Icon(Icons.point_of_sale_outlined),
          label: Text(tr.cashUp),
        ),
      ],
      primary: PageAction(
        key: const Key('new-invoice'),
        onPressed: () => context.go('/billing/new'),
        icon: Icons.add,
        label: tr.newInvoice,
      ),
      body: asyncView(balances, (list) {
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.receipt_long_outlined,
            title: tr.noInvoicesYet,
            message: tr.billCompletedTreatmentFromAPatients,
          );
        }
        final shown = list
            .where(
              (b) => switch (_show) {
                _Show.all => true,
                _Show.due => !b.outstanding.isZero,
                _Show.paid => b.outstanding.isZero,
              },
            )
            .toList();
        final total = Money.sum(list.map((b) => b.invoice.total));
        final owed = Money.sum(list.map((b) => b.outstanding));
        final collected = today == null
            ? null
            : CashUp.compute(now, payments: today.payments, refunds: today.refunds).total;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            TileGrid(
              maxColumns: 3,
              minTileWidth: 140,
              children: [
                StatTile(
                  key: const Key('branch-outstanding'),
                  label: tr.outstanding,
                  value: inr(owed),
                  icon: Icons.hourglass_top,
                  tone: StatusTone.waiting,
                ),
                if (collected != null)
                  StatTile(
                    label: tr.collectedToday,
                    value: inr(collected),
                    icon: Icons.payments_outlined,
                    tone: StatusTone.success,
                  ),
                StatTile(
                  label: tr.billed,
                  value: inr(total),
                  icon: Icons.receipt_long_outlined,
                  tone: StatusTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final (s, label) in [(_Show.all, tr.all), (_Show.due, tr.due), (_Show.paid, tr.paid)])
                  ChoiceChip(
                    key: ValueKey('billing-${s.name}'),
                    label: Text(label),
                    selected: _show == s,
                    onSelected: (_) => setState(() => _show = s),
                  ),
              ],
            ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: EmptyState(
                  icon: Icons.check_circle_outline,
                  title: _show == _Show.due ? tr.nothingIsDue : tr.noPaidInvoicesYet,
                ),
              ),
            for (final b in shown) InvoiceTile(invoice: b.invoice, balance: b, showPatient: true),
          ],
        );
      }, onRetry: refresh),
    );
  }
}

class _MainOrQuiet extends StatelessWidget {
  const _MainOrQuiet({super.key, required this.main, required this.onPressed, required this.icon, required this.label});
  final bool main;
  final VoidCallback onPressed;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => main
      ? FilledButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label))
      : OutlinedButton.icon(onPressed: onPressed, icon: Icon(icon), label: Text(label));
}

String _stateLabel(InvoiceBalance b) => switch (b.state) {
  InvoicePaymentState.paid => tr.paid,
  InvoicePaymentState.partlyPaid => tr.amountDue(inr(b.outstanding)),
  InvoicePaymentState.unpaid => tr.unpaid,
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
    final tones = DantaraStatusColors.of(context);
    final paid = b?.state == InvoicePaymentState.paid;
    final tone = tones[paid ? StatusTone.success : StatusTone.danger];
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey('invoice-${invoice.number}'),
        // From the branch list, a bill opens where it can be paid.
        onTap: showPatient ? () => openPatient(context, invoice.patientId, tab: PatientTab.billing) : null,
        leading: Icon(
          paid ? Icons.check_circle_outline : Icons.receipt_long_outlined,
          color: paid ? tone.foreground : null,
        ),
        title: Text(showPatient ? invoice.patientName : invoice.number, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(
          [
            if (showPatient) invoice.number,
            _date.format(invoice.date),
            tr.itemCount(invoice.lines.length),
            if (invoice.hasTaxableLines) 'GST ${inr(invoice.totalTax)}',
            if (b != null && !b.credited.isZero) tr.credited(inr(b.credited)),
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
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.foreground),
                  ),
              ],
            ),
            if (actions && b != null)
              PopupMenuButton<String>(
                key: ValueKey('invoice-menu-${invoice.number}'),
                tooltip: tr.invoiceActions,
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
                      await previewInvoice(context, ref, invoice);
                  }
                },
                itemBuilder: (_) => [
                  if (!b.outstanding.isZero) ...[
                    PopupMenuItem(value: 'pay', child: Text(tr.recordPayment)),
                    PopupMenuItem(value: 'link', child: Text(tr.paymentLinkQr)),
                  ],
                  PopupMenuItem(value: 'credit', child: Text(tr.creditNote)),
                  PopupMenuItem(value: 'print', child: Text(tr.printInvoice)),
                ],
              )
            else
              IconButton(
                tooltip: tr.print,
                onPressed: () => previewInvoice(context, ref, invoice),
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
                owed.isZero ? tr.nothingDue : tr.amountDue(inr(owed)),
                key: const Key('patient-due'),
                style: text.headlineSmall?.copyWith(color: owed.isZero ? null : Theme.of(context).colorScheme.error),
              ),
              if (!advance.isZero) Text(tr.advanceHeld(inr(advance)), style: text.bodyMedium),
              // The solid button is the likely next step: take what is owed,
              // or else bill what was done.
              _MainOrQuiet(
                key: const Key('record-payment'),
                main: !owed.isZero,
                onPressed: () => showRecordPayment(context, patientId: patientId, balances: list),
                icon: Icons.payments_outlined,
                label: tr.recordPayment,
              ),
              _MainOrQuiet(
                key: const Key('patient-new-invoice'),
                main: owed.isZero,
                onPressed: () => context.push('/patients/$patientId/invoice'),
                icon: Icons.add,
                label: tr.newInvoice,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ready.isEmpty ? tr.noCompletedTreatmentWaitingToBe : tr.doneNotYetBilled(ready.length),
            style: text.titleSmall,
          ),
          for (final i in ready) Text('• ${i.displayName}'),
          const Divider(height: 32),
          Text(list.isEmpty ? tr.noInvoicesYetSentence : tr.invoices, style: text.titleSmall),
          for (final b in list) InvoiceTile(invoice: b.invoice, balance: b, actions: true),
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(tr.payments, style: text.titleSmall),
            for (final p in payments)
              _PaymentTile(payment: p, invoices: {for (final b in list) b.invoice.id: b.invoice}),
          ],
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(tr.creditNotes, style: text.titleSmall),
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
    final towards = p.invoiceId == null ? tr.advance : (invoices[p.invoiceId]?.number ?? tr.invoice);
    final status = switch (p.status) {
      PaymentStatus.pending => tr.linkSentNotPaidYet,
      PaymentStatus.failed => tr.linkCancelledOrExpired,
      PaymentStatus.captured => p.refunded.isZero ? null : tr.refunded(inr(p.refunded)),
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
          [
            _dateTime.format(p.receivedAt),
            towards,
            if (p.reference != null) tr.paymentReference(p.reference!),
            ?status,
          ].join(' · '),
        ),
        trailing: PopupMenuButton<String>(
          key: ValueKey('payment-menu-${p.id}'),
          tooltip: tr.paymentActions,
          onSelected: (v) async {
            switch (v) {
              case 'receipt':
                await previewReceipt(context, ref, p);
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
                      title: Text(tr.scanToPay(inr(p.amount))),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QrView(data: p.paymentUrl!, size: 220),
                          const SizedBox(height: 8),
                          SelectableText(p.paymentUrl!),
                        ],
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.close))],
                    ),
                  );
                }
              case 'resend':
                await sendOnWhatsApp(
                  context,
                  ref,
                  patientId: p.patientId,
                  kind: MessageKind.paymentLink,
                  what: tr.paymentLink,
                  relatedType: 'payment',
                  relatedId: p.id,
                  vars: {'link': p.paymentUrl!, 'amount': inr(p.amount)},
                );
              case 'cancel':
                try {
                  await ref.read(repositoryProvider).cancelPaymentLink(p);
                } on Object catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
                  }
                }
                invalidatePayments(ref, p.patientId);
            }
          },
          itemBuilder: (_) => [
            if (p.isCaptured) ...[
              PopupMenuItem(value: 'receipt', child: Text(tr.printReceipt)),
              if (!p.refundable.isZero) PopupMenuItem(value: 'refund', child: Text(tr.refund)),
            ],
            if (p.status == PaymentStatus.pending && p.paymentUrl != null) ...[
              PopupMenuItem(value: 'show-link', child: Text(tr.showQr)),
              PopupMenuItem(value: 'resend', child: Text(tr.sendAgainOnWhatsapp)),
              PopupMenuItem(value: 'cancel', child: Text(tr.cancelLink)),
            ],
          ],
        ),
      ),
    );
  }
}
