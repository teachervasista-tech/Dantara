import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../auth/two_step_auth.dart';
import '../auth/two_step_screens.dart';
import '../common/formatting.dart';

/// Settings → Two-step sign-in: this person's authenticator apps and, for
/// owners, the rule for the whole clinic.
class TwoStepScreen extends ConsumerWidget {
  const TwoStepScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(twoStepAuthProvider);
    final isOwner = ref.watch(meProvider).value?.role == 'owner';
    return Scaffold(
      appBar: AppBar(title: Text(tr.twoStep)),
      body: auth == null
          ? const SizedBox.shrink()
          : asyncView(
              ref.watch(authenticatorsProvider),
              onRetry: () => ref.invalidate(authenticatorsProvider),
              (mine) => Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _Mine(auth: auth, mine: mine),
                      if (isOwner) ...[const Divider(height: 40), _Clinic(ownerHasIt: mine.isNotEmpty)],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

Future<bool> _ask(BuildContext context, {required String title, required String text, required String action}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.cancel)),
          FilledButton(
            key: const Key('confirm-two-step'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class _Mine extends ConsumerStatefulWidget {
  const _Mine({required this.auth, required this.mine});
  final TwoStepAuth auth;
  final List<Authenticator> mine;

  @override
  ConsumerState<_Mine> createState() => _MineState();
}

class _MineState extends ConsumerState<_Mine> {
  var _adding = false;

  void _refresh() {
    ref.invalidate(authenticatorsProvider);
    ref.invalidate(staffWithTwoStepProvider);
  }

  Future<void> _remove(Authenticator a) async {
    final last = widget.mine.length == 1;
    try {
      // Read now: an owner may have switched the rule on since the screen opened.
      if (last && await ref.refresh(twoStepRequiredProvider.future)) {
        if (mounted) showMessage(context, tr.twoStepCannotRemove);
        return;
      }
      if (!mounted) return;
      final ok = await _ask(
        context,
        title: tr.twoStepRemoveQuestion,
        text: last ? tr.twoStepRemoveLast : tr.twoStepRemoveOne,
        action: tr.remove,
      );
      if (!ok) return;
      await widget.auth.remove(a.id);
      if (mounted) _refresh();
    } catch (e) {
      if (mounted) showMessage(context, twoStepProblem(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final on = widget.mine.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr.twoStepYours, style: text.titleMedium),
        const SizedBox(height: 4),
        Text(on ? tr.twoStepOnHelp : tr.twoStepOffHelp),
        const SizedBox(height: 12),
        for (final a in widget.mine)
          ListTile(
            key: ValueKey('authenticator-${a.id}'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_android),
            title: Text(tr.twoStepAuthenticator(DateFormat('d MMM yyyy').format(a.addedAt))),
            trailing: TextButton(onPressed: () => _remove(a), child: Text(tr.remove)),
          ),
        if (_adding)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TwoStepSetup(
                    auth: widget.auth,
                    onDone: () {
                      if (!mounted) return;
                      setState(() => _adding = false);
                      _refresh();
                      showMessage(context, tr.twoStepIsOn);
                    },
                  ),
                  TextButton(onPressed: () => setState(() => _adding = false), child: Text(tr.cancel)),
                ],
              ),
            ),
          )
        else ...[
          if (on) Text(tr.twoStepAddAnotherHelp, style: text.bodySmall),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: on
                ? OutlinedButton(
                    key: const Key('add-authenticator'),
                    onPressed: () => setState(() => _adding = true),
                    child: Text(tr.twoStepAddAnother),
                  )
                : FilledButton(
                    key: const Key('add-authenticator'),
                    onPressed: () => setState(() => _adding = true),
                    child: Text(tr.twoStepSetUpTitle),
                  ),
          ),
        ],
      ],
    );
  }
}

class _Clinic extends ConsumerWidget {
  const _Clinic({required this.ownerHasIt});
  final bool ownerHasIt;

  Future<void> _require(BuildContext context, WidgetRef ref, bool on) async {
    try {
      if (on) {
        final (staff, have) = await (
          ref.refresh(staffProvider.future),
          ref.refresh(staffWithTwoStepProvider.future),
        ).wait;
        if (!context.mounted) return;
        final without = [for (final s in staff) if (s.active && !have.contains(s.id)) s.name];
        final ok = await _ask(
          context,
          title: tr.twoStepRequireQuestion,
          text: without.isEmpty ? tr.twoStepRequireReady : tr.twoStepRequireNow(without.join(', ')),
          action: tr.twoStepRequireAction,
        );
        if (!ok) return;
      }
      await ref.read(repositoryProvider).requireTwoStep(on);
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e));
    }
    if (context.mounted) ref.invalidate(twoStepRequiredProvider);
  }

  Future<void> _reset(BuildContext context, WidgetRef ref, StaffMember s) async {
    final ok = await _ask(
      context,
      title: tr.twoStepResetQuestion(s.name),
      text: tr.twoStepResetHelp,
      action: tr.twoStepReset,
    );
    if (!ok) return;
    try {
      await ref.read(repositoryProvider).resetTwoStep(s.id);
      if (context.mounted) showMessage(context, tr.twoStepResetDone(s.name));
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e));
    }
    if (context.mounted) ref.invalidate(staffWithTwoStepProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final required = ref.watch(twoStepRequiredProvider).value;
    final staff = ref.watch(staffProvider).value ?? const <StaffMember>[];
    final have = ref.watch(staffWithTwoStepProvider).value;
    final meId = ref.watch(meProvider).value?.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr.twoStepEveryone, style: text.titleMedium),
        SwitchListTile(
          key: const Key('require-two-step'),
          contentPadding: EdgeInsets.zero,
          title: Text(tr.twoStepRequire),
          subtitle: Text(ownerHasIt ? tr.twoStepRequireHelp : tr.twoStepYourselfFirst),
          value: required ?? false,
          onChanged: required == null || (!ownerHasIt && !required) ? null : (v) => _require(context, ref, v),
        ),
        if (have != null)
          for (final s in staff)
            if (s.active)
              ListTile(
                key: ValueKey('two-step-${s.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(s.name),
                subtitle: Text('${trRole(s.role)} · ${have.contains(s.id) ? tr.twoStepStaffOn : tr.twoStepStaffOff}'),
                trailing: have.contains(s.id) && s.id != meId
                    ? TextButton(onPressed: () => _reset(context, ref, s), child: Text(tr.twoStepReset))
                    : null,
              ),
      ],
    );
  }
}
