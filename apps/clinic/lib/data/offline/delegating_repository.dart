// GENERATED from repository.dart by a script; regenerate when the interface changes.
// ignore_for_file: lines_longer_than_80_chars
import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';

import '../repository.dart';

/// Forwards every call to [inner]; subclasses override what they change.
class DelegatingRepository implements ClinicRepository {
  DelegatingRepository(this.inner);
  final ClinicRepository inner;

  @override
  Future<List<Patient>> searchPatients(String query) => inner.searchPatients(query);

  @override
  Future<Patient> getPatient(String id) => inner.getPatient(id);

  @override
  Future<Patient> registerPatient(NewPatient patient, RegistrationConsent consent) =>
      inner.registerPatient(patient, consent);

  @override
  Future<void> setPatientLanguage(String patientId, String language) => inner.setPatientLanguage(patientId, language);

  @override
  Future<List<ConsentRecord>> consents(String patientId) => inner.consents(patientId);

  @override
  Future<void> recordConsent(String patientId, String purpose, String version) =>
      inner.recordConsent(patientId, purpose, version);

  @override
  Future<void> withdrawConsent(String patientId, String purpose) => inner.withdrawConsent(patientId, purpose);

  @override
  Future<List<Appointment>> appointmentsOn(DateTime day) => inner.appointmentsOn(day);

  @override
  Future<List<Appointment>> appointmentsBetween(DateTime from, DateTime to) => inner.appointmentsBetween(from, to);

  @override
  Future<Appointment> book(NewAppointment appointment) => inner.book(appointment);

  @override
  Future<Appointment> reschedule(Appointment appointment, DateTime start, Chair chair) =>
      inner.reschedule(appointment, start, chair);

  @override
  Future<Appointment> setAppointmentStatus(Appointment appointment, AppointmentStatus next) =>
      inner.setAppointmentStatus(appointment, next);

  @override
  Future<List<Chair>> chairs() => inner.chairs();

  @override
  Future<List<StaffMember>> dentists() => inner.dentists();

  @override
  ClinicHours get hours => inner.hours;

  @override
  Future<List<WaitlistEntry>> waitlist() => inner.waitlist();

  @override
  Future<WaitlistEntry> addToWaitlist({required String patientId, Procedure? procedure, String? note}) =>
      inner.addToWaitlist(patientId: patientId, procedure: procedure, note: note);

  @override
  Future<void> resolveWaitlist(String id) => inner.resolveWaitlist(id);

  @override
  Future<List<Recall>> recalls() => inner.recalls();

  @override
  Future<void> setRecallStatus(String id, RecallStatus status) => inner.setRecallStatus(id, status);

  @override
  Future<List<Procedure>> procedures() => inner.procedures();

  @override
  Future<Procedure> saveProcedure(Procedure procedure) => inner.saveProcedure(procedure);

  @override
  Future<List<ToothFinding>> findings(String patientId) => inner.findings(patientId);

  @override
  Future<void> addFinding(String patientId, ToothFinding finding) => inner.addFinding(patientId, finding);

  @override
  Future<void> supersedeFinding(String patientId, ToothFinding finding) => inner.supersedeFinding(patientId, finding);

  @override
  Future<ClinicProfile> clinicProfile() => inner.clinicProfile();

  @override
  Future<StaffMember> me() => inner.me();

  @override
  Future<List<Encounter>> encounters(String patientId) => inner.encounters(patientId);

  @override
  Future<Encounter> encounter(String patientId, String encounterId) => inner.encounter(patientId, encounterId);

  @override
  Future<Encounter> saveEncounter(Encounter encounter) => inner.saveEncounter(encounter);

  @override
  Future<Encounter> signEncounter(Encounter encounter) => inner.signEncounter(encounter);

  @override
  Future<Encounter> addAddendum(Encounter encounter, String text) => inner.addAddendum(encounter, text);

  @override
  Future<List<Prescription>> prescriptions(String patientId) => inner.prescriptions(patientId);

  @override
  Future<Prescription> issuePrescription(Prescription prescription) => inner.issuePrescription(prescription);

  @override
  Future<List<Attachment>> attachments(String patientId) => inner.attachments(patientId);

