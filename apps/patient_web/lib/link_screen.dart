import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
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
  /// Chosen on this page; until then, the patient's own language.
  late Lang? _chosen = widget.lang;
  PatientLinkView? _view;
  LinkException? _error;

  /// How the last one-time code went out: 'whatsapp' or 'sms'.
  var _otpChannel = 'whatsapp';
  var _busy = false;

  /// The plan's running total, kept in view while the patient scrolls.
  final _planTotal = ValueNotifier<String>('');

  Lang get _lang => _chosen ?? Lang.of(_view?.language);
  S get s => S(_lang);
  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    if (widget.token != null) _run(() => widget.api.view(widget.token!));
  }

  @override
  void dispose() {
    _planTotal.dispose();
    super.dispose();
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.error(e.message))));
        // Back to the code; the server no longer shows the page without it.
        if (e.needsCode) await _run(() => widget.api.view(widget.token!));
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
        toolbarHeight: 68,
        // The clinic is who the patient knows: show its whole name.
        title: Text(
          view?.clinicName ?? 'Dantara',
          style: Theme.of(context).textTheme.titleMedium,
          maxLines: 2,
        ),
        actions: [
          _AppearanceMenu(s: s),
          PopupMenuButton<Lang>(
            key: const Key('lang'),
            tooltip: s.language,
            initialValue: _lang,
            onSelected: (l) => setState(() => _chosen = l),
            itemBuilder: (_) => [
              for (final l in Lang.values) PopupMenuItem(key: ValueKey('lang-${l.name}'), value: l, child: Text(l.label)),
            ],
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.translate, size: 20),
                  const SizedBox(width: 6),
                  Text(_lang.label, style: Theme.of(context).textTheme.labelLarge),
                  const Icon(Icons.arrow_drop_down),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _body(context, view),
        ),
      ),
      bottomNavigationBar: _error == null && view != null && !view.otpRequired && (view.plan?.awaitingDecision ?? false)
          ? ValueListenableBuilder(
              valueListenable: _planTotal,
              builder: (context, total, _) => _TotalBar(label: s.total, total: total),
            )
          : null,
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
        s.error(_error!.message),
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
                names: TreatmentNames(view, _lang),
                now: _now,
                busy: _busy,
                onAction: (a) => _run(() => widget.api.appointmentAction(token, a)),
              ),
            LinkPurpose.plan when view.plan != null => view.plan!.awaitingDecision
                ? _PlanApproval(
                    key: ValueKey(view.plan!.version.version),
                    s: s,
                    plan: view.plan!,
                    names: TreatmentNames(view, _lang),
                    total: _planTotal,
                    now: _now,
                    busy: _busy,
                    onDecide: (decision, name) => _run(() => widget.api.decidePlan(
                          token,
                          decision,
                          signedName: name,
                          consentVersion: view.plan!.consentIn(_lang.name).version,
                        )),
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
                names: TreatmentNames(view, _lang),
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

/// Treatment names for a patient reading in [lang]: the clinic's checked
/// translation, or the English name when there is none.
class TreatmentNames {
  const TreatmentNames(this._view, this.lang);
  final PatientLinkView _view;
  final Lang lang;

  String? translated(String name) => _view.nameIn(lang.name, name);

  /// On one line, e.g. "రూట్ కెనాల్ చికిత్స (Root canal treatment)".
  String inline(String name) => switch (translated(name)) { final t? => '$t ($name)', _ => name };

  /// A plan item with its tooth; the caller shows the English name beneath.
  String item(PlanItem i) => switch (translated(i.description)) {
        final t? => i.displayName.replaceFirst(i.description, t),
        _ => i.displayName,
      };

  /// A plan item on one line, with its English name.
  String itemInline(PlanItem i) => translated(i.description) == null ? i.displayName : '${item(i)} (${i.description})';
}

/// Light, dark, or the same as the device; remembered in this browser.
class _AppearanceMenu extends StatelessWidget {
  const _AppearanceMenu({required this.s});
  final S s;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: appThemeMode,
        builder: (context, mode, _) => PopupMenuButton<ThemeMode>(
          key: const Key('appearance'),
          tooltip: s.appearance,
          icon: Icon(Theme.of(context).brightness == Brightness.dark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
          onSelected: setThemeMode,
          itemBuilder: (_) => [
            for (final (m, label) in [
              (ThemeMode.system, s.appearanceDevice),
              (ThemeMode.light, s.appearanceLight),
              (ThemeMode.dark, s.appearanceDark),
            ])
              CheckedPopupMenuItem(key: ValueKey('appearance-${m.name}'), value: m, checked: m == mode, child: Text(label)),
          ],
        ),
      );
}

class _TotalBar extends StatelessWidget {
  const _TotalBar({required this.label, required this.total});
  final String label;
  final String total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            const SizedBox(width: 12),
            Text(total, key: const Key('total-bar'), style: theme.textTheme.titleLarge),
          ]),
        ),
      ),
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
          child: Column(children: [
            Icon(Icons.task_alt, size: 40, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              text,
              key: const Key('done-message'),
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ]),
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
              autofocus: true,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(letterSpacing: 8),
              onSubmitted: widget.busy ? null : widget.onVerify,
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
  const _AppointmentCard({required this.s, required this.appointment, required this.names, required this.now, required this.busy, required this.onAction});
  final S s;
  final TreatmentNames names;
  final LinkAppointment appointment;
  final DateTime now;
  final bool busy;
  final Future<void> Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final a = appointment;
    final text = Theme.of(context).textTheme;
    final canAct = a.canAct(now);
    final scheme = Theme.of(context).colorScheme;
    final tone = DantaraStatusColors.of(context)[DantaraStatusColors.toneFor(a.status)];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.yourAppointment, style: text.bodySmall),
          const SizedBox(height: 4),
          Text(s.date(a.startsAt), style: text.headlineMedium),
          Text('${s.time(a.startsAt)} – ${s.time(a.endsAt)}', style: text.titleLarge?.copyWith(color: scheme.primary)),
          const SizedBox(height: 8),
          if (a.procedureName != null || a.dentistName != null)
            Text([if (a.procedureName case final name?) names.inline(name), if (a.dentistName != null) s.withDentist(a.dentistName!)].join(' · ')),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Icon(statusIcon(a.status), size: 20, color: tone.foreground),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.appointmentStatus(a.status),
                  key: const Key('appt-status'),
                  style: text.titleSmall?.copyWith(color: tone.foreground),
                ),
              ),
            ]),
          ),
          if (a.rescheduleRequested) ...[const SizedBox(height: 8), Text(s.rescheduleRequested)],
          const SizedBox(height: 16),
          if (!canAct && (a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed))
            Text(s.cannotChange)
          else if (canAct) ...[
            if (a.status == AppointmentStatus.booked)
              FilledButton(key: const Key('appt-confirm'), onPressed: busy ? null : () => onAction('confirm'), child: Text(s.confirm)),
            if (!a.rescheduleRequested) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('appt-reschedule'),
                onPressed: busy ? null : () => onAction('reschedule'),
                child: Text(s.reschedule),
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              key: const Key('appt-cancel'),
              style: TextButton.styleFrom(foregroundColor: scheme.error),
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
  const _PlanApproval({super.key, required this.s, required this.plan, required this.names, required this.total, required this.now, required this.busy, required this.onDecide});
  final S s;
  final LinkPlan plan;
  final TreatmentNames names;
  final ValueNotifier<String> total;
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

  /// Version of the consent the patient ticked. Changing the page's language can
  /// change the wording, and the tick counts only for what they read.
  String? _agreedTo;
  bool get _agreed => _agreedTo == widget.plan.consentIn(widget.s.lang.name).version;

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
    final consent = widget.plan.consentIn(s.lang.name);
    final text = Theme.of(context).textTheme;
    final groups = _plan.optionGroups;
    final selected = _plan.selectedItems(_selection);
    final byPhase = <int, List<PlanItem>>{};
    for (final i in selected) {
      byPhase.putIfAbsent(i.phase, () => []).add(i);
    }
    final phases = byPhase.keys.toList()..sort();
    final current = _current;
    final total = current == null ? '—' : formatInr(current.$2, showPaise: current.$2.paise % 100 != 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.total.value = total;
    });
    final canApprove = current != null &&
        current.$1.isAcceptance &&
        _agreed &&
        _name.text.trim().length >= 2 &&
        !widget.busy;
    final needed = s.stillNeeded(
      treatment: current != null && !current.$1.isAcceptance,
      agreement: !_agreed,
      name: _name.text.trim().length < 2,
    );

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
                      for (final i in _plan.items.where((i) => i.optionGroup == group && i.optionKey == key)) widget.names.itemInline(i),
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
            title: Text(widget.names.item(i)),
            // The English name too, so the patient and the clinic can talk about the same thing.
            subtitle: widget.names.translated(i.description) == null ? null : Text(i.description),
            secondary: Text(formatInr(i.price - i.discount, showPaise: false), style: text.titleSmall),
            controlAffinity: ListTileControlAffinity.leading,
          ),
      ],
      const Divider(height: 32),
      Row(children: [
        Expanded(child: Text(s.total, style: text.titleMedium)),
        Text(
          total,
          key: const Key('plan-total'),
          style: text.titleLarge,
        ),
      ]),
      Text(current == null ? s.discountTooBig : s.gstIncluded, style: text.bodySmall),
      const SizedBox(height: 16),
      Text(s.consentNote(translated: s.lang == Lang.en || consent.version != widget.plan.consentVersion), style: text.bodySmall),
      Card(
        child: Padding(padding: const EdgeInsets.all(12), child: Text(consent.text, key: const Key('consent-text'))),
      ),
      CheckboxListTile(
        key: const Key('agree'),
        contentPadding: EdgeInsets.zero,
        value: _agreed,
        onChanged: (v) => setState(() => _agreedTo = v == true ? consent.version : null),
        title: Text(s.agree),
        controlAffinity: ListTileControlAffinity.leading,
      ),
      TextField(
        key: const Key('signed-name'),
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: s.typeName),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      if (needed != null && current != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(needed, key: const Key('still-needed'), style: text.bodySmall),
        ),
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
        style: text.headlineMedium,
      ),
      for (final i in payment.invoices)
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(i.number, style: text.titleSmall)),
                Text(money(i.total), style: text.titleSmall),
              ]),
              Text(s.date(i.date), style: text.bodySmall),
              const SizedBox(height: 8),
              if (i.outstanding.paise <= 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusPill(label: s.paid, tone: StatusTone.success, icon: Icons.check_circle_outline),
                )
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
