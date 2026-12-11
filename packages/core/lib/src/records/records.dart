import 'package:meta/meta.dart';

import '../billing/gst.dart';
import '../common/money.dart';
import '../scheduling/appointments.dart';
import 'languages.dart';

enum Gender { female, male, other, undisclosed }

@immutable
class MedicalAlert {
  const MedicalAlert({required this.kind, required this.description, this.severity = 'medium'});
  final String kind; // condition | allergy | medication
  final String description;
  final String severity;
}

@immutable
class Patient {
  const Patient({
    required this.id,
    required this.code,
    required this.fullName,
    required this.phone,
    this.gender,
    this.dateOfBirth,
    this.ageAtRegistration,
    this.registeredOn,
    this.email,
    this.stateCode,
    this.alerts = const [],
    this.whatsappConsent = false,
    this.smsConsent = false,
    this.dataConsentWithdrawn = false,
    this.language = 'en',
  });

  final String id;
  final String code;
  final String fullName;
  final String phone;
  final Gender? gender;
  final DateTime? dateOfBirth;
  final int? ageAtRegistration;
  final DateTime? registeredOn;
  final String? email;
  final String? stateCode;
  final List<MedicalAlert> alerts;
  final bool whatsappConsent;

  /// The patient's messaging consent also covers SMS (wording v2 on), so a
  /// message WhatsApp cannot deliver goes by SMS instead.
  final bool smsConsent;

  /// The patient took back their consent to the clinic using their details.
  final bool dataConsentWithdrawn;

  /// Language for messages and patient pages: a key of [patientLanguages].
  final String language;

  Patient copyWith({bool? whatsappConsent, bool? smsConsent, bool? dataConsentWithdrawn, String? language}) => Patient(
        id: id,
        code: code,
        fullName: fullName,
        phone: phone,
        gender: gender,
        dateOfBirth: dateOfBirth,
        ageAtRegistration: ageAtRegistration,
        registeredOn: registeredOn,
        email: email,
        stateCode: stateCode,
        alerts: alerts,
        whatsappConsent: whatsappConsent ?? this.whatsappConsent,
        smsConsent: smsConsent ?? this.smsConsent,
        dataConsentWithdrawn: dataConsentWithdrawn ?? this.dataConsentWithdrawn,
        language: language ?? this.language,
      );

  /// Age today, from DOB if known, otherwise estimated from age at registration.
  int? ageOn(DateTime today) {
    if (dateOfBirth != null) {
      final dob = dateOfBirth!;
      var age = today.year - dob.year;
      if (today.month < dob.month || (today.month == dob.month && today.day < dob.day)) age--;
      return age;
    }
    if (ageAtRegistration != null && registeredOn != null) {
      return ageAtRegistration! + (today.difference(registeredOn!).inDays ~/ 365);
    }
    return ageAtRegistration;
  }

  bool get hasHighAlerts => alerts.any((a) => a.severity == 'high');
}

@immutable
class Procedure {
  const Procedure({
    required this.id,
    required this.code,
    required this.name,
    required this.price,
    this.category = 'general',
    this.minutes = 30,
    this.tax = const TaxProfile.exempt(),
    this.followUpDays,
    this.toothLevel = true,
    this.aftercare = '',
    this.translations = const {},
  });

  final String id;
  final String code;
  final String name;
  final String category;
  final Money price;
  final int minutes;
  final TaxProfile tax;
  final int? followUpDays;
  final bool toothLevel;

  /// Care instructions for the patient after this procedure, one per line.
  /// Shown on the patient documents page; empty when there are none.
  final String aftercare;

  /// Name and after-care in other languages, by language code.
  final Map<String, ProcedureTranslation> translations;

  /// Lines of [aftercare] with blanks dropped.
  List<String> get aftercareSteps => aftercareLines(aftercare);

  /// Pass [clearFollowUp] to remove the follow-up interval.
  Procedure copyWith({
    String? name,
    String? category,
    Money? price,
    int? minutes,
    TaxProfile? tax,
    int? followUpDays,
    bool clearFollowUp = false,
    bool? toothLevel,
    String? aftercare,
    Map<String, ProcedureTranslation>? translations,
  }) =>
      Procedure(
        id: id,
        code: code,
        name: name ?? this.name,
        category: category ?? this.category,
        price: price ?? this.price,
        minutes: minutes ?? this.minutes,
        tax: tax ?? this.tax,
        followUpDays: clearFollowUp ? null : (followUpDays ?? this.followUpDays),
        toothLevel: toothLevel ?? this.toothLevel,
        aftercare: aftercare ?? this.aftercare,
        translations: translations ?? this.translations,
      );

