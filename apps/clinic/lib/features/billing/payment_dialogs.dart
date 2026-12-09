import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr/qr.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import 'receipt_pdf.dart';

const counterMethods = [PaymentMethod.cash, PaymentMethod.upi, PaymentMethod.card, PaymentMethod.bankTransfer];

void _snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Records money received at the counter, against one invoice or as an advance.
Future<void> showRecordPayment(
  BuildContext context, {
  required String patientId,
  required List<InvoiceBalance> balances,
  InvoiceBalance? against,
}) => showDialog<void>(
  context: context,
  builder: (_) => _RecordPaymentDialog(patientId: patientId, balances: balances, initial: against),
);

class _RecordPaymentDialog extends ConsumerStatefulWidget {
  const _RecordPaymentDialog({required this.patientId, required this.balances, this.initial});
  final String patientId;
  final List<InvoiceBalance> balances;
  final InvoiceBalance? initial;

  @override
  ConsumerState<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends ConsumerState<_RecordPaymentDialog> {
  late final _open = widget.balances.where((b) => !b.outstanding.isZero).toList();
  late String? _invoiceId = widget.initial?.invoice.id ?? (_open.isEmpty ? null : _open.first.invoice.id);
  late final _amount = TextEditingController(text: _due == null ? '' : rupeesText(_due!));
  final _reference = TextEditingController();
  var _method = PaymentMethod.cash;
  var _print = true;
  var _saving = false;
  String? _error;

  InvoiceBalance? get _against =>
      _invoiceId == null ? null : widget.balances.firstWhere((b) => b.invoice.id == _invoiceId);
  Money? get _due => _against?.outstanding;

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseRupees(_amount.text);
    final problem = amount == null ? 'Enter the amount received' : paymentProblem(amount: amount, against: _against);
    if (problem != null) return setState(() => _error = problem);
    setState(() => _saving = true);
    try {
      final payment = await ref
          .read(repositoryProvider)
          .recordPayment(
            patientId: widget.patientId,
            invoiceId: _invoiceId,
            amount: amount!,
            method: _method,
            reference: _reference.text,
          );
      invalidatePayments(ref, widget.patientId);
      if (_print) await printReceipt(ref, payment);
      if (mounted) Navigator.pop(context);
    } on ArgumentError catch (e) {
      setState(() {
        _saving = false;
        _error = '${e.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record payment'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String?>(
              key: const Key('payment-invoice'),
              initialValue: _invoiceId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Towards'),
              items: [
                for (final b in _open)
                  DropdownMenuItem(
                    value: b.invoice.id,
                    child: Text('${b.invoice.number} · ${inr(b.outstanding)} due', overflow: TextOverflow.ellipsis),
                  ),
                const DropdownMenuItem(
                  value: null,
                  child: Text('Advance (not against an invoice)', overflow: TextOverflow.ellipsis),
                ),
              ],
              onChanged: (v) => setState(() {
                _invoiceId = v;
                if (_due != null) _amount.text = rupeesText(_due!);
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('payment-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final m in counterMethods)
                  ChoiceChip(
                    key: ValueKey('method-${m.name}'),
                    label: Text(methodLabel(m)),
                    selected: _method == m,
                    onSelected: (_) => setState(() => _method = m),
                  ),
              ],
            ),
            if (_method != PaymentMethod.cash) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('payment-reference'),
                controller: _reference,
                decoration: InputDecoration(
                  labelText: _method == PaymentMethod.upi ? 'UPI reference (UTR), optional' : 'Reference, optional',
                ),
              ),
            ],
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _print,
              onChanged: (v) => setState(() => _print = v ?? false),
              title: const Text('Print receipt'),
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('payment-save'), onPressed: _saving ? null : _save, child: const Text('Record')),
    ],
  );
}

/// Creates a Razorpay link for what is due and shows it as a QR code the
/// patient can scan at the desk, with an option to send it on WhatsApp.
Future<void> showPaymentLink(BuildContext context, InvoiceBalance balance) => showDialog<void>(
  context: context,
  builder: (_) => _PaymentLinkDialog(balance: balance),
);

class _PaymentLinkDialog extends ConsumerStatefulWidget {
  const _PaymentLinkDialog({required this.balance});
  final InvoiceBalance balance;

  @override
  ConsumerState<_PaymentLinkDialog> createState() => _PaymentLinkDialogState();
}

class _PaymentLinkDialogState extends ConsumerState<_PaymentLinkDialog> {
  late final _amount = TextEditingController(text: rupeesText(widget.balance.outstanding));
  var _send = true;
  var _busy = false;
  Payment? _link;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final amount = parseRupees(_amount.text);
    if (amount == null) return setState(() => _error = 'Enter an amount');
    setState(() => _busy = true);
    try {
      final link = await ref
          .read(repositoryProvider)
          .createPaymentLink(widget.balance.invoice, amount: amount, sendWhatsApp: _send);
      invalidatePayments(ref, widget.balance.invoice.patientId);
      setState(() {
        _link = link;
        _busy = false;
      });
    } on ArgumentError catch (e) {
      setState(() {
        _busy = false;
        _error = '${e.message}';
      });
    } on StateError catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = _link;
    return AlertDialog(
      title: Text('Payment link · ${widget.balance.invoice.number}'),
      content: SizedBox(
        width: 360,
        child: link == null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${inr(widget.balance.outstanding)} is due. The patient pays by UPI or card; the payment is '
                    'recorded automatically.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('link-amount'),
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _send,
                    onChanged: (v) => setState(() => _send = v ?? false),
                    title: const Text('Send it on WhatsApp too'),
                  ),
                  if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Scan to pay ${inr(link.amount)}', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  QrView(data: link.paymentUrl!, size: 220),
                  const SizedBox(height: 12),
                  SelectableText(link.paymentUrl!, key: const Key('link-url')),
                ],
              ),
      ),
      actions: link == null
          ? [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
              FilledButton(
                key: const Key('link-create'),
                onPressed: _busy ? null : _create,
                child: const Text('Create link'),
              ),
            ]
          : [
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: link.paymentUrl!));
                  if (context.mounted) _snack(context, 'Link copied');
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy'),
              ),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ],
    );
  }
}

