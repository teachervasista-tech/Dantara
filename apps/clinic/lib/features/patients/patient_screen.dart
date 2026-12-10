import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../billing/billing_screen.dart';
import '../clinical/files_tab.dart';
import '../clinical/visits_tab.dart';
import '../common/formatting.dart';
import '../plans/plan_tab.dart';
import '../schedule/booking_sheet.dart';
import 'chart_tab.dart';
import 'medical_alerts.dart';
import 'patient_language.dart';

enum PatientTab {
  chart,
  visits,
  plan,
  files,
  billing;

  String get label => switch (this) {
    chart => tr.chart,
    visits => tr.visits,
    plan => tr.treatmentPlan,
    files => tr.files,
    billing => tr.billing,
  };
}

/// Opens a patient's record, on [tab] when given.
void openPatient(BuildContext context, String id, {PatientTab? tab}) => context.go(
  tab == null ? '/patients/$id' : '/patients/$id?tab=${tab.name}',
  // Makes each request distinct, so asking for the same tab again works
  // after staff have moved to another one.
  extra: tab == null ? null : DateTime.now().microsecondsSinceEpoch,
);

class PatientScreen extends ConsumerStatefulWidget {
  const PatientScreen({super.key, required this.patientId, this.tab, this.request});
  final String patientId;

  /// The tab asked for in the address (`?tab=billing`), if any.
  final PatientTab? tab;

  /// Changes with every [openPatient] call that names a tab.
  final Object? request;

  @override
  ConsumerState<PatientScreen> createState() => _PatientScreenState();
}

class _PatientScreenState extends ConsumerState<PatientScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: PatientTab.values.length, vsync: this, initialIndex: widget.tab?.index ?? 0);

  @override
  void didUpdateWidget(PatientScreen old) {
    super.didUpdateWidget(old);
    final samePatient = old.patientId == widget.patientId;
    if (widget.tab case final tab? when !samePatient || tab != old.tab || widget.request != old.request) {
      _tabs.index = tab.index;
    } else if (!samePatient) {
      _tabs.index = 0;
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(patientProvider(widget.patientId));
    final compact = ScreenSize.of(context) == ScreenSize.compact;
    return Scaffold(
      appBar: AppBar(
        title: Text(patient.value?.fullName ?? ''),
        actions: [
          if (patient.value case final p?)
            compact
                ? IconButton(
                    key: const Key('patient-book'),
                    tooltip: tr.bookVisit,
                    onPressed: () => showBookingSheet(context, patient: p),
                    icon: const Icon(Icons.event_outlined),
                  )
                : OutlinedButton.icon(
                    key: const Key('patient-book'),
                    onPressed: () => showBookingSheet(context, patient: p),
                    icon: const Icon(Icons.event_outlined),
                    label: Text(tr.bookVisit),
                  ),
          const SizedBox(width: 12),
        ],
      ),
      body: asyncView(
        patient,
        (p) => LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              // Grows with the patient's alerts; scrolls only if they would
              // take more than half the screen.
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight / 2),
                child: SingleChildScrollView(
                  child: _PatientHeader(patient: p, today: ref.watch(clockProvider)()),
                ),
              ),
              TabBar(
                controller: _tabs,
                isScrollable: compact,
                tabAlignment: compact ? TabAlignment.start : null,
                tabs: [for (final t in PatientTab.values) Tab(text: t.label)],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    ChartTab(patientId: p.id),
                    VisitsTab(patient: p),
                    PlanTab(patient: p),
                    FilesTab(patientId: p.id),
                    PatientBillingTab(patientId: p.id),
                  ],
                ),
              ),
            ],
          ),
        ),
        onRetry: () => ref.invalidate(patientProvider(widget.patientId)),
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
    final age = patient.ageOn(today);
    final text = Theme.of(context).textTheme;
    final consent = patient.smsConsent || patient.whatsappConsent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                [
                  patient.code,
                  if (age != null) tr.ageYears(age),
                  if (patient.gender != null) genderLabel(patient.gender!),
                  '+91 ${patient.phone}',
                ].join(' · '),
                style: text.bodySmall,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    consent ? Icons.mark_chat_read_outlined : Icons.speaker_notes_off_outlined,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(switch (patient) {
                    Patient(smsConsent: true) => tr.agreedToWhatsappSms,
                    Patient(whatsappConsent: true) => tr.agreedToWhatsapp,
                    _ => tr.noConsentToMessages,
                  }, style: text.bodySmall),
                ],
              ),
              PatientLanguageMenu(patient: patient),
            ],
          ),
          MedicalAlerts(patient.alerts),
        ],
      ),
    );
  }
}
