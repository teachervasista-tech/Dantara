import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'features/billing/billing_screen.dart';
import 'features/billing/cash_up_screen.dart';
import 'features/billing/invoice_composer.dart';
import 'features/clinical/encounter_screen.dart';
import 'features/patients/patient_screen.dart';
import 'features/patients/patients_screen.dart';
import 'features/patients/register_patient_screen.dart';
import 'features/plans/present_plan_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/schedule/schedule_screen.dart';
import 'features/patients/patient_requests.dart';
import 'features/settings/accounts_screen.dart';
import 'features/settings/audit_log_screen.dart';
import 'features/settings/billing_settings_screen.dart';
import 'features/settings/chairs_hours_screen.dart';
import 'features/settings/clinic_details_screen.dart';
import 'features/settings/message_templates_screen.dart';
import 'features/settings/procedures_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/staff_screen.dart';
import 'features/settings/two_step_screen.dart';
import 'features/shell/adaptive_shell.dart';
import 'features/today/today_screen.dart';
import 'l10n/l10n.dart';

GoRouter buildRouter() => GoRouter(
  initialLocation: '/today',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AdaptiveShell(shell: shell),
      // Same order as the destinations in AdaptiveShell.
      branches: [
        StatefulShellBranch(
          routes: [GoRoute(path: '/today', builder: (_, _) => const TodayScreen())],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/schedule', builder: (_, _) => const ScheduleScreen())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/patients',
              builder: (_, _) => const PatientsScreen(),
              routes: [
                GoRoute(path: 'new', builder: (_, _) => const RegisterPatientScreen()),
                GoRoute(
                  path: ':id',
                  builder: (_, s) => PatientScreen(
                    patientId: s.pathParameters['id']!,
                    tab: PatientTab.values.asNameMap()[s.uri.queryParameters['tab']],
                    request: s.extra,
                  ),
                  routes: [
                    GoRoute(
                      path: 'visits/:eid',
                      builder: (_, s) => EncounterScreen(
                        key: ValueKey(s.pathParameters['eid']),
                        patientId: s.pathParameters['id']!,
                        encounterId: s.pathParameters['eid']!,
                      ),
                    ),
                    GoRoute(
                      path: 'plans/:pid/present/:v',
                      builder: (_, s) => PresentPlanScreen(
                        patientId: s.pathParameters['id']!,
                        planId: s.pathParameters['pid']!,
                        version: int.parse(s.pathParameters['v']!),
                      ),
                    ),
                    GoRoute(
                      path: 'invoice',
                      builder: (_, s) => InvoiceComposerScreen(patientId: s.pathParameters['id']!),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/billing',
              builder: (_, _) => const BillingScreen(),
              routes: [
                GoRoute(path: 'new', builder: (_, _) => const InvoiceComposerScreen()),
                GoRoute(path: 'cash-up', builder: (_, _) => const CashUpScreen()),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/reports', builder: (_, _) => const ReportsScreen())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (_, _) => const SettingsScreen(),
              routes: [
                GoRoute(path: 'procedures', builder: (_, _) => const ProceduresScreen()),
                GoRoute(path: 'billing', builder: (_, _) => const BillingSettingsScreen()),
                GoRoute(path: 'clinic', builder: (_, _) => const ClinicDetailsScreen()),
                GoRoute(path: 'two-step', builder: (_, _) => const TwoStepScreen()),
                GoRoute(path: 'messages', builder: (_, _) => const MessageTemplatesScreen()),
                GoRoute(path: 'audit', builder: (_, _) => const AuditLogScreen()),
                GoRoute(path: 'requests', builder: (_, _) => const PatientRequestsScreen()),
                GoRoute(path: 'accounts', builder: (_, _) => const AccountsScreen()),
                GoRoute(path: 'staff', builder: (_, _) => const StaffScreen()),
                GoRoute(path: 'chairs', builder: (_, _) => const ChairsHoursScreen()),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
  errorBuilder: (_, state) => Scaffold(body: Center(child: Text(tr.pageNotFound('${state.uri}')))),
);