/// A QR code drawn from [data] (no network, no images).
class QrView extends StatelessWidget {
  const QrView({super.key, required this.data, this.size = 200});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    padding: const EdgeInsets.all(8),
    child: CustomPaint(
      size: Size.square(size),
      painter: _QrPainter(QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M))),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.qr);
  final QrImage qr;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / qr.moduleCount;
    final paint = Paint()..color = Colors.black;
    for (var r = 0; r < qr.moduleCount; r++) {
      for (var c = 0; c < qr.moduleCount; c++) {
        if (qr.isDark(r, c)) canvas.drawRect(Rect.fromLTWH(c * cell, r * cell, cell + 0.3, cell + 0.3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.qr != qr;
}

/// Gives back some or all of a received payment.
Future<void> showRefund(BuildContext context, Payment payment) => showDialog<void>(
  context: context,
  builder: (_) => _RefundDialog(payment: payment),
);

class _RefundDialog extends ConsumerStatefulWidget {
  const _RefundDialog({required this.payment});
  final Payment payment;

  @override
  ConsumerState<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends ConsumerState<_RefundDialog> {
  late final _amount = TextEditingController(text: rupeesText(widget.payment.refundable));
  final _reason = TextEditingController();
  late var _method = widget.payment.method == PaymentMethod.paymentLink ? PaymentMethod.upi : widget.payment.method;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseRupees(_amount.text);
    final problem = amount == null
        ? 'Enter the amount to refund'
        : refundProblem(payment: widget.payment, amount: amount, reason: _reason.text);
    if (problem != null) return setState(() => _error = problem);
    setState(() => _saving = true);
    try {
      await ref
          .read(repositoryProvider)
          .refundPayment(widget.payment, amount: amount!, method: _method, reason: _reason.text);
      invalidatePayments(ref, widget.payment.patientId);
      if (mounted) Navigator.pop(context);
    } on ArgumentError catch (e) {
      setState(() {
        _saving = false;
        _error = '${e.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Refund ${methodLabel(widget.payment.method).toLowerCase()} payment'),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Up to ${inr(widget.payment.refundable)} can be refunded.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('refund-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final m in counterMethods)
                ChoiceChip(
                  label: Text(methodLabel(m)),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('refund-reason'),
            controller: _reason,
            decoration: const InputDecoration(labelText: 'Reason'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('refund-save'), onPressed: _saving ? null : _save, child: const Text('Refund')),
    ],
  );
}

/// Reduces what is owed on an invoice (a goodwill discount or a billing
/// mistake) without cancelling it.
Future<void> showCreditNote(BuildContext context, InvoiceBalance balance) => showDialog<void>(
  context: context,
  builder: (_) => _CreditNoteDialog(balance: balance),
);

class _CreditNoteDialog extends ConsumerStatefulWidget {
  const _CreditNoteDialog({required this.balance});
  final InvoiceBalance balance;

  @override
  ConsumerState<_CreditNoteDialog> createState() => _CreditNoteDialogState();
}

class _CreditNoteDialogState extends ConsumerState<_CreditNoteDialog> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseRupees(_amount.text);
    final problem = amount == null
        ? 'Enter the amount to credit'
        : creditNoteProblem(balance: widget.balance, amount: amount, reason: _reason.text);
    if (problem != null) return setState(() => _error = problem);
    setState(() => _saving = true);
    try {
      final note = await ref
          .read(repositoryProvider)
          .issueCreditNote(widget.balance.invoice, amount: amount!, reason: _reason.text);
      invalidatePayments(ref, widget.balance.invoice.patientId);
      if (mounted) {
        _snack(context, 'Credit note ${note.number} issued');
        Navigator.pop(context);
      }
    } on ArgumentError catch (e) {
      setState(() {
        _saving = false;
        _error = '${e.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Credit note · ${widget.balance.invoice.number}'),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Invoices cannot be edited. A credit note reduces what the patient owes and is numbered in its '
            'own series. If the patient has already paid, refund the money as well.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('credit-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Amount (₹)', prefixText: '₹ '),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('credit-reason'),
            controller: _reason,
            decoration: const InputDecoration(labelText: 'Reason'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('credit-save'), onPressed: _saving ? null : _save, child: const Text('Issue')),
    ],
  );
}

/// Queues a WhatsApp message and says what happened; null if it could not be queued.
Future<MessageStatus?> sendOnWhatsApp(
  BuildContext context,
  WidgetRef ref, {
  required String patientId,
  required MessageKind kind,
  required String what,
  String? relatedType,
  String? relatedId,
  Map<String, String> vars = const {},
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final status = await ref
        .read(repositoryProvider)
        .queueMessage(patientId: patientId, kind: kind, relatedType: relatedType, relatedId: relatedId, vars: vars);
    ref.invalidate(messageLogProvider);
    messenger.showSnackBar(SnackBar(content: Text(queuedText(status, what))));
    return status;
  } on StateError catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}
