import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/pdf.dart' show loadPdfTheme;
import 'package:flutter/material.dart';

import 'api.dart';
import 'documents_view.dart';
import 'save_file.dart' as files;
import 'strings.dart';

typedef OpenUrl = Future<void> Function(Uri url);

/// The page behind `/p/<token>`.
class PatientLinkScreen extends StatefulWidget {
  const PatientLinkScreen({
    super.key,
    required this.token,
    required this.api,
    required this.openUrl,
    this.clock,
    this.lang,
    this.saveFile = files.saveFile,
    this.loadPdfFonts = loadPdfTheme,
  });
  final String? token;
  final PatientLinkApi api;
  final OpenUrl openUrl;
  final DateTime Function()? clock;
  final Lang? lang;
  final files.SaveFile saveFile;
  final LoadPdfTheme loadPdfFonts;

  @override
  State<PatientLinkScreen> createState() => _PatientLinkScreenState();
}

class _PatientLinkScreenState extends State<PatientLinkScreen> {
  late var _lang = widget.lang ?? Lang.en;
  PatientLinkView? _view;
  LinkException? _error;

  /// How the last one-time code went out: 'whatsapp' or 'sms'.
  var _otpChannel = 'whatsapp';
  var _busy = false;

  S get s => S(_lang);
  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    if (widget.token != null) _run(() => widget.api.view(widget.token!));
  }

  /// Runs a server call; a dead link replaces the page, other problems show briefly.
  Future<void> _run(Future<PatientLinkView?> Function() call) async {
    setState(() => _busy = true);
    try {
      final view = await call();
      if (!mounted) return;
      setState(() {
        if (view != null) _view = view;
        _error = null;
      });
    } on LinkException catch (e) {
      if (!mounted) return;
      if (e.isFatal || _view == null) {
        setState(() => _error = e);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    return Scaffold(
      appBar: AppBar(
        title: Text(view?.clinicName ?? 'Dantara'),
        actions: [
          TextButton(
            key: const Key('lang'),
            onPressed: () => setState(() => _lang = _lang == Lang.en ? Lang.hi : Lang.en),
            child: Text(s.switchTo),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _body(context, view),
        ),
      ),
    );
  }

  Widget _message(String text, {Widget? action}) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (action != null) ...[const SizedBox(height: 16), action],
        ]),
      );

  Widget _body(BuildContext context, PatientLinkView? view) {
    if (widget.token == null) return _message(s.noToken);
    if (_error != null) {
      return _message(
        _error!.message,
        action: _error!.isFatal
            ? null
            : FilledButton(onPressed: () => _run(() => widget.api.view(widget.token!)), child: Text(s.tryAgain)),
      );
    }
    if (view == null) return _message(s.loading);
    final token = widget.token!;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(s.hello(view.patientFirstName), style: text.headlineSmall),
        const SizedBox(height: 12),
        if (view.otpRequired)
          _OtpGate(
            s: s,
            phone: view.otpPhone ?? '',
            busy: _busy,
            sentBy: _otpChannel,
            onSend: () => _run(() async {
              final channel = await widget.api.sendOtp(token);
              if (mounted) setState(() => _otpChannel = channel);
              return null;
            }),
            onVerify: (code) => _run(() => widget.api.verifyOtp(token, code)),
          )
        else
          switch (view.purpose) {
            LinkPurpose.appointment when view.appointment != null => _AppointmentCard(
                s: s,
                appointment: view.appointment!,
                now: _now,
                busy: _busy,
                onAction: (a) => _run(() => widget.api.appointmentAction(token, a)),
              ),
            LinkPurpose.plan when view.plan != null => view.plan!.awaitingDecision
                ? _PlanApproval(
                    key: ValueKey(view.plan!.version.version),
                    s: s,
                    plan: view.plan!,
                    now: _now,
                    busy: _busy,
                    onDecide: (decision, name) => _run(() => widget.api.decidePlan(token, decision, signedName: name)),
                  )
                : _Done(text: s.planDone(view.plan!.status)),
            LinkPurpose.payment when view.payment != null => _Bills(
                s: s,
                payment: view.payment!,
                busy: _busy,
                onPay: (number) => _run(() async {
                  await widget.openUrl(await widget.api.pay(token, invoiceNumber: number));
                  return null;
                }),
              ),
            LinkPurpose.documents when view.documents != null => DocumentsView(
                s: s,
                documents: view.documents!,
                now: _now,
                saveFile: widget.saveFile,
                loadTheme: widget.loadPdfFonts,
              ),
            _ => _Done(text: s.noDocuments),
          },
        if (view.clinicPhone.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(s.callClinic(view.clinicPhone), style: text.bodySmall, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(text, key: const Key('done-message'), style: Theme.of(context).textTheme.titleMedium),
        ),
      );
}

