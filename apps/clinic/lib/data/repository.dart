import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';

class NewPatient {
  const NewPatient({
    required this.fullName,
    required this.phone,
    this.gender,
    this.ageYears,
    this.dateOfBirth,
    this.email,
    this.alerts = const [],
    this.language = 'en',
  });
  final String fullName;
  final String phone;
  final Gender? gender;
  final int? ageYears;
  final DateTime? dateOfBirth;
  final String? email;
  final List<MedicalAlert> alerts;

  /// Language for messages and patient pages: a key of [patientLanguages].
  final String language;
}

/// Consent captured at registration. The data-processing consent is required;
/// messaging (WhatsApp, with SMS as a fallback) is optional and can be withdrawn later.
class RegistrationConsent {
  const RegistrationConsent({
    required this.dataProcessing,
    required this.whatsapp,
    this.version = 'v1',
    this.messagesVersion = currentMessagesVersion,
  });
  final bool dataProcessing;
  final bool whatsapp;

  /// Wording version of the data-processing consent.
  final String version;

  /// Wording version of the messaging consent; v2 on also covers SMS.
  final String messagesVersion;

  static const currentMessagesVersion = 'v2';
}

/// One consent a patient gave. Records are kept for good; taking a consent
/// back only dates [withdrawnAt], and agreeing again adds a new record.
class ConsentRecord {
  const ConsentRecord({required this.purpose, required this.version, required this.grantedAt, this.withdrawnAt});

  /// `data_processing`, `whatsapp_messages`, `treatment_plan`...
  final String purpose;

  /// The wording the patient saw: see ConsentTexts.
  final String version;
  final DateTime grantedAt;
  final DateTime? withdrawnAt;

  bool get isActive => withdrawnAt == null;
}

class NewAppointment {
  const NewAppointment({
    required this.patientId,
    required this.startsAt,
    required this.minutes,
    required this.chair,
    this.dentist,
    this.procedure,
    this.source = AppointmentSource.staff,
    this.status = AppointmentStatus.booked,
    this.notes,
    this.recallId,
  });
  final String patientId;
  final DateTime startsAt;
  final int minutes;
  final Chair chair;
  final StaffMember? dentist;
  final Procedure? procedure;
  final AppointmentSource source;

  /// Walk-ins start as [AppointmentStatus.arrived].
  final AppointmentStatus status;
  final String? notes;

  /// When booking from the recall queue, the recall to mark as booked.
  final String? recallId;

  DateTime get endsAt => startsAt.add(Duration(minutes: minutes));
}

class NewAttachment {
  const NewAttachment({
    required this.patientId,
    required this.fileName,
    required this.bytes,
    required this.kind,
    this.teeth = const [],
    this.caption = '',
    this.encounterId,
    this.thumbnail,
  });
  final String patientId;
  final String fileName;
  final Uint8List bytes;
  final AttachmentKind kind;
  final List<Tooth> teeth;
  final String caption;
  final String? encounterId;

  /// A small PNG for lists, when one could be made. Losing it never fails the upload.
  final Uint8List? thumbnail;
}

/// Everything the clinic app reads and writes. Implemented by [DemoRepository]
/// (in memory) and [SupabaseRepository] (production).
abstract interface class ClinicRepository {
  Future<List<Patient>> searchPatients(String query);
  Future<Patient> getPatient(String id);
  Future<Patient> registerPatient(NewPatient patient, RegistrationConsent consent);

  /// Changes the language of the patient's messages and pages.
  Future<void> setPatientLanguage(String patientId, String language);

  /// Every consent of this patient, newest first.
  Future<List<ConsentRecord>> consents(String patientId);

  /// Records that the patient agreed to [version] of the wording at the clinic.
  Future<void> recordConsent(String patientId, String purpose, String version);

  /// Takes back [purpose]. Without `data_processing` there are no messages either.
  Future<void> withdrawConsent(String patientId, String purpose);

  Future<List<Appointment>> appointmentsOn(DateTime day);

  /// Appointments starting in [from, to).
  Future<List<Appointment>> appointmentsBetween(DateTime from, DateTime to);

  /// Books a slot. Throws [SlotConflictException] if the chair is taken.
  Future<Appointment> book(NewAppointment appointment);

  /// Moves an appointment, keeping its length. Throws [SlotConflictException].
  Future<Appointment> reschedule(Appointment appointment, DateTime start, Chair chair);

  /// Completing an appointment opens a recall when its procedure has a follow-up interval.
  Future<Appointment> setAppointmentStatus(Appointment appointment, AppointmentStatus next);

  Future<List<Chair>> chairs();
  Future<List<StaffMember>> dentists();
  ClinicHours get hours;

  Future<List<WaitlistEntry>> waitlist();
  Future<WaitlistEntry> addToWaitlist({required String patientId, Procedure? procedure, String? note});
  Future<void> resolveWaitlist(String id);

