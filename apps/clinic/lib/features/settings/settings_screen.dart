import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/offline/offline_repository.dart';
import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/appearance_picker.dart';
import '../common/language_picker.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    final clinic = ref.watch(clinicProfileProvider).value;
    final incomplete = clinic != null && !clinic.letterheadComplete;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr.settings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(tr.appLanguage),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(tr.appLanguageHelp), const SizedBox(height: 8), const LanguagePicker()],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: Text(tr.appearance),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(tr.appearanceHelp), const SizedBox(height: 8), const AppearancePicker()],
            ),
          ),
          ListTile(
            key: const Key('open-clinic'),
            leading: incomplete ? Icon(Icons.error_outline, color: colors.error) : const Icon(Icons.storefront_outlined),
            title: Text(tr.clinicDetails),
            subtitle: Text(
              incomplete ? tr.clinicDetailsMissing : tr.clinicDetailsHelp,
              style: incomplete ? TextStyle(color: colors.error) : null,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/clinic'),
          ),
          ListTile(
            leading: const Icon(Icons.medical_services_outlined),
            title: Text(tr.procedureCatalogue),
            subtitle: Text(tr.pricesChairTimeGstAndRecall),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/procedures'),
          ),
          ListTile(
            key: const Key('open-staff'),
            leading: const Icon(Icons.badge_outlined),
            title: Text(tr.staffAndRoles),
            subtitle: Text(tr.invitePeopleAndChooseWhatThey),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/staff'),
          ),
          ListTile(
            key: const Key('open-chairs'),
            leading: const Icon(Icons.schedule),
            title: Text(tr.chairsAndOpeningHours),
            subtitle: Text(tr.chairsSessionsSlotLengthAndClosed),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/chairs'),
          ),
          ListTile(
            leading: const Icon(Icons.chat_outlined),
            title: Text(tr.whatsappAndSmsMessages),
            subtitle: Text(tr.templatesSmsFallbackRemindersAndWhat),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/messages'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_outlined),
            title: Text(tr.invoiceSeriesAndGstin),
            subtitle: Text(tr.gstRegistrationStateAndInvoiceNumbering),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/billing'),
          ),
          if (me?.role == 'owner')
            ListTile(
              key: const Key('open-audit'),
              leading: const Icon(Icons.policy_outlined),
              title: Text(tr.auditLog),
              subtitle: Text(tr.whoChangedOrOpenedWhatAnd),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/settings/audit'),
            ),
          if (ref.watch(signOutProvider) case final signOut?) ...[
            const Divider(),
            ListTile(
              key: const Key('sign-out'),
              leading: const Icon(Icons.logout),
              title: Text(tr.signOut),
              subtitle: Text(me == null ? tr.removesClinicDataSavedOnThis : tr.nameRemovesClinicData(me.name)),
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
        title: Text(tr.signOutQuestion),
        content: Text(pending == 0 ? tr.patientDataSavedOnThisDevice : tr.unsentChangesWillBeLost(pending)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.staySignedIn)),
          FilledButton(
            key: const Key('confirm-sign-out'),
            onPressed: () => Navigator.pop(context, true),
            child: Text(pending == 0 ? tr.signOut : tr.signOutAndDiscard),
          ),
        ],
      ),
    );
    if (ok == true) await signOut();
  }
}