  @override
  Future<Attachment> uploadAttachment(NewAttachment attachment) => inner.uploadAttachment(attachment);

  @override
  Future<Uint8List> attachmentBytes(Attachment attachment) => inner.attachmentBytes(attachment);

  @override
  Future<Uint8List?> attachmentThumbnail(Attachment attachment) => inner.attachmentThumbnail(attachment);

  @override
  Future<void> completePlanItem(String patientId, PlanItem item, {String? encounterId}) =>
      inner.completePlanItem(patientId, item, encounterId: encounterId);

  @override
  Future<List<PlanItem>> planItems(String patientId) => inner.planItems(patientId);

  @override
  Future<void> addPlanItem(String patientId, PlanItem item) => inner.addPlanItem(patientId, item);

  @override
  Future<List<TreatmentPlan>> plans(String patientId) => inner.plans(patientId);

  @override
  Future<void> updatePlanItem(String planId, PlanItem item) => inner.updatePlanItem(planId, item);

  @override
  Future<void> removePlanItem(String planId, PlanItem item) => inner.removePlanItem(planId, item);

  @override
  Future<void> setPlanDiscount(String planId, Money discount) => inner.setPlanDiscount(planId, discount);

  @override
  Future<PlanVersion> presentPlan(TreatmentPlan plan, {required SupplyType supply}) =>
      inner.presentPlan(plan, supply: supply);

  @override
  Future<PlanVersion> planVersion(String planId, int version) => inner.planVersion(planId, version);

  @override
  Future<TreatmentPlan> recordPlanDecision(
    String patientId,
    PlanDecision decision, {
    String? signatureSvg,
    String consentVersion = 'v1',
  }) => inner.recordPlanDecision(patientId, decision, signatureSvg: signatureSvg, consentVersion: consentVersion);

  @override
  Future<PlanDecision?> planDecision(String planId) => inner.planDecision(planId);

  @override
  Future<String?> signatureSvg(PlanDecision decision) => inner.signatureSvg(decision);

  @override
  Future<List<Invoice>> invoices({String? patientId}) => inner.invoices(patientId: patientId);

  @override
  Future<Set<String>> billedPlanItemIds(String patientId) => inner.billedPlanItemIds(patientId);

  @override
  Future<Invoice> issueInvoice(Invoice draft) => inner.issueInvoice(draft);

  @override
  Future<ClinicProfile> saveClinicDetails({
    required String clinicName,
    required String branchName,
    required String address,
    required String phone,
  }) => inner.saveClinicDetails(clinicName: clinicName, branchName: branchName, address: address, phone: phone);

  @override
  Future<bool> twoStepRequired() => inner.twoStepRequired();

  @override
  Future<void> requireTwoStep(bool on) => inner.requireTwoStep(on);

  @override
  Future<Set<String>> staffWithTwoStep() => inner.staffWithTwoStep();

  @override
  Future<void> resetTwoStep(String staffId) => inner.resetTwoStep(staffId);

  @override
  Future<ClinicProfile> saveBillingSettings({
    String? gstin,
    required String stateCode,
    required String invoicePrefix,
  }) => inner.saveBillingSettings(gstin: gstin, stateCode: stateCode, invoicePrefix: invoicePrefix);

  @override
  Future<List<Payment>> payments({String? patientId, DateTime? day}) => inner.payments(patientId: patientId, day: day);

  @override
  Future<List<Refund>> refunds({String? patientId, DateTime? day}) => inner.refunds(patientId: patientId, day: day);

  @override
  Future<List<CreditNote>> creditNotes({String? patientId}) => inner.creditNotes(patientId: patientId);

  @override
  Future<Payment> recordPayment({
    required String patientId,
    String? invoiceId,
    required Money amount,
    required PaymentMethod method,
    String? reference,
    String? note,
  }) => inner.recordPayment(
    patientId: patientId,
    invoiceId: invoiceId,
    amount: amount,
    method: method,
    reference: reference,
    note: note,
  );

  @override
  Future<Refund> refundPayment(
    Payment payment, {
    required Money amount,
    required PaymentMethod method,
    required String reason,
  }) => inner.refundPayment(payment, amount: amount, method: method, reason: reason);

