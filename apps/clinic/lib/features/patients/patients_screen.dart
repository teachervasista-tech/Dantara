import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Patients')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/patients/new'),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Register'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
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
                  ? const Center(child: Text('No patients found.'))
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: patients.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) => _PatientTile(patient: patients[i], today: today),
                    ),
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
    return ListTile(
      leading: CircleAvatar(child: Text(patient.fullName.characters.first)),
      title: Text(patient.fullName),
      subtitle: Text([patient.code, patient.phone, if (age != null) '$age y'].join(' · ')),
      trailing: patient.hasHighAlerts
          ? Tooltip(
              message: patient.alerts.where((a) => a.severity == 'high').map((a) => a.description).join(', '),
              child: Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error),
            )
          : null,
      onTap: () => context.go('/patients/${patient.id}'),
    );
  }
}