class _OtpGate extends StatefulWidget {
  const _OtpGate({
    required this.s,
    required this.phone,
    required this.busy,
    required this.onSend,
    required this.onVerify,
    this.sentBy = 'whatsapp',
  });
  final S s;
  final String phone;
  final String sentBy;
  final bool busy;
  final Future<void> Function() onSend;
  final Future<void> Function(String code) onVerify;

  @override
  State<_OtpGate> createState() => _OtpGateState();
}

class _OtpGateState extends State<_OtpGate> {
  final _code = TextEditingController();
  var _sent = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.otpTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(s.otpExplain(widget.phone)),
          const SizedBox(height: 16),
          if (_sent) ...[
            Text(s.codeSent(widget.sentBy), key: const Key('code-sent')),
            const SizedBox(height: 8),
            TextField(
              key: const Key('otp-field'),
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofillHints: const [AutofillHints.oneTimeCode],
              decoration: InputDecoration(labelText: s.enterCode),
            ),
            FilledButton(
              key: const Key('verify-code'),
              onPressed: widget.busy ? null : () => widget.onVerify(_code.text),
              child: Text(s.verify),
            ),
            TextButton(onPressed: widget.busy ? null : widget.onSend, child: Text(s.resendCode)),
          ] else
            FilledButton(
              key: const Key('send-code'),
              onPressed: widget.busy
                  ? null
                  : () async {
                      await widget.onSend();
                      if (mounted) setState(() => _sent = true);
                    },
              child: Text(s.sendCode),
            ),
        ]),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({required this.s, required this.appointment, required this.now, required this.busy, required this.onAction});
  final S s;
  final LinkAppointment appointment;
  final DateTime now;
  final bool busy;
  final Future<void> Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    final text = Theme.of(context).textTheme;
    final canAct = a.canAct(now);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.yourAppointment, style: text.titleMedium),
          const SizedBox(height: 8),
          Text(s.date(a.startsAt), style: text.headlineSmall),
          Text('${s.time(a.startsAt)} – ${s.time(a.endsAt)}', style: text.titleLarge),
          if (a.procedureName != null || a.dentistName != null)
            Text([?a.procedureName, if (a.dentistName != null) s.withDentist(a.dentistName!)].join(' · ')),
          const SizedBox(height: 12),
          Text(s.appointmentStatus(a.status), key: const Key('appt-status'), style: text.titleSmall),
          if (a.rescheduleRequested) ...[const SizedBox(height: 8), Text(s.rescheduleRequested)],
          const SizedBox(height: 16),
          if (!canAct && (a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed))
            Text(s.cannotChange)
          else if (canAct) ...[
            if (a.status == AppointmentStatus.booked)
              FilledButton(key: const Key('appt-confirm'), onPressed: busy ? null : () => onAction('confirm'), child: Text(s.confirm)),
            if (!a.rescheduleRequested)
              OutlinedButton(
                key: const Key('appt-reschedule'),
                onPressed: busy ? null : () => onAction('reschedule'),
                child: Text(s.reschedule),
              ),
            TextButton(
              key: const Key('appt-cancel'),
              onPressed: busy
                  ? null
                  : () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(s.cancelAsk),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.keep)),
                            FilledButton(
                              key: const Key('appt-cancel-yes'),
                              onPressed: () => Navigator.pop(context, true),
                              child: Text(s.yesCancel),
                            ),
                          ],
                        ),
                      );
                      if (yes == true) await onAction('cancel');
                    },
              child: Text(s.cancel),
            ),
          ],
        ]),
      ),
    );
  }
}

class _PlanApproval extends StatefulWidget {
  const _PlanApproval({super.key, required this.s, required this.plan, required this.now, required this.busy, required this.onDecide});
  final S s;
  final LinkPlan plan;
  final DateTime now;
  final bool busy;
  final Future<void> Function(PlanDecision decision, String signedName) onDecide;

  @override
  State<_PlanApproval> createState() => _PlanApprovalState();
}

class _PlanApprovalState extends State<_PlanApproval> {
  late final TreatmentPlan _plan = widget.plan.version.plan;
  late final _selection = _plan.resolveSelection();
  final _declined = <String>{};
  final _name = TextEditingController();
  var _agreed = false;

