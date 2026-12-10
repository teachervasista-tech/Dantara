import 'package:meta/meta.dart';

import '../common/money.dart';
import '../plans/plan_decision.dart';
import '../records/languages.dart';
import '../plans/treatment_plan.dart';
import '../scheduling/appointments.dart';
import 'link_documents.dart';

/// What a patient link (`/p/<token>`) opens.
enum LinkPurpose { appointment, plan, payment, documents }

/// The page behind a patient link, as returned by the `patient-link` edge
/// function. Clinical content (plans) is withheld until the patient enters the
/// one-time code sent to their phone.
@immutable
class PatientLinkView {
  const PatientLinkView({
    required this.purpose,
    required this.clinicName,
    required this.patientFirstName,
    this.clinicPhone = '',
    this.otpRequired = false,
    this.otpPhone,
    this.appointment,
    this.plan,
    this.payment,
    this.documents,
    this.language = 'en',
    this.names = const {},
  });

  factory PatientLinkView.fromJson(Map<String, Object?> j) {
    final clinic = (j['clinic']! as Map).cast<String, Object?>();
    final appt = (j['appointment'] as Map?)?.cast<String, Object?>();
    final plan = (j['plan'] as Map?)?.cast<String, Object?>();
    final pay = (j['payment'] as Map?)?.cast<String, Object?>();
    final docs = (j['documents'] as Map?)?.cast<String, Object?>();
    return PatientLinkView(
      purpose: LinkPurpose.values.byName(j['purpose']! as String),
      clinicName: clinic['name']! as String,
      clinicPhone: clinic['phone'] as String? ?? '',
      patientFirstName: j['patient_first_name'] as String? ?? '',
      otpRequired: j['otp_required'] as bool? ?? false,
      otpPhone: j['otp_phone'] as String?,
      appointment: appt == null ? null : LinkAppointment.fromJson(appt),
      plan: plan == null ? null : LinkPlan.fromJson(plan),
      payment: pay == null ? null : LinkPayment.fromJson(pay),
      documents: docs == null ? null : LinkDocuments.fromJson(docs),
      language: patientLanguageOr(j['language'] as String?),
      names: {
        for (final MapEntry(:key, :value) in (j['names'] as Map? ?? const {}).entries)
          key as String: (value as Map).cast<String, String>(),
      },
    );
  }

  final LinkPurpose purpose;
  final String clinicName;
  final String clinicPhone;
  final String patientFirstName;
  final bool otpRequired;

  /// Masked number the code was sent to, e.g. ******3210.
  final String? otpPhone;
  final LinkAppointment? appointment;
  final LinkPlan? plan;
  final LinkPayment? payment;
  final LinkDocuments? documents;

  /// The patient's own language, which the page opens in.
  final String language;

  /// Treatment names in other languages: language, then English name.
  final Map<String, Map<String, String>> names;

  /// [name] in [language], or null when there is no checked translation.
  String? nameIn(String language, String name) => names[language]?[name];
}

@immutable
class LinkAppointment {
  const LinkAppointment({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    this.dentistName,
    this.procedureName,
    this.rescheduleRequested = false,
  });

  factory LinkAppointment.fromJson(Map<String, Object?> j) => LinkAppointment(
        id: j['id']! as String,
        startsAt: DateTime.parse(j['starts_at']! as String).toLocal(),
        endsAt: DateTime.parse(j['ends_at']! as String).toLocal(),
        status: appointmentStatusFromDb(j['status']! as String),
        dentistName: j['dentist'] as String?,
        procedureName: j['procedure'] as String?,
        rescheduleRequested: j['reschedule_requested'] as bool? ?? false,
      );

  final String id;
  final DateTime startsAt;
  final DateTime endsAt;
  final AppointmentStatus status;
  final String? dentistName;
  final String? procedureName;
  final bool rescheduleRequested;

  /// The patient may confirm or cancel only before the visit starts.
  bool canAct(DateTime now) =>
      startsAt.isAfter(now) && (status == AppointmentStatus.booked || status == AppointmentStatus.confirmed);
}

@immutable
class LinkPlan {
  const LinkPlan({required this.version, required this.status, this.consentVersion = 'v1', this.consentText = '', this.consentTranslations = const {}});

  factory LinkPlan.fromJson(Map<String, Object?> j) {
    final version = j['version']! as int;
    final consent = (j['consent'] as Map?)?.cast<String, Object?>();
    return LinkPlan(
      version: PlanVersion.fromJson((j['snapshot']! as Map).cast<String, Object?>(), version: version),
      status: planStatusFromDb(j['status']! as String),
      consentVersion: consent?['version'] as String? ?? 'v1',
      consentText: consent?['text'] as String? ?? '',
      consentTranslations: {
        for (final MapEntry(:key, :value) in (consent?['translations'] as Map? ?? const {}).entries)
          key as String: (version: (value as Map)['version'] as String, text: value['text'] as String),
      },
    );
  }

  /// The consent wording the patient agrees to when approving.
  final String consentVersion;
  final String consentText;

  /// Approved wording in other languages, by language code.
  final Map<String, ({String version, String text})> consentTranslations;

  /// The wording shown to someone reading in [language]: English unless an
  /// approved translation exists.
  ({String version, String text}) consentIn(String language) =>
      consentTranslations[language] ?? (version: consentVersion, text: consentText);

  /// The exact version the patient is deciding on.
  final PlanVersion version;
  final PlanStatus status;

  /// Still waiting for the patient's decision on this version.
  bool get awaitingDecision => status == PlanStatus.presented;
}

@immutable
class LinkInvoice {
  const LinkInvoice({required this.number, required this.date, required this.total, required this.outstanding});
  factory LinkInvoice.fromJson(Map<String, Object?> j) => LinkInvoice(
        number: j['number']! as String,
        date: DateTime.parse(j['date']! as String),
        total: Money(j['total_paise']! as int),
        outstanding: Money(j['outstanding_paise']! as int),
      );
  final String number;
  final DateTime date;
  final Money total;
  final Money outstanding;
}

@immutable
class LinkPayment {
  const LinkPayment({required this.amountDue, required this.invoices});
  factory LinkPayment.fromJson(Map<String, Object?> j) => LinkPayment(
        amountDue: Money(j['amount_due_paise']! as int),
        invoices: [for (final i in (j['invoices'] as List? ?? const [])) LinkInvoice.fromJson((i as Map).cast<String, Object?>())],
      );
  final Money amountDue;
  final List<LinkInvoice> invoices;
}

String _snake(String camel) => camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

/// Database spelling, e.g. `in_chair`.
AppointmentStatus appointmentStatusFromDb(String s) => AppointmentStatus.values.firstWhere((v) => _snake(v.name) == s);
