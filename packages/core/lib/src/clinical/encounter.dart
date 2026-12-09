import 'package:meta/meta.dart';

/// A clinical visit note. Drafts can be edited; once signed by a dentist the
/// note is locked and corrections are added as addenda (medico-legal record).
@immutable
class Encounter {
  const Encounter({
    required this.id,
    required this.patientId,
    required this.date,
    this.appointmentId,
    this.dentistId,
    this.dentistName,
    this.chiefComplaint = '',
    this.diagnosis = '',
    this.notes = '',
    this.treatmentDone = '',
    this.materialsUsed = '',
    this.nextVisitPlan = '',
    this.bloodPressure,
    this.signedAt,
    this.addenda = const [],
  });

  final String id;
  final String patientId;
  final DateTime date;
  final String? appointmentId;
  final String? dentistId;
  final String? dentistName;
  final String chiefComplaint;
  final String diagnosis;
  final String notes;
  final String treatmentDone;
  final String materialsUsed;
  final String nextVisitPlan;

  /// e.g. "130/85". Recorded before surgical procedures.
  final String? bloodPressure;
  final DateTime? signedAt;
  final List<Addendum> addenda;

  bool get isSigned => signedAt != null;

  /// Reasons the note cannot be signed yet; empty when it can.
  List<String> signingProblems() => [
        if (dentistId == null) 'Choose the treating dentist.',
        if (chiefComplaint.trim().isEmpty && diagnosis.trim().isEmpty) 'Enter a chief complaint or a diagnosis.',
        if (bloodPressure != null && bloodPressure!.isNotEmpty && parseBloodPressure(bloodPressure!) == null)
          'Blood pressure must look like 120/80.',
      ];

  Encounter sign(DateTime at) {
    if (isSigned) throw StateError('This visit note is already signed.');
    final problems = signingProblems();
    if (problems.isNotEmpty) throw StateError(problems.join(' '));
    return copyWith(signedAt: at);
  }

  Encounter copyWith({
    String? chiefComplaint,
    String? diagnosis,
    String? notes,
    String? treatmentDone,
    String? materialsUsed,
    String? nextVisitPlan,
    String? bloodPressure,
    String? dentistId,
    String? dentistName,
    DateTime? signedAt,
    List<Addendum>? addenda,
  }) {
    final editingContent = chiefComplaint != null ||
        diagnosis != null ||
        notes != null ||
        treatmentDone != null ||
        materialsUsed != null ||
        nextVisitPlan != null ||
        bloodPressure != null ||
        dentistId != null;
    if (isSigned && editingContent) throw StateError('A signed visit note cannot be edited. Add an addendum.');
    return Encounter(
      id: id,
      patientId: patientId,
      date: date,
      appointmentId: appointmentId,
      dentistId: dentistId ?? this.dentistId,
      dentistName: dentistName ?? this.dentistName,
      chiefComplaint: chiefComplaint ?? this.chiefComplaint,
      diagnosis: diagnosis ?? this.diagnosis,
      notes: notes ?? this.notes,
      treatmentDone: treatmentDone ?? this.treatmentDone,
      materialsUsed: materialsUsed ?? this.materialsUsed,
      nextVisitPlan: nextVisitPlan ?? this.nextVisitPlan,
      bloodPressure: bloodPressure ?? this.bloodPressure,
      signedAt: signedAt ?? this.signedAt,
      addenda: addenda ?? this.addenda,
    );
  }
}

@immutable
class Addendum {
  const Addendum({required this.text, required this.at, this.authorName});
  final String text;
  final DateTime at;
  final String? authorName;
}

/// Parses "120/80" into systolic/diastolic; null if implausible.
({int systolic, int diastolic})? parseBloodPressure(String input) {
  final m = RegExp(r'^\s*(\d{2,3})\s*/\s*(\d{2,3})\s*$').firstMatch(input);
  if (m == null) return null;
  final s = int.parse(m[1]!), d = int.parse(m[2]!);
  if (s < 60 || s > 260 || d < 30 || d > 160 || d >= s) return null;
  return (systolic: s, diastolic: d);
}

/// Hypertension flag for surgical caution (ACC/AHA stage 2 or worse, or crisis).
String? bloodPressureWarning(String input) {
  final bp = parseBloodPressure(input);
  if (bp == null) return null;
  if (bp.systolic >= 180 || bp.diastolic >= 110) {
    return 'BP ${bp.systolic}/${bp.diastolic} is very high: defer elective treatment and refer.';
  }
  if (bp.systolic >= 140 || bp.diastolic >= 90) {
    return 'BP ${bp.systolic}/${bp.diastolic} is high: limit adrenaline in local anaesthetic and monitor.';
  }
  return null;
}

/// Common dental diagnoses offered as quick picks.
const commonDiagnoses = [
  'Dental caries',
  'Irreversible pulpitis',
  'Reversible pulpitis',
  'Periapical abscess',
  'Chronic generalised gingivitis',
  'Chronic periodontitis',
  'Fractured tooth',
  'Impacted third molar',
  'Missing teeth',
  'Dentinal hypersensitivity',
  'Malocclusion',
];
