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
import 'patient_consent.dart';
import 'patient_export.dart';
import 'patient_language.dart';
import 'patient_requests.dart';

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

  bool get isClinical => this == chart || this == visits || this == files;

  /// The tabs this role can read. Until the role is known all are shown; the
  /// database decides what they hold.
  static List<PatientTab> visibleTo(String? role) => [
    for (final t in values)
      if (role == null || !t.isClinical || canReadClinical(role)) t,
  ];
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

class _PatientScreenState extends ConsumerState<PatientScreen> with TickerProviderStateMixin {
  var _visible = PatientTab.values;
  late var _tabs = _controller(widget.tab);

  TabController _controller(PatientTab? tab) =>
      TabController(length: _visible.length, vsync: this, initialIndex: _indexOf(tab));

  /// The place of [tab], or the first one when this role does not have it.
  int _indexOf(PatientTab? tab) => tab == null || !_visible.contains(tab) ? 0 : _visible.indexOf(tab);

  void _showTabsFor(String? role) {
    final visible = PatientTab.visibleTo(role);
    if (visible.length == _visible.length) return;
    final current = _visible[_tabs.index];
    final old = _tabs;
    _visible = visible;
    _tabs = _controller(current);
    old.dispose();
  }

  @override
  void didUpdateWidget(PatientScreen old) {
    super.didUpdateWidget(old);
    final samePatient = old.patientId == widget.patientId;
    if (widget.tab case final tab? when !samePatient || tab != old.tab || widget.request != old.request) {
      _tabs.index = _indexOf(tab);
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
    _showTabsFor(ref.watch(meProvider).value?.role);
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
          if (patient.value case final p?)
            PopupMenuButton<String>(
              key: const Key('patient-more'),
              tooltip: tr.moreActions,
              onSelected: (action) => switch (action) {
                'request' => recordPatientRequest(context, ref, p),
                _ => exportPatientData(context, ref, p),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: const Key('patient-record-request'),
                  value: 'request',
                  child: ListTile(leading: const Icon(Icons.pending_actions_outlined), title: Text(tr.recordARequest)),
                ),
                if (ref.read(meProvider).value?.role == 'owner')
                  PopupMenuItem(
                    key: const Key('patient-export'),
                    value: 'export',
                    child: ListTile(leading: const Icon(Icons.archive_outlined), title: Text(tr.exportPatientData)),
                  ),
              ],
            )
          else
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
                tabs: [for (final t in _visible) Tab(text: t.label)],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    for (final t in _visible)
                      switch (t) {
                        PatientTab.chart => ChartTab(patientId: p.id),
                        PatientTab.visits => VisitsTab(patient: p),
                        PatientTab.plan => PlanTab(patient: p),
                        PatientTab.files => FilesTab(patientId: p.id),
                        PatientTab.billing => PatientBillingTab(patientId: p.id),
                      },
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
              // On one row, so the alerts below stay in view on a phone.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: PatientConsentButton(patient: patient)),
                  const SizedBox(width: 12),
                  PatientLanguageMenu(patient: patient),
                ],
              ),
            ],
          ),
          if (patient.dataConsentWithdrawn) const ConsentWithdrawnBanner(),
          MedicalAlerts(patient.alerts),
        ],
      ),
    );
  }
}
