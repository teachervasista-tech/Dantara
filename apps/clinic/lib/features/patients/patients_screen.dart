import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import '../common/page.dart';
import 'patient_screen.dart';

class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});
  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(patientSearchProvider(_query));
    final today = ref.watch(clockProvider)();
    return PageScaffold(
      title: 'Patients',
      primary: PageAction(
        onPressed: () => context.go('/patients/new'),
        icon: Icons.person_add_alt_1,
        label: 'Register',
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              key: const Key('patient-search'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search by name, phone or patient ID',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: asyncView(
              results,
              (patients) => patients.isEmpty
                  ? EmptyState(
                      icon: Icons.person_search_outlined,
                      title: 'No patients found.',
                      message: _query.trim().isEmpty
                          ? 'Register your first patient to get started.'
                          : 'Check the spelling or the last digits of the mobile number, or register them as new.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      itemCount: patients.length,
                      itemBuilder: (_, i) => _PatientTile(patient: patients[i], today: today),
                    ),
              onRetry: () => ref.invalidate(patientSearchProvider(_query)),
            ),
          ),
        ],
      ),
    );
  }
}

class _PatientTile extends StatelessWidget {
  const _PatientTile({required this.patient, required this.today});
  final Patient patient;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final age = patient.ageOn(today);
    final danger = DantaraStatusColors.of(context)[StatusTone.danger];
    final high = patient.alerts.where((a) => a.severity == 'high').map((a) => a.description).join(', ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: PersonAvatar(patient.fullName),
        title: Text(patient.fullName, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text([patient.code, patient.phone, if (age != null) '$age y'].join(' · ')),
            if (patient.hasHighAlerts)
              Row(
                children: [
                  Icon(Icons.warning_amber_rounded, size: 16, color: danger.foreground),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(high, style: TextStyle(color: danger.foreground)),
                  ),
                ],
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openPatient(context, patient.id),
      ),
    );
  }
}
