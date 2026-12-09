import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

/// WhatsApp templates. The wording must match what is approved in WhatsApp
/// Business Manager under the same template name; editing here does not
/// change the approved text, so a new wording needs a new approved name.
class MessageTemplatesScreen extends ConsumerWidget {
  const MessageTemplatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(messageTemplatesProvider);
    final log = ref.watch(messageLogProvider(null)).value ?? const <MessageLogEntry>[];
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('WhatsApp messages')),
      body: asyncView(
        templates,
        (list) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Patients get these only if they agreed to WhatsApp messages and have not replied STOP. '
              'Reminders go out the day before and two hours before a visit; recalls go out a week before they are due.',
              style: text.bodySmall,
            ),
            for (final t in list)
              Card(
                margin: const EdgeInsets.only(top: 8),
                child: SwitchListTile(
                  key: ValueKey('template-${t.kind.key}'),
                  title: Text(t.kind.label),
                  subtitle: Text('${t.body}\n${t.waTemplateName}', maxLines: 4, overflow: TextOverflow.ellipsis),
                  isThreeLine: true,
                  value: t.active,
                  onChanged: (on) async {
                    await ref.read(repositoryProvider).saveMessageTemplate(t.copyWith(active: on));
                    ref.invalidate(messageTemplatesProvider);
                  },
                  secondary: IconButton(
                    key: ValueKey('edit-template-${t.kind.key}'),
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
                dense: true,
                leading: Icon(switch (m.status) {
                  MessageStatus.failed || MessageStatus.skippedNoConsent => Icons.error_outline,
                  MessageStatus.read => Icons.done_all,
                  MessageStatus.queued => Icons.schedule,
                  _ => Icons.check,
                }),
                title: Text('${m.kind.label} · ${maskPhone(m.toPhone)}'),
                subtitle: Text(
                  [
                    DateFormat('d MMM, h:mm a').format(m.createdAt),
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

class _TemplateDialog extends ConsumerStatefulWidget {
  const _TemplateDialog({required this.template});
  final MessageTemplate template;

  @override
  ConsumerState<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends ConsumerState<_TemplateDialog> {
  late final _name = TextEditingController(text: widget.template.waTemplateName);
  late final _body = TextEditingController(text: widget.template.body);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final updated = widget.template.copyWith(waTemplateName: _name.text.trim(), body: _body.text.trim());
    final problem = templateProblem(updated);
    if (problem != null) return setState(() => _error = problem);
    await ref.read(repositoryProvider).saveMessageTemplate(updated);
    ref.invalidate(messageTemplatesProvider);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.template.kind.label),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('template-name'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Approved template name'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('template-body'),
            controller: _body,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Wording, exactly as approved'),
          ),
          const SizedBox(height: 8),
          Text(
            'Placeholders: ${knownVariables.map((v) => '{{$v}}').join(' ')}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('template-save'), onPressed: _save, child: const Text('Save')),
    ],
  );
}
