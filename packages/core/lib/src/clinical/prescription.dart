import 'package:meta/meta.dart';

import '../records/records.dart';

@immutable
class PrescriptionItem {
  const PrescriptionItem({
    required this.drug,
    this.dose = '',
    this.frequency = '',
    this.duration = '',
    this.instructions = '',
  });
  final String drug;
  final String dose;
  final String frequency;
  final String duration;
  final String instructions;

  String get summary => [drug, dose, frequency, duration].where((s) => s.isNotEmpty).join(' · ');
}

@immutable
class Prescription {
  const Prescription({
    required this.id,
    required this.patientId,
    required this.date,
    required this.items,
    this.encounterId,
    this.prescriberName,
    this.prescriberRegistration,
    this.notes = '',
  });
  final String id;
  final String patientId;
  final String? encounterId;
  final DateTime date;
  final List<PrescriptionItem> items;
  final String? prescriberName;
  final String? prescriberRegistration;
  final String notes;
}

/// Quick picks for common dental prescriptions (adult doses). The dentist
/// remains responsible for checking dose, age, weight and history.
const drugTemplates = [
  PrescriptionItem(drug: 'Amoxicillin 500 mg', dose: '1 capsule', frequency: 'three times a day', duration: '5 days', instructions: 'after food'),
  PrescriptionItem(drug: 'Amoxicillin + Clavulanic acid 625 mg', dose: '1 tablet', frequency: 'twice a day', duration: '5 days', instructions: 'after food'),
  PrescriptionItem(drug: 'Metronidazole 400 mg', dose: '1 tablet', frequency: 'three times a day', duration: '5 days', instructions: 'after food; no alcohol'),
  PrescriptionItem(drug: 'Azithromycin 500 mg', dose: '1 tablet', frequency: 'once a day', duration: '3 days', instructions: 'one hour before food'),
  PrescriptionItem(drug: 'Clindamycin 300 mg', dose: '1 capsule', frequency: 'three times a day', duration: '5 days', instructions: 'with a full glass of water'),
  PrescriptionItem(drug: 'Ibuprofen 400 mg', dose: '1 tablet', frequency: 'three times a day', duration: '3 days', instructions: 'after food'),
  PrescriptionItem(drug: 'Aceclofenac 100 mg + Paracetamol 325 mg', dose: '1 tablet', frequency: 'twice a day', duration: '3 days', instructions: 'after food'),
  PrescriptionItem(drug: 'Paracetamol 650 mg', dose: '1 tablet', frequency: 'every 6 hours if needed', duration: '3 days', instructions: 'max 4 tablets a day'),
  PrescriptionItem(drug: 'Pantoprazole 40 mg', dose: '1 tablet', frequency: 'once a day', duration: '5 days', instructions: 'before breakfast'),
  PrescriptionItem(drug: 'Chlorhexidine 0.2% mouthwash', dose: '10 ml', frequency: 'twice a day', duration: '7 days', instructions: 'rinse 1 minute, do not swallow; start 24 h after extraction'),
  PrescriptionItem(drug: 'Potassium nitrate 5% toothpaste', dose: 'pea-sized', frequency: 'twice a day', duration: '4 weeks', instructions: 'for sensitivity'),
];

/// Drug-name keywords per allergy or medication class.
const _classes = <String, List<String>>{
  'penicillin': ['penicillin', 'amoxicillin', 'amoxycillin', 'ampicillin', 'clavulan', 'augmentin', 'cloxacillin'],
  'nsaid': ['ibuprofen', 'diclofenac', 'aceclofenac', 'ketorolac', 'naproxen', 'aspirin', 'mefenamic', 'nimesulide'],
  'sulfa': ['sulfa', 'sulpha', 'cotrimoxazole', 'sulfamethoxazole'],
  'macrolide': ['azithromycin', 'erythromycin', 'clarithromycin'],
  'metronidazole': ['metronidazole', 'tinidazole', 'ornidazole'],
  'local anaesthetic': ['lidocaine', 'lignocaine', 'articaine'],
  'anticoagulant': ['warfarin', 'acitrom', 'acenocoumarol', 'clopidogrel', 'apixaban', 'rivaroxaban', 'dabigatran', 'aspirin', 'ecosprin', 'blood thinner'],
};

/// Words patients and staff use for each class in allergy notes.
const _allergyAliases = <String, List<String>>{
  'penicillin': ['penicillin', 'amoxicillin', 'amoxycillin', 'augmentin'],
  'nsaid': ['nsaid', 'ibuprofen', 'diclofenac', 'aspirin', 'painkiller'],
  'sulfa': ['sulfa', 'sulpha'],
  'macrolide': ['azithromycin', 'erythromycin', 'macrolide'],
  'metronidazole': ['metronidazole', 'flagyl'],
  'local anaesthetic': ['lidocaine', 'lignocaine', 'local anaesthetic', 'local anesthetic', 'xylocaine'],
};

Set<String> _classesOfDrug(String drug) {
  final d = drug.toLowerCase();
  return {for (final e in _classes.entries) if (e.value.any(d.contains)) e.key};
}

/// Safety warnings for a prescription against the patient's alerts:
/// allergies to the drug's class, and NSAIDs for patients on blood thinners.
List<String> prescriptionWarnings(List<PrescriptionItem> items, List<MedicalAlert> alerts) {
  final warnings = <String>[];
  final allergies = alerts.where((a) => a.kind == 'allergy').map((a) => a.description.toLowerCase()).toList();
  final medsAndConditions = alerts.where((a) => a.kind != 'allergy').map((a) => a.description.toLowerCase()).toList();
  final onAnticoagulant = medsAndConditions.any((m) => _classes['anticoagulant']!.any(m.contains));

  for (final item in items) {
    final classes = _classesOfDrug(item.drug);
    for (final allergy in allergies) {
      for (final c in classes) {
        if ((_allergyAliases[c] ?? const []).any(allergy.contains)) {
          warnings.add('${item.drug}: patient is allergic to "$allergy" ($c group).');
        }
      }
    }
    if (onAnticoagulant && classes.contains('nsaid')) {
      warnings.add('${item.drug}: patient takes a blood thinner; NSAIDs raise bleeding risk. Prefer paracetamol.');
    }
  }
  return warnings;
}
