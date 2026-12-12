import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../auth/sign_out.dart';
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
          if (ref.watch(twoStepAuthProvider) != null)
            switch (ref.watch(authenticatorsProvider)) {
              AsyncData(value: final mine) => ListTile(
                key: const Key('open-two-step'),
                leading: mine.isEmpty
                    ? Icon(Icons.error_outline, color: colors.error)
                    : const Icon(Icons.verified_user_outlined),
                title: Text(tr.twoStep),
                subtitle: Text(
                  mine.isEmpty ? tr.twoStepOffHelp : tr.twoStepOnHelp,
                  style: mine.isEmpty ? TextStyle(color: colors.error) : null,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/settings/two-step'),
              ),
              // Offline, or still loading: say nothing about whether it is on.
              _ => ListTile(
                key: const Key('open-two-step'),
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(tr.twoStep),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/settings/two-step'),
              ),
            },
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
          if (me?.role == 'owner' || me?.role == 'manager')
            ListTile(
              key: const Key('open-accounts'),
              leading: const Icon(Icons.key_outlined),
              title: Text(tr.accountsTitle),
              subtitle: Text(tr.accountsTileHelp),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/settings/accounts'),
            ),
          ListTile(
            leading: const Icon(Icons.receipt_outlined),
            title: Text(tr.invoiceSeriesAndGstin),
            subtitle: Text(tr.gstRegistrationStateAndInvoiceNumbering),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/settings/billing'),
          ),
          if (me?.role == 'owner' || me?.role == 'manager')
            ListTile(
              key: const Key('open-requests'),
              leading: const Icon(Icons.pending_actions_outlined),
              title: Text(tr.patientRequests),
              subtitle: Text(tr.patientRequestsHelp),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/settings/requests'),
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
              onTap: () => confirmSignOut(context, ref.read(repositoryProvider), signOut),
            ),
          ],
        ],
      ),
    );
  }
}
