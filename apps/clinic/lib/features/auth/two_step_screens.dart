import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../billing/payment_dialogs.dart' show QrView;
import '../common/language_picker.dart';
import 'two_step_auth.dart';

/// The six digits from an authenticator app, sent as soon as they are complete.
class CodeField extends StatefulWidget {
  const CodeField({super.key, required this.button, required this.onCode, this.autofocus = true});
  final String button;

  /// Throws when the code is refused.
  final Future<void> Function(String code) onCode;
  final bool autofocus;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  final _code = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    if (_code.text.length != 6) return setState(() => _error = tr.twoStepEnterSix);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onCode(_code.text);
    } catch (e) {
      if (mounted) {
        _code.clear();
        setState(() => _error = twoStepProblem(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('two-step-code'),
        controller: _code,
        autofocus: widget.autofocus,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
        decoration: InputDecoration(labelText: tr.twoStepCode, errorText: _error, errorMaxLines: 4),
        onChanged: (v) {
          if (v.length == 6) _send();
        },
        onSubmitted: (_) => _send(),
      ),
      const SizedBox(height: 16),
      FilledButton(
        key: const Key('two-step-send'),
        onPressed: _busy ? null : _send,
        child: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(widget.button),
      ),
    ],
  );
}

/// The steps for adding an authenticator app, used at sign-in and in Settings.
class TwoStepSetup extends StatefulWidget {
  const TwoStepSetup({super.key, required this.auth, required this.onDone});
  final TwoStepAuth auth;
  final VoidCallback onDone;

  @override
  State<TwoStepSetup> createState() => _TwoStepSetupState();
}

class _TwoStepSetupState extends State<TwoStepSetup> {
  late Future<NewAuthenticator> _new = widget.auth.begin();

  /// In groups of four, which are easier to copy by eye.
  static String _grouped(String s) =>
      [for (var i = 0; i < s.length; i += 4) s.substring(i, i + 4 > s.length ? s.length : i + 4)].join(' ');

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _new,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final text = Theme.of(context).textTheme;
      if (snap.hasError) {
        return Column(
          children: [
            Text(twoStepProblem(snap.error!), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => setState(() => _new = widget.auth.begin()), child: Text(tr.tryAgain)),
          ],
        );
      }
      final a = snap.data!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr.twoStepInstall, style: text.bodyLarge),
          const SizedBox(height: 20),
          Text(tr.twoStepScan, style: text.bodyLarge),
          const SizedBox(height: 12),
          Center(
            child: Semantics(label: tr.twoStepQrLabel, image: true, child: QrView(data: a.uri)),
          ),
          const SizedBox(height: 12),
          Text(tr.twoStepKeyHelp, style: text.bodySmall),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  _grouped(a.secret),
                  key: const Key('two-step-key'),
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 1),
                ),
              ),
              IconButton(
                tooltip: tr.copy,
                icon: const Icon(Icons.copy),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: a.secret));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.twoStepKeyCopied)));
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(tr.twoStepType, style: text.bodyLarge),
          const SizedBox(height: 12),
          CodeField(
            button: tr.twoStepTurnOn,
            autofocus: false,
            onCode: (code) async {
              await widget.auth.finish(a.id, code);
              widget.onDone();
            },
          ),
          const SizedBox(height: 12),
          Text(tr.twoStepOtherDevices, style: text.bodySmall),
        ],
      );
    },
  );
}

/// Shown between the password and the app.
class _StepPage extends StatelessWidget {
  const _StepPage({required this.title, required this.onSignOut, required this.children});
  final String title;
  final VoidCallback onSignOut;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: LanguagePicker()),
                const SizedBox(height: 24),
                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 12),
                ...children,
                const SizedBox(height: 8),
                TextButton(key: const Key('two-step-sign-out'), onPressed: onSignOut, child: Text(tr.signOut)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Second step: the code from the authenticator app.
class TwoStepCodeScreen extends StatelessWidget {
  const TwoStepCodeScreen({super.key, required this.onCode, required this.onSignOut, this.savesPassword = false});
  final Future<void> Function(String code) onCode;
  final VoidCallback onSignOut;

  /// A password reset is waiting for this code.
  final bool savesPassword;

  @override
  Widget build(BuildContext context) => _StepPage(
    title: tr.twoStepCodeTitle,
    onSignOut: onSignOut,
    children: [
      Text(tr.twoStepCodeHelp),
      if (savesPassword) ...[const SizedBox(height: 8), Text(tr.twoStepCodeSavesPassword)],
      const SizedBox(height: 20),
      CodeField(button: tr.twoStepContinue, onCode: onCode),
      const SizedBox(height: 16),
      Text(tr.twoStepLostPhone, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

/// The clinic requires two-step sign-in and this person has no authenticator.
class TwoStepSetupScreen extends StatelessWidget {
  const TwoStepSetupScreen({super.key, required this.auth, required this.onDone, required this.onSignOut});
  final TwoStepAuth auth;
  final VoidCallback onDone;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => _StepPage(
    title: tr.twoStepSetUpTitle,
    onSignOut: onSignOut,
    children: [
      Text(tr.twoStepRequiredIntro),
      const SizedBox(height: 20),
      TwoStepSetup(auth: auth, onDone: onDone),
    ],
  );
}

/// Covers the open app while the second step is missing, and keeps whatever
/// was being typed underneath.
class CoverWhile extends StatelessWidget {
  const CoverWhile({super.key, required this.cover, required this.child});

  /// Null when there is nothing to cover.
  final Widget? cover;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Offstage(
        offstage: cover != null,
        child: TickerMode(
          enabled: cover == null,
          child: ExcludeFocus(excluding: cover != null, child: child),
        ),
      ),
      ?cover,
    ],
  );
}