  /// Open and recently booked recalls.
  Future<List<Recall>> recalls();
  Future<void> setRecallStatus(String id, RecallStatus status);

  Future<List<Procedure>> procedures();
  Future<Procedure> saveProcedure(Procedure procedure);

  Future<List<ToothFinding>> findings(String patientId);
  Future<void> addFinding(String patientId, ToothFinding finding);

  /// Findings are never edited or deleted; a wrong one is marked superseded.
  Future<void> supersedeFinding(String patientId, ToothFinding finding);

  // Clinical records
  Future<ClinicProfile> clinicProfile();

  /// The signed-in staff member.
  Future<StaffMember> me();

  /// Visit notes, newest first.
  Future<List<Encounter>> encounters(String patientId);
  Future<Encounter> encounter(String patientId, String encounterId);

  /// Creates (empty id) or updates a draft. Throws [StateError] for signed notes.
  Future<Encounter> saveEncounter(Encounter encounter);
  Future<Encounter> signEncounter(Encounter encounter);
  Future<Encounter> addAddendum(Encounter encounter, String text);

  Future<List<Prescription>> prescriptions(String patientId);
  Future<Prescription> issuePrescription(Prescription prescription);

  Future<List<Attachment>> attachments(String patientId);
  Future<Attachment> uploadAttachment(NewAttachment attachment);
  Future<Uint8List> attachmentBytes(Attachment attachment);

  /// The small picture saved with the file, or null if it has none.
  Future<Uint8List?> attachmentThumbnail(Attachment attachment);

  /// Marks a plan item done (optionally during a visit) and charts the result.
  Future<void> completePlanItem(String patientId, PlanItem item, {String? encounterId});

  /// Open plan items (not declined) the dentist can tick off during a visit.
  Future<List<PlanItem>> planItems(String patientId);

  /// Adds to the patient's open plan, starting a new plan if none is open.
  Future<void> addPlanItem(String patientId, PlanItem item);

  // Treatment plans

  /// All the patient's plans with their items, newest first.
  Future<List<TreatmentPlan>> plans(String patientId);

  /// Saves an edited item. A presented plan goes back to draft. Throws
  /// [StateError] once the patient has decided.
  Future<void> updatePlanItem(String planId, PlanItem item);

  /// Removes a planned item from an open plan.
  Future<void> removePlanItem(String planId, PlanItem item);

  Future<void> setPlanDiscount(String planId, Money discount);

  /// Stores the version the patient is about to see and marks the plan presented.
  Future<PlanVersion> presentPlan(TreatmentPlan plan, {required SupplyType supply});

  Future<PlanVersion> planVersion(String planId, int version);

  /// Records the patient's decision. Accepting needs [signatureSvg] and a name.
  /// [consentVersion] is the wording the patient read, which depends on their language.
  Future<TreatmentPlan> recordPlanDecision(
    String patientId,
    PlanDecision decision, {
    String? signatureSvg,
    String consentVersion = 'v1',
  });

  /// The latest decision on a plan, if any.
  Future<PlanDecision?> planDecision(String planId);
  Future<String?> signatureSvg(PlanDecision decision);

  // Billing

  Future<List<Invoice>> invoices({String? patientId});

  /// Plan items already on an issued invoice.
  Future<Set<String>> billedPlanItemIds(String patientId);

  /// Assigns the next number in the branch's series for the financial year.
  /// Throws [ArgumentError] when [invoiceProblem] finds a problem.
  Future<Invoice> issueInvoice(Invoice draft);

  /// Saves the letterhead: owner or manager; only an owner may rename the clinic.
  Future<ClinicProfile> saveClinicDetails({
    required String clinicName,
    required String branchName,
    required String address,
    required String phone,
  });

  /// Whether every member has to use two-step sign-in.
  Future<bool> twoStepRequired();

  /// Owners only, and only once they use it themselves.
  Future<void> requireTwoStep(bool on);

  /// Ids of the staff who have set it up (owners only).
  Future<Set<String>> staffWithTwoStep();

  /// Lets a member who lost their phone set it up again (owners only).
  Future<void> resetTwoStep(String staffId);

  /// Saves GSTIN, state and invoice prefix for the branch (owner/manager).
  Future<ClinicProfile> saveBillingSettings({String? gstin, required String stateCode, required String invoicePrefix});

  // The clinic's own WhatsApp, SMS and Razorpay accounts

  /// Which accounts are set up, with their settings; never the keys (owners and managers).
  Future<List<ClinicAccount>> clinicAccounts();

  /// Owners only. A key left empty keeps the saved one; the first save needs them all.
  /// Throws [StateError] with the database's reason when something is wrong.
  Future<void> saveClinicAccount(AccountProvider provider, {required Map<String, Object?> settings, required Map<String, String> keys});

  /// Owners only. Deletes the keys as well.
  Future<void> removeClinicAccount(AccountProvider provider);

