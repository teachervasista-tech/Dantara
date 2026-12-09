import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/offline/offline_repository.dart';
import '../../data/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.medical_services_outlined),
            title: const Text('Procedure catalogue'),
            subtitle: const Text('Prices, chair time, GST and recall intervals'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/procedures'),
          ),
          ListTile(
            key: const Key('open-staff'),
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Staff and roles'),
            subtitle: const Text('Invite people and choose what they can do'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/staff'),
          ),
          ListTile(
            key: const Key('open-chairs'),
            leading: const Icon(Icons.schedule),
            title: const Text('Chairs and opening hours'),
            subtitle: const Text('Chairs, sessions, slot length and closed days'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/chairs'),
          ),
          ListTile(
            leading: const Icon(Icons.chat_outlined),
            title: const Text('WhatsApp and SMS messages'),
            subtitle: const Text('Templates, SMS fallback, reminders and what was sent'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/messages'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_outlined),
            title: const Text('Invoice series and GSTIN'),
            subtitle: const Text('GST registration, state and invoice numbering'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/billing'),
          ),
          if (me?.role == 'owner')
            ListTile(
              key: const Key('open-audit'),
              leading: const Icon(Icons.policy_outlined),
              title: const Text('Audit log'),
              subtitle: const Text('Who changed or opened what, and when'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/settings/audit'),
            ),
          if (ref.watch(signOutProvider) case final signOut?) ...[
            const Divider(),
            ListTile(
              key: const Key('sign-out'),
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              subtitle: Text(
                me == null
                    ? 'Removes clinic data saved on this device'
                    : '${me.name} · removes clinic data saved on this device',
              ),
              onTap: () => _signOut(context, ref, signOut),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref, Future<void> Function() signOut) async {
    final repo = ref.read(repositoryProvider);
    final pending = repo is OfflineRepository ? await repo.pendingCount() : 0;
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(
          pending == 0
              ? 'Patient data saved on this device for offline use will be removed.'
              : '$pending change${pending == 1 ? '' : 's'} made offline ${pending == 1 ? 'has' : 'have'} not been sent yet and will be lost. '
                    'Reconnect and wait for the banner to clear first if you can.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay signed in')),
          FilledButton(
            key: const Key('confirm-sign-out'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(pending == 0 ? 'Sign out' : 'Sign out and discard'),
          ),
        ],
      ),
    );
    if (ok == true) await signOut();
  }
}
