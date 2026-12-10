import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

/// WhatsApp templates, and the SMS sent instead when WhatsApp fails. The
/// wording must match what is approved: in WhatsApp Business Manager under the
/// same template name, and for SMS on DLT and in MSG91 under the template id.
/// Editing here does not change the approved text.
class MessageTemplatesScreen extends ConsumerStatefulWidget {
  const MessageTemplatesScreen({super.key});
  @override
  ConsumerState<MessageTemplatesScreen> createState() => _MessageTemplatesScreenState();
}

class _MessageTemplatesScreenState extends ConsumerState<MessageTemplatesScreen> {
  var _language = 'en';

  Future<void> _switch(MessageTemplate t, bool on) async {
    try {
      await ref.read(repositoryProvider).saveMessageTemplate(t.copyWith(active: on));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
    ref.invalidate(messageTemplatesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(messageTemplatesProvider);
    final log = ref.watch(messageLogProvider(null)).value ?? const <MessageLogEntry>[];
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('WhatsApp and SMS messages')),
      body: asyncView(
        templates,
        (list) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Patients get these only if they agreed to messages and have not replied STOP. '
              'Reminders go out the day before and two hours before a visit; recalls go out a week before they are due. '
              'When WhatsApp cannot deliver a message, it goes by SMS instead if the message has an SMS template '
              'and the patient agreed to the newer wording that mentions SMS.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<String>(
                key: const Key('template-language'),
                showSelectedIcon: false,
                segments: [
                  for (final MapEntry(key: code, value: name) in patientLanguages.entries)
                    if (list.any((t) => t.language == code)) ButtonSegment(value: code, label: Text(name)),
                ],
                selected: {_language},
                onSelectionChanged: (s) => setState(() => _language = s.single),
              ),
            ),
            if (_language != 'en') ...[
              const SizedBox(height: 8),
              Text(
                'Switch a message on only after WhatsApp has approved this wording in ${patientLanguages[_language]} '
                'under the same template name. Until then these patients get the English message. '
                'An SMS in this language has about 70 characters per part instead of 160, so it costs more.',
                key: const Key('template-language-note'),
                style: text.bodySmall,
              ),
            ],
            for (final t in list.where((t) => t.language == _language))
              Card(
                margin: const EdgeInsets.only(top: 8),
                child: SwitchListTile(
                  key: ValueKey('template-${_key(t)}'),
                  title: Text(t.kind.label),
                  subtitle: Text(
                    '${t.body}\n${t.waTemplateName} · ${t.smsReady ? 'SMS ${t.smsTemplateId}' : 'no SMS'}',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  value: t.active,
                  // English is what everyone else falls back to, so it must be on first.
                  onChanged: t.language == 'en' || list.any((e) => e.language == 'en' && e.kind == t.kind && e.active)
                      ? (on) => _switch(t, on)
                      : null,
                  secondary: IconButton(
                    key: ValueKey('edit-template-${_key(t)}'),
                    tooltip: 'Edit',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => _TemplateDialog(template: t),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            Text('Recent messages', style: text.titleSmall),
            if (log.isEmpty) const Text('Nothing sent yet.'),
            for (final m in log.take(50))
              ListTile(
                key: ValueKey('log-${m.id}'),
                dense: true,
                leading: Icon(switch (m.status) {
                  MessageStatus.failed || MessageStatus.skippedNoConsent => Icons.error_outline,
                  MessageStatus.read => Icons.done_all,
                  MessageStatus.queued => Icons.schedule,
                  _ => m.channel == MessageChannel.sms ? Icons.sms_outlined : Icons.check,
                }),
                title: Text('${m.kind.label} · ${maskPhone(m.toPhone)}'),
                subtitle: Text(
                  [
                    DateFormat('d MMM, h:mm a').format(m.createdAt),
                    if (m.channel == MessageChannel.sms) m.fallbackFor != null ? 'SMS, as WhatsApp failed' : 'SMS',
                    messageStatusLabel(m.status),
                    if (m.error != null) m.error!,
                  ].join(' · '),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _key(MessageTemplate t) => t.language == 'en' ? t.kind.key : '${t.language}-${t.kind.key}';

class _TemplateDialog extends ConsumerStatefulWidget {
  const _TemplateDialog({required this.template});
  final MessageTemplate template;

  @override
  ConsumerState<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends ConsumerState<_TemplateDialog> {
  late final _name = TextEditingController(text: widget.template.waTemplateName);
  late final _body = TextEditingController(text: widget.template.body);
  late final _smsId = TextEditingController(text: widget.template.smsTemplateId ?? '');
  late final _smsBody = TextEditingController(text: widget.template.smsBody ?? '');
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _body, _smsId, _smsBody]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final updated = widget.template.copyWith(
      waTemplateName: _name.text.trim(),
      body: _body.text.trim(),
      smsTemplateId: _smsId.text,
      smsBody: _smsBody.text,
    );
    final problem = templateProblem(updated);
    if (problem != null) return setState(() => _error = problem);
    await ref.read(repositoryProvider).saveMessageTemplate(updated);
    ref.invalidate(messageTemplatesProvider);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final parts = smsParts(_smsBody.text.trim());
    return AlertDialog(
      title: Text(
        widget.template.language == 'en'
            ? widget.template.kind.label
            : '${widget.template.kind.label} · ${patientLanguages[widget.template.language]}',
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('template-name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'Approved WhatsApp template name'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('template-body'),
                controller: _body,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'WhatsApp wording, exactly as approved'),
              ),
              const SizedBox(height: 20),
              Text('SMS when WhatsApp fails', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                'Register this wording on DLT through MSG91 (write each placeholder as ##name##), then paste the '
                'template id MSG91 gives you. Leave the id empty to send no SMS for this message.',
                style: small,
              ),
              TextField(
                key: const Key('template-sms-id'),
                controller: _smsId,
                decoration: const InputDecoration(labelText: 'MSG91 template id', hintText: 'not set up'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('template-sms-body'),
                controller: _smsBody,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'SMS wording, exactly as registered',
                  helperText: _smsBody.text.trim().isEmpty
                      ? null
                      : '${parts == 1 ? '1 SMS' : '$parts SMS parts'} before placeholders are filled in; '
                            'links and names make it longer.',
                ),
              ),
              const SizedBox(height: 8),
              Text('Placeholders: ${knownVariables.map((v) => '{{$v}}').join(' ')}', style: small),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('template-save'), onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