  SupplyType get _supply => widget.plan.version.supply;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The decision as it stands, or null when this combination cannot be priced
  /// (a plan discount larger than what is left).
  (PlanDecision, Money)? get _current {
    try {
      final chosen = _plan.selectedItems(_selection).map((i) => i.id).toSet();
      final d = decidePlan(_plan, at: widget.now, selection: _selection, declined: _declined.intersection(chosen));
      final total = d.isAcceptance
          ? applyDecision(_plan, d).estimate(selection: _selection, supply: _supply).total
          : Money.none;
      return (d, total);
    } on ArgumentError {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final text = Theme.of(context).textTheme;
    final groups = _plan.optionGroups;
    final selected = _plan.selectedItems(_selection);
    final byPhase = <int, List<PlanItem>>{};
    for (final i in selected) {
      byPhase.putIfAbsent(i.phase, () => []).add(i);
    }
    final phases = byPhase.keys.toList()..sort();
    final current = _current;
    final canApprove = current != null &&
        current.$1.isAcceptance &&
        _agreed &&
        _name.text.trim().length >= 2 &&
        !widget.busy;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.yourPlan, style: text.titleLarge),
      const SizedBox(height: 4),
      Text(s.planIntro),
      for (final MapEntry(key: group, value: keys) in groups.entries)
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: RadioGroup<String>(
              groupValue: _selection[group],
              onChanged: (v) => setState(() => _selection[group] = v!),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(s.chooseOne, style: text.titleSmall)),
                for (final key in keys)
                  RadioListTile<String>(
                    key: ValueKey('option-$group-$key'),
                    value: key,
                    title: Text(_plan.optionLabel(group, key)),
                    subtitle: Text([
                      if (key == keys.first) s.recommended,
                      for (final i in _plan.items.where((i) => i.optionGroup == group && i.optionKey == key)) i.displayName,
                    ].join(' · ')),
                  ),
              ]),
            ),
          ),
        ),
      for (final phase in phases) ...[
        Padding(padding: const EdgeInsets.only(top: 16, bottom: 4), child: Text(s.visit(phase), style: text.titleSmall)),
        for (final i in byPhase[phase]!)
          CheckboxListTile(
            key: ValueKey('item-${i.id}'),
            contentPadding: EdgeInsets.zero,
            value: !_declined.contains(i.id),
            onChanged: i.status == PlanItemStatus.completed
                ? null
                : (v) => setState(() => v == true ? _declined.remove(i.id) : _declined.add(i.id)),
            title: Text(i.displayName),
            secondary: Text(formatInr(i.price - i.discount, showPaise: false)),
          ),
      ],
      const Divider(height: 32),
      Row(children: [
        Expanded(child: Text(s.total, style: text.titleMedium)),
        Text(
          current == null ? '—' : formatInr(current.$2, showPaise: current.$2.paise % 100 != 0),
          key: const Key('plan-total'),
          style: text.titleLarge,
        ),
      ]),
      Text(current == null ? s.discountTooBig : s.gstIncluded, style: text.bodySmall),
      const SizedBox(height: 16),
      Text(s.consentNote, style: text.bodySmall),
      Card(
        child: Padding(padding: const EdgeInsets.all(12), child: Text(widget.plan.consentText, key: const Key('consent-text'))),
      ),
      CheckboxListTile(
        key: const Key('agree'),
        contentPadding: EdgeInsets.zero,
        value: _agreed,
        onChanged: (v) => setState(() => _agreed = v ?? false),
        title: Text(s.agree),
      ),
      TextField(
        key: const Key('signed-name'),
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: s.typeName),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      FilledButton(
        key: const Key('approve-plan'),
        onPressed: canApprove ? () => widget.onDecide(current.$1, _name.text) : null,
        child: Text(s.approve),
      ),
      TextButton(
        key: const Key('decline-plan'),
        onPressed: widget.busy
            ? null
            : () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(s.declineAsk),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.keep)),
                      FilledButton(
                        key: const Key('decline-yes'),
                        onPressed: () => Navigator.pop(context, true),
                        child: Text(s.yesDecline),
                      ),
                    ],
                  ),
                );
                if (yes == true) {
                  await widget.onDecide(decidePlan(_plan, at: widget.now, selection: _selection, declineAll: true), '');
                }
              },
        child: Text(s.declineAll),
      ),
    ]);
  }
}

class _Bills extends StatelessWidget {
  const _Bills({required this.s, required this.payment, required this.busy, required this.onPay});
  final S s;
  final LinkPayment payment;
  final bool busy;
  final Future<void> Function(String invoiceNumber) onPay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    String money(Money m) => formatInr(m, showPaise: m.paise % 100 != 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.yourBills, style: text.titleLarge),
      const SizedBox(height: 8),
      Text(
        payment.amountDue.isZero ? s.nothingDue : s.amountDue(money(payment.amountDue)),
        key: const Key('amount-due'),
        style: text.headlineSmall,
      ),
      for (final i in payment.invoices)
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(i.number, style: text.titleSmall)),
                Text(money(i.total)),
              ]),
              Text(s.date(i.date), style: text.bodySmall),
              const SizedBox(height: 8),
              if (i.outstanding.paise <= 0)
                Text(s.paid, style: text.titleSmall?.copyWith(color: Colors.green.shade700))
              else
                FilledButton(
                  key: ValueKey('pay-${i.number}'),
                  onPressed: busy ? null : () => onPay(i.number),
                  child: Text(s.pay(money(i.outstanding))),
                ),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      Text(s.payNote, style: text.bodySmall),
    ]);
  }
}
