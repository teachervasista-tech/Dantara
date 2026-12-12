import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';

final clinicAccountsProvider = FutureProvider<List<ClinicAccount>>(
  (ref) => ref.watch(repositoryProvider).clinicAccounts(),
);

String accountName(AccountProvider p) => switch (p) {
  AccountProvider.whatsapp => tr.whatsappAccount,
  AccountProvider.sms => tr.smsAccount,
  AccountProvider.razorpay => tr.razorpayAccount,
};

/// Settings → Accounts: the clinic's own WhatsApp number, SMS sender and
/// Razorpay account. Owners enter the keys; nobody can read them back.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final isOwner = ref.watch(meProvider).value?.role == 'owner';
    return Scaffold(
      appBar: AppBar(title: Text(tr.accountsTitle)),
      body: asyncView(
        ref.watch(clinicAccountsProvider),
        onRetry: () => ref.invalidate(clinicAccountsProvider),
        (accounts) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: const Key('accounts-list'),
              padding: const EdgeInsets.all(16),
              children: [
                Text(tr.accountsIntro, style: text.bodyMedium),
                if (!isOwner)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(tr.accountsOnlyOwner, style: text.bodySmall),
                  ),
                const SizedBox(height: 12),
                for (final p in AccountProvider.values)
                  _AccountCard(
                    key: ValueKey(p),
                    provider: p,
                    saved: accounts.where((a) => a.provider == p).firstOrNull,
                    canEdit: isOwner,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountCard extends ConsumerStatefulWidget {
  const _AccountCard({super.key, required this.provider, required this.saved, required this.canEdit});
  final AccountProvider provider;
  final ClinicAccount? saved;
  final bool canEdit;

  @override
  ConsumerState<_AccountCard> createState() => _AccountCardState();
}

class _AccountCardState extends ConsumerState<_AccountCard> {
  final _fields = <String, TextEditingController>{};
  final _keys = <String, TextEditingController>{};
  late Set<String> _languages;
  String? _error;
  var _busy = false;

  AccountProvider get _p => widget.provider;

  /// The settings an owner types, with their labels.
  List<(String, String)> get _settingFields => switch (_p) {
    AccountProvider.whatsapp => [('phone_number_id', tr.phoneNumberId), ('otp_template', tr.codeTemplateName)],
    AccountProvider.sms => [('otp_template_id', tr.smsCodeTemplateId)],
    AccountProvider.razorpay => [('key_id', tr.razorpayKeyId)],
  };

  String _keyLabel(String key) => switch (key) {
    'token' => tr.accessToken,
    'app_secret' => tr.appSecret,
    'auth_key' => tr.smsAuthKey,
    'key_secret' => tr.razorpayKeySecret,
    _ => tr.razorpayWebhookSecret,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_AccountCard old) {
    super.didUpdateWidget(old);
    if (old.saved != widget.saved) _load();
  }

  void _load() {
    for (final (k, _) in _settingFields) {
      (_fields[k] ??= TextEditingController()).text = widget.saved?.text(k) ?? (k == 'otp_template' ? 'dantara_otp' : '');
    }
    for (final k in _p.keyNames) {
      (_keys[k] ??= TextEditingController()).clear();
    }
    _languages = {...?widget.saved?.codeLanguages, 'en'};
  }

  @override
  void dispose() {
    for (final c in [..._fields.values, ..._keys.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(clinicAccountsProvider);
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() => _run(
    () => ref
        .read(repositoryProvider)
        .saveClinicAccount(
          _p,
          settings: {
            for (final e in _fields.entries) e.key: e.value.text.trim(),
            if (_p == AccountProvider.whatsapp) 'otp_languages': (_languages.toList()..sort()),
          },
          keys: {for (final e in _keys.entries) e.key: e.value.text.trim()},
        ),
    tr.accountSaved(accountName(_p)),
  );

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.removeAccountTitle(accountName(_p))),
        content: Text(tr.removeAccountBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.cancel)),
          FilledButton(
            key: const Key('remove-account-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr.remove),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(repositoryProvider).removeClinicAccount(_p), tr.accountRemoved(accountName(_p)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final saved = widget.saved;
    final edit = widget.canEdit && !_busy;
    final webhook = ref.read(repositoryProvider).webhookAddress(_p);
    final help = switch (_p) {
      AccountProvider.whatsapp => tr.whatsappAccountHelp,
      AccountProvider.sms => tr.smsAccountHelp,
      AccountProvider.razorpay => tr.razorpayAccountHelp,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(accountName(_p), style: text.titleMedium)),
                Chip(
                  key: Key('account-status-${_p.key}'),
                  avatar: Icon(saved == null ? Icons.radio_button_unchecked : Icons.check_circle, size: 18),
                  label: Text(saved == null ? tr.accountNotSetUp : tr.accountSetUp),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(help, style: text.bodySmall),
            if (saved != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  tr.accountKeysChanged(DateFormat('d MMM y').format(saved.keysChangedAt.toLocal())),
                  style: text.bodySmall,
                ),
              ),
            const SizedBox(height: 12),
            for (final (k, label) in _settingFields)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  key: Key('account-${_p.key}-$k'),
                  controller: _fields[k],
                  enabled: edit,
                  autocorrect: false,
                  decoration: InputDecoration(labelText: label),
                ),
              ),
            if (widget.canEdit)
              for (final k in _p.keyNames)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    key: Key('account-${_p.key}-$k'),
                    controller: _keys[k],
                    enabled: edit,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: _keyLabel(k),
                      helperText: saved != null ? tr.keySavedLeaveEmpty : null,
                    ),
                  ),
                ),
            if (_p == AccountProvider.whatsapp) ...[
              Text(tr.codeLanguagesApproved, style: text.bodyMedium),
              Wrap(
                spacing: 8,
                children: [
                  for (final MapEntry(key: code, value: label) in patientLanguages.entries)
                    FilterChip(
                      key: Key('account-code-language-$code'),
                      label: Text(label),
                      selected: _languages.contains(code),
                      onSelected: !edit || code == 'en'
                          ? null
                          : (on) => setState(() => on ? _languages.add(code) : _languages.remove(code)),
                    ),
                ],
              ),
              Text(tr.codeLanguagesHelp, style: text.bodySmall),
              const SizedBox(height: 12),
            ],
            if (webhook != null) ...[
              _CopyRow(key: Key('webhook-${_p.key}'), label: tr.webhookAddress, value: webhook),
              if (_p == AccountProvider.whatsapp && saved != null)
                _CopyRow(key: const Key('verify-token'), label: tr.webhookVerifyToken, value: saved.text('verify_token')),
              Text(
                _p == AccountProvider.whatsapp ? tr.whatsappWebhookHelp : tr.razorpayWebhookHelp,
                style: text.bodySmall,
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  key: Key('account-error-${_p.key}'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            if (widget.canEdit)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    if (saved != null)
                      TextButton(
                        key: Key('remove-account-${_p.key}'),
                        onPressed: edit ? _remove : null,
                        child: Text(tr.remove),
                      ),
                    FilledButton(
                      key: Key('save-account-${_p.key}'),
                      onPressed: edit ? _save : null,
                      child: Text(tr.save),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CopyRow extends StatelessWidget {
  const _CopyRow({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: text.labelMedium),
                SelectableText(value, style: text.bodySmall?.copyWith(fontFamily: 'monospace')),
              ],
            ),
          ),
          IconButton(
            tooltip: tr.copy,
            icon: const Icon(Icons.copy),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) showMessage(context, tr.copiedText(label));
            },
          ),
        ],
      ),
    );
  }
}