  @override
  bool operator ==(Object other) => other is Procedure && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class Chair {
  const Chair({required this.id, required this.name, this.active = true});
  final String id;
  final String name;

  /// Retired chairs keep their history but take no new bookings.
  final bool active;

  Chair copyWith({String? name, bool? active}) => Chair(id: id, name: name ?? this.name, active: active ?? this.active);
  @override
  bool operator ==(Object other) => other is Chair && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class StaffMember {
  const StaffMember({
    required this.id,
    required this.name,
    required this.role,
    this.registrationNumber,
    this.active = true,
  });
  final String id;
  final String name;
  final String role; // owner | dentist | assistant | front_desk | manager | accountant

  /// Dental Council registration number, printed on prescriptions.
  final String? registrationNumber;

  /// Switched-off staff can no longer sign in to the clinic; their records stay.
  final bool active;

  StaffMember copyWith({String? name, String? role, String? registrationNumber, bool? active}) => StaffMember(
        id: id,
        name: name ?? this.name,
        role: role ?? this.role,
        registrationNumber: registrationNumber ?? this.registrationNumber,
        active: active ?? this.active,
      );
  @override
  bool operator ==(Object other) => other is StaffMember && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

@immutable
class Appointment {
  const Appointment({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.startsAt,
    required this.endsAt,
    this.status = AppointmentStatus.booked,
    this.chairId,
    this.chairName,
    this.dentistId,
    this.dentistName,
    this.procedureId,
    this.procedureName,
    this.source = AppointmentSource.staff,
    this.notes,
  });

  final String id;
  final String patientId;
  final String patientName;
  final DateTime startsAt;
  final DateTime endsAt;
  final AppointmentStatus status;
  final String? chairId;
  final String? chairName;
  final String? dentistId;
  final String? dentistName;
  final String? procedureId;
  final String? procedureName;
  final AppointmentSource source;
  final String? notes;

  Duration get duration => endsAt.difference(startsAt);

  /// Moves through the status machine; throws [StateError] on an illegal move.
  Appointment withStatus(AppointmentStatus next) => copyWith(status: transition(status, next));

  /// Same length, new start (and optionally a new chair).
  Appointment movedTo(DateTime start, {Chair? chair}) => copyWith(
        startsAt: start,
        endsAt: start.add(duration),
        chairId: chair?.id ?? chairId,
        chairName: chair?.name ?? chairName,
      );

  Appointment copyWith({
    DateTime? startsAt,
    DateTime? endsAt,
    AppointmentStatus? status,
    String? chairId,
    String? chairName,
    String? dentistId,
    String? dentistName,
    String? notes,
  }) =>
      Appointment(
        id: id,
        patientId: patientId,
        patientName: patientName,
        startsAt: startsAt ?? this.startsAt,
        endsAt: endsAt ?? this.endsAt,
        status: status ?? this.status,
        chairId: chairId ?? this.chairId,
        chairName: chairName ?? this.chairName,
        dentistId: dentistId ?? this.dentistId,
        dentistName: dentistName ?? this.dentistName,
        procedureId: procedureId,
        procedureName: procedureName,
        source: source,
        notes: notes ?? this.notes,
      );
}

enum RecallStatus { due, messaged, booked, done, dismissed }

@immutable
class Recall {
  const Recall({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.reason,
    required this.dueDate,
    this.status = RecallStatus.due,
    this.patientPhone,
  });
  final String id;
  final String patientId;
  final String patientName;
  final String? patientPhone;
  final String reason;
  final DateTime dueDate;
  final RecallStatus status;

  bool get isOpen => status == RecallStatus.due || status == RecallStatus.messaged;

  Recall withStatus(RecallStatus s) => Recall(
        id: id,
        patientId: patientId,
        patientName: patientName,
        patientPhone: patientPhone,
        reason: reason,
        dueDate: dueDate,
        status: s,
      );
}

@immutable
class WaitlistEntry {
  const WaitlistEntry({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.createdAt,
    this.note,
    this.procedureName,
    this.resolvedAt,
  });
  final String id;
  final String patientId;
  final String patientName;
  final String? procedureName;
  final String? note;
  final DateTime createdAt;
  final DateTime? resolvedAt;
}

/// Letterhead details for prescriptions and invoices, and the branch's GST setup.
@immutable
class ClinicProfile {
  const ClinicProfile({
    required this.clinicName,
    required this.branchName,
    this.address = '',
    this.phone = '',
    this.gstin,
    this.stateCode = '29',
    this.invoicePrefix = 'INV',
  });
  final String clinicName;
  final String branchName;
  final String address;
  final String phone;
  final String? gstin;

  /// Two-digit GST state code of the branch (its place of business).
  final String stateCode;

  /// 1–4 letters or digits that start every invoice number, e.g. KRM/26-27/00042.
  final String invoicePrefix;

  bool get gstRegistered => gstin != null && gstin!.isNotEmpty;

  ClinicProfile withBilling({String? gstin, required String stateCode, required String invoicePrefix}) => ClinicProfile(
        clinicName: clinicName,
        branchName: branchName,
        address: address,
        phone: phone,
        gstin: (gstin == null || gstin.trim().isEmpty) ? null : gstin.trim().toUpperCase(),
        stateCode: stateCode,
        invoicePrefix: invoicePrefix.trim().toUpperCase(),
      );

  ClinicProfile withDetails({required String clinicName, required String branchName, required String address, required String phone}) =>
      ClinicProfile(
        clinicName: clinicName.trim(),
        branchName: branchName.trim(),
        // One line: that is how it prints.
        address: address.trim().replaceAll(RegExp(r'\s*\n\s*'), ', ').replaceAll(RegExp(r',(\s*,)+'), ','),
        phone: phone.trim(),
        gstin: gstin,
        stateCode: stateCode,
        invoicePrefix: invoicePrefix,
      );

  /// Bills must show where the clinic is and how to reach it.
  bool get letterheadComplete => address.isNotEmpty && phone.isNotEmpty;
}

/// Why [updated] cannot be saved as the clinic's letterhead by [actorRole], or
/// null. The database checks the roles and lengths again.
String? clinicDetailsProblem({required ClinicProfile current, required ClinicProfile updated, required String? actorRole}) {
  if (actorRole != 'owner' && actorRole != 'manager') return "Only an owner or a manager can change the clinic's details.";
  if (updated.clinicName != current.clinicName && actorRole != 'owner') return "Only an owner can change the clinic's name.";
  final texts = [updated.clinicName, updated.branchName, updated.address];
  if (texts.any((t) => t.isEmpty)) return "Enter the clinic's name, branch, address and phone number.";
  if (texts.any(hasIndianScript)) return 'Use English letters: bills and prescriptions cannot print other scripts.';
  if (updated.clinicName.length > 100 || updated.branchName.length > 60 || updated.address.length > 200) {
    return 'These details are too long to print on a bill.';
  }
  // Patients tap this number to call, so it has to be one complete number.
  final digits = updated.phone.replaceAll(RegExp(r'\D'), '').length;
  if (!RegExp(r'^\+?[\d\s()-]+$').hasMatch(updated.phone) || digits < 10 || digits > 13 || updated.phone.length > 20) {
    return 'Enter one phone number, with the area code for a landline.';
  }
  return null;
}

/// Checks the branch's GST settings; returns a message or null.
String? billingSettingsProblem({String? gstin, required String stateCode, required String invoicePrefix}) {
  final prefix = invoicePrefix.trim();
  if (!RegExp(r'^[A-Za-z0-9]{1,4}$').hasMatch(prefix)) return 'Invoice prefix must be 1–4 letters or digits';
  final g = gstin?.trim().toUpperCase() ?? '';
  if (g.isEmpty) return null;
  if (!isValidGstin(g)) return 'This GSTIN is not valid. Check it against the registration certificate.';
  if (gstinStateCode(g) != stateCode) return 'The GSTIN is registered in state ${gstinStateCode(g)}, not $stateCode';
  return null;
}

/// Splits after-care text into its instructions, one per non-blank line.
List<String> aftercareLines(String text) =>
    [for (final l in text.split('\n')) if (l.trim().isNotEmpty) l.trim()];
