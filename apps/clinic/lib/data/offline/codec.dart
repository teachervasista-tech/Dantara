import 'package:dantara_core/dantara_core.dart';

/// JSON for the records kept on the device while offline.

String? _date(DateTime? d) => d?.toIso8601String();
DateTime? _parse(Object? s) => s == null ? null : DateTime.parse(s as String);

Map<String, Object?> appointmentToJson(Appointment a) => {
  'id': a.id,
  'patientId': a.patientId,
  'patientName': a.patientName,
  'startsAt': _date(a.startsAt),
  'endsAt': _date(a.endsAt),
  'status': a.status.name,
  'chairId': a.chairId,
  'chairName': a.chairName,
  'dentistId': a.dentistId,
  'dentistName': a.dentistName,
  'procedureId': a.procedureId,
  'procedureName': a.procedureName,
  'source': a.source.name,
  'notes': a.notes,
};

Appointment appointmentFromJson(Map<String, Object?> j) => Appointment(
  id: j['id'] as String,
  patientId: j['patientId'] as String,
  patientName: j['patientName'] as String,
  startsAt: _parse(j['startsAt'])!,
  endsAt: _parse(j['endsAt'])!,
  status: AppointmentStatus.values.byName(j['status'] as String),
  chairId: j['chairId'] as String?,
  chairName: j['chairName'] as String?,
  dentistId: j['dentistId'] as String?,
  dentistName: j['dentistName'] as String?,
  procedureId: j['procedureId'] as String?,
  procedureName: j['procedureName'] as String?,
  source: AppointmentSource.values.byName(j['source'] as String),
  notes: j['notes'] as String?,
);

Map<String, Object?> patientToJson(Patient p) => {
  'id': p.id,
  'code': p.code,
  'fullName': p.fullName,
  'phone': p.phone,
  'gender': p.gender?.name,
  'dateOfBirth': _date(p.dateOfBirth),
  'ageAtRegistration': p.ageAtRegistration,
  'registeredOn': _date(p.registeredOn),
  'email': p.email,
  'stateCode': p.stateCode,
  'alerts': [
    for (final a in p.alerts) {'kind': a.kind, 'description': a.description, 'severity': a.severity},
  ],
  'whatsappConsent': p.whatsappConsent,
  'smsConsent': p.smsConsent,
  'dataConsentWithdrawn': p.dataConsentWithdrawn,
  'language': p.language,
};

Patient patientFromJson(Map<String, Object?> j) => Patient(
  id: j['id'] as String,
  code: j['code'] as String,
  fullName: j['fullName'] as String,
  phone: j['phone'] as String,
  gender: j['gender'] == null ? null : Gender.values.byName(j['gender'] as String),
  dateOfBirth: _parse(j['dateOfBirth']),
  ageAtRegistration: j['ageAtRegistration'] as int?,
  registeredOn: _parse(j['registeredOn']),
  email: j['email'] as String?,
  stateCode: j['stateCode'] as String?,
  alerts: [
    for (final a in (j['alerts'] as List? ?? const []).cast<Map<String, Object?>>())
      MedicalAlert(
        kind: a['kind'] as String,
        description: a['description'] as String,
        severity: a['severity'] as String? ?? 'medium',
      ),
  ],
  whatsappConsent: j['whatsappConsent'] as bool? ?? false,
  smsConsent: j['smsConsent'] as bool? ?? false,
  dataConsentWithdrawn: j['dataConsentWithdrawn'] as bool? ?? false,
  language: patientLanguageOr(j['language'] as String?),
);

Map<String, Object?> encounterToJson(Encounter e) => {
  'id': e.id,
  'patientId': e.patientId,
  'date': _date(e.date),
  'appointmentId': e.appointmentId,
  'dentistId': e.dentistId,
  'dentistName': e.dentistName,
  'chiefComplaint': e.chiefComplaint,
  'diagnosis': e.diagnosis,
  'notes': e.notes,
  'treatmentDone': e.treatmentDone,
  'materialsUsed': e.materialsUsed,
  'nextVisitPlan': e.nextVisitPlan,
  'bloodPressure': e.bloodPressure,
  'signedAt': _date(e.signedAt),
  'addenda': [
    for (final a in e.addenda) {'text': a.text, 'at': _date(a.at), 'authorName': a.authorName},
  ],
};

Encounter encounterFromJson(Map<String, Object?> j) => Encounter(
  id: j['id'] as String,
  patientId: j['patientId'] as String,
  date: _parse(j['date'])!,
  appointmentId: j['appointmentId'] as String?,
  dentistId: j['dentistId'] as String?,
  dentistName: j['dentistName'] as String?,
  chiefComplaint: j['chiefComplaint'] as String? ?? '',
  diagnosis: j['diagnosis'] as String? ?? '',
  notes: j['notes'] as String? ?? '',
  treatmentDone: j['treatmentDone'] as String? ?? '',
  materialsUsed: j['materialsUsed'] as String? ?? '',
  nextVisitPlan: j['nextVisitPlan'] as String? ?? '',
  bloodPressure: j['bloodPressure'] as String?,
  signedAt: _parse(j['signedAt']),
  addenda: [
    for (final a in (j['addenda'] as List? ?? const []).cast<Map<String, Object?>>())
      Addendum(text: a['text'] as String, at: _parse(a['at'])!, authorName: a['authorName'] as String?),
  ],
);
