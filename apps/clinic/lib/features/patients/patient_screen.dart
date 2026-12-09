import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import '../billing/billing_screen.dart';
import '../clinical/files_tab.dart';
import '../clinical/visits_tab.dart';
import 'chart_tab.dart';
import '../plans/plan_tab.dart';

class PatientScreen extends ConsumerWidget {
  const PatientScreen({super.key, required this.patientId});
  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patient = ref.watch(patientProvider(patientId));
    return asyncView(
      patient,
      (p) => DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            title: Text(p.fullName),
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(p.alerts.isEmpty ? 80 : 120),
              child: Column(
                children: [
                  _PatientHeader(patient: p, today: ref.watch(clockProvider)()),
                  TabBar(
                    isScrollable: MediaQuery.sizeOf(context).width < 600,
                    tabAlignment: MediaQuery.sizeOf(context).width < 600 ? TabAlignment.start : null,
                    tabs: const [
                      Tab(text: 'Chart'),
                      Tab(text: 'Visits'),
                      Tab(text: 'Treatment plan'),
                      Tab(text: 'Files'),
                      Tab(text: 'Billing'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          body: TabBarView(
            children: [
              ChartTab(patientId: p.id),
              VisitsTab(patient: p),
              PlanTab(patient: p),
              FilesTab(patientId: p.id),
              PatientBillingTab(patientId: p.id),
            ],
          ),
        ),
      ),
    );
  }
}

class _PatientHeader extends StatelessWidget {
  const _PatientHeader({required this.patient, required this.today});
  final Patient patient;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final age = patient.ageOn(today);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              patient.code,
              if (age != null) '$age y',
              if (patient.gender != null) patient.gender!.name,
              '+91 ${patient.phone}',
              switch (patient) {
                Patient(smsConsent: true) => 'WhatsApp + SMS ✓',
                Patient(whatsappConsent: true) => 'WhatsApp ✓',
                _ => 'No consent to messages',
              },
            ].join(' · '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (patient.alerts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final a in patient.alerts)
                    Chip(
                      avatar: Icon(
                        Icons.warning_amber_rounded,
                        size: 16,
                        color: a.severity == 'high' ? scheme.error : scheme.tertiary,
                      ),
                      label: Text(a.description),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: a.severity == 'high' ? scheme.errorContainer : null,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