  @override
  Future<CreditNote> issueCreditNote(Invoice invoice, {required Money amount, required String reason}) =>
      inner.issueCreditNote(invoice, amount: amount, reason: reason);

  @override
  Future<Payment> createPaymentLink(Invoice invoice, {Money? amount, bool sendWhatsApp = false}) =>
      inner.createPaymentLink(invoice, amount: amount, sendWhatsApp: sendWhatsApp);

  @override
  Future<void> cancelPaymentLink(Payment payment) => inner.cancelPaymentLink(payment);

  @override
  Future<CashUp?> cashUp(DateTime day) => inner.cashUp(day);

  @override
  Future<CashUp> closeCashUp(DateTime day, {required Money countedCash, String? note}) =>
      inner.closeCashUp(day, countedCash: countedCash, note: note);

  @override
  Future<List<MessageTemplate>> messageTemplates() => inner.messageTemplates();

  @override
  Future<MessageTemplate> saveMessageTemplate(MessageTemplate template) => inner.saveMessageTemplate(template);

  @override
  Future<MessageStatus> queueMessage({
    required String patientId,
    required MessageKind kind,
    String? relatedType,
    String? relatedId,
  }) =>
      inner.queueMessage(patientId: patientId, kind: kind, relatedType: relatedType, relatedId: relatedId);

  @override
  Future<List<MessageLogEntry>> messageLog({String? patientId}) => inner.messageLog(patientId: patientId);

  @override
  Future<ReportInput> reportInput(ReportPeriod period) => inner.reportInput(period);

  @override
  Future<List<AuditEntry>> auditLog({String? tableName, String? patientId, DateTime? before, int limit = 100}) =>
      inner.auditLog(tableName: tableName, patientId: patientId, before: before, limit: limit);

  @override
  Future<void> logFileUse(AuditAction action, String table, String rowId) => inner.logFileUse(action, table, rowId);

  @override
  Future<void> logReportExport(ReportPeriod period) => inner.logReportExport(period);

  @override
  Future<List<ClinicAccount>> clinicAccounts() => inner.clinicAccounts();

  @override
  Future<void> saveClinicAccount(AccountProvider provider, {required Map<String, Object?> settings, required Map<String, String> keys}) =>
      inner.saveClinicAccount(provider, settings: settings, keys: keys);

  @override
  Future<void> removeClinicAccount(AccountProvider provider) => inner.removeClinicAccount(provider);

  @override
  String? webhookAddress(AccountProvider provider) => inner.webhookAddress(provider);

  @override
  Future<List<PatientRequest>> patientRequests({String? patientId}) => inner.patientRequests(patientId: patientId);

  @override
  Future<void> recordPatientRequest({
    required String patientId,
    required PatientRequestKind kind,
    String? details,
    DateTime? receivedOn,
  }) => inner.recordPatientRequest(patientId: patientId, kind: kind, details: details, receivedOn: receivedOn);

  @override
  Future<void> closePatientRequest(String id, {required bool done, required String outcome}) =>
      inner.closePatientRequest(id, done: done, outcome: outcome);

  @override
  Future<Map<String, Object?>> exportPatient(String patientId) => inner.exportPatient(patientId);

  @override
  Future<List<StaffMember>> staff() => inner.staff();

  @override
  Future<StaffMember> updateStaff(StaffMember member) => inner.updateStaff(member);

  @override
  Future<List<StaffInvite>> staffInvites() => inner.staffInvites();

  @override
  Future<StaffInvite> inviteStaff({
    required String email,
    required String name,
    required String role,
    String? registrationNumber,
  }) => inner.inviteStaff(email: email, name: name, role: role, registrationNumber: registrationNumber);

  @override
  Future<void> revokeInvite(String id) => inner.revokeInvite(id);

  @override
  Future<List<Chair>> allChairs() => inner.allChairs();

  @override
  Future<Chair> saveChair(Chair chair) => inner.saveChair(chair);

  @override
  Future<ClinicHours> saveHours(ClinicHours hours) => inner.saveHours(hours);
}