  /// The address the service sends its updates to, or null if it sends none.
  String? webhookAddress(AccountProvider provider);

  // Payments

  /// Payments for a patient, or everything received at the branch on [day].
  Future<List<Payment>> payments({String? patientId, DateTime? day});
  Future<List<Refund>> refunds({String? patientId, DateTime? day});
  Future<List<CreditNote>> creditNotes({String? patientId});

  /// A payment received at the counter, against an invoice or as an advance.
  /// Throws [ArgumentError] when [paymentProblem] finds a problem.
  Future<Payment> recordPayment({
    required String patientId,
    String? invoiceId,
    required Money amount,
    required PaymentMethod method,
    String? reference,
    String? note,
  });

  Future<Refund> refundPayment(
    Payment payment, {
    required Money amount,
    required PaymentMethod method,
    required String reason,
  });
  Future<CreditNote> issueCreditNote(Invoice invoice, {required Money amount, required String reason});

  /// A Razorpay link for what is due on [invoice] (or [amount] of it), recorded
  /// as a pending payment until the gateway reports it paid.
  Future<Payment> createPaymentLink(Invoice invoice, {Money? amount, bool sendWhatsApp = false});

  /// Staff give up on an unpaid link.
  Future<void> cancelPaymentLink(Payment payment);

  /// The closed cash-up for [day], if any.
  Future<CashUp?> cashUp(DateTime day);
  Future<CashUp> closeCashUp(DateTime day, {required Money countedCash, String? note});

  // Messaging

  Future<List<MessageTemplate>> messageTemplates();
  Future<MessageTemplate> saveMessageTemplate(MessageTemplate template);

  /// Queues a WhatsApp message; returns [MessageStatus.skippedNoConsent] when the
  /// patient has not agreed to messages or has replied STOP. The values and link
  /// in the message come from the related record, which must be the patient's.
  Future<MessageStatus> queueMessage({
    required String patientId,
    required MessageKind kind,
    String? relatedType,
    String? relatedId,
  });

  Future<List<MessageLogEntry>> messageLog({String? patientId});

  // Reports and audit

  /// Everything the branch's reports for [period] are computed from.
  Future<ReportInput> reportInput(ReportPeriod period);

  /// The audit log, newest first (owners only; others get [StateError]).
  /// [before] pages back through older entries.
  Future<List<AuditEntry>> auditLog({String? tableName, String? patientId, DateTime? before, int limit = 100});

  /// Writes to the audit log that a file was opened ([AuditAction.view]),
  /// printed or saved, or a document printed or saved. [table] is `attachments`,
  /// `invoices`, `payments` (a receipt), `prescriptions` or `treatment_plans`.
  Future<void> logFileUse(AuditAction action, String table, String rowId);

  /// Writes to the audit log that this branch's report for [period] was copied out.
  Future<void> logReportExport(ReportPeriod period);

  // Patients' requests about their data

  /// The clinic's register, most urgent first (owners and managers; others
  /// get [StateError]). [patientId] limits it to one patient.
  Future<List<PatientRequest>> patientRequests({String? patientId});

  /// Records a request, received today unless [receivedOn] says otherwise
  /// (up to 30 days ago). Anyone on the staff may.
  Future<void> recordPatientRequest({
    required String patientId,
    required PatientRequestKind kind,
    String? details,
    DateTime? receivedOn,
  });

  /// Closes a request as done or refused, saying what was done (owners and managers).
  Future<void> closePatientRequest(String id, {required bool done, required String outcome});

  /// Everything held about the patient, table by table, as the database
  /// stores it (owners only). The export is written to the audit log.
  Future<Map<String, Object?>> exportPatient(String patientId);

  // Settings: staff, chairs and opening hours (owners and managers change them)

  /// Everyone on the clinic's staff, switched-off members included.
  Future<List<StaffMember>> staff();

  /// Renames, changes the role of, or switches a member on or off. Throws
  /// [StateError] when [staffChangeProblem] (or the database) refuses.
  Future<StaffMember> updateStaff(StaffMember member);

  /// Invitations not yet accepted or revoked.
  Future<List<StaffInvite>> staffInvites();

  /// The person joins when they sign in with [email]. Throws [ArgumentError]
  /// when [inviteProblem] finds a problem.
  Future<StaffInvite> inviteStaff({
    required String email,
    required String name,
    required String role,
    String? registrationNumber,
  });
  Future<void> revokeInvite(String id);

  /// All the branch's chairs, retired ones included.
  Future<List<Chair>> allChairs();

  /// Adds (empty id), renames or retires a chair. Retiring one with future
  /// bookings throws [StateError].
  Future<Chair> saveChair(Chair chair);

  /// Saves the branch's opening hours; [hours] returns them from then on.
  /// Throws [ArgumentError] when [ClinicHours.problems] finds any.
  Future<ClinicHours> saveHours(ClinicHours hours);
}
