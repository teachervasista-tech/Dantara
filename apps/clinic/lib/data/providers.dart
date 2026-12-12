import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import '../features/auth/two_step_auth.dart';
import 'offline/offline_repository.dart';
import 'repository.dart';

/// Overridden at startup with DemoRepository or SupabaseRepository.
final repositoryProvider = Provider<ClinicRepository>((ref) => throw UnimplementedError('repositoryProvider not set'));

/// "Now", overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final todayAppointmentsProvider = FutureProvider<List<Appointment>>(
  (ref) => ref.watch(repositoryProvider).appointmentsOn(ref.watch(clockProvider)()),
);

final patientSearchProvider = FutureProvider.family<List<Patient>, String>(
  (ref, query) => ref.watch(repositoryProvider).searchPatients(query),
);

final patientProvider = FutureProvider.family<Patient, String>(
  (ref, id) => ref.watch(repositoryProvider).getPatient(id),
);

final findingsProvider = FutureProvider.family<List<ToothFinding>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).findings(patientId),
);

final planItemsProvider = FutureProvider.family<List<PlanItem>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).planItems(patientId),
);

/// All the patient's treatment plans, newest first.
final plansProvider = FutureProvider.family<List<TreatmentPlan>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).plans(patientId),
);

final planDecisionProvider = FutureProvider.family<PlanDecision?, String>(
  (ref, planId) => ref.watch(repositoryProvider).planDecision(planId),
);

/// Call after any change to a patient's plans.
void invalidatePlans(WidgetRef ref, String patientId) {
  ref.invalidate(plansProvider(patientId));
  ref.invalidate(planItemsProvider(patientId));
  ref.invalidate(planDecisionProvider);
  ref.invalidate(billedPlanItemsProvider(patientId));
}

// ------------------------------------------------------------------- billing

/// Invoices for one patient, or for the branch when the key is null.
final invoicesProvider = FutureProvider.family<List<Invoice>, String?>(
  (ref, patientId) => ref.watch(repositoryProvider).invoices(patientId: patientId),
);

final billedPlanItemsProvider = FutureProvider.family<Set<String>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).billedPlanItemIds(patientId),
);

void invalidateBilling(WidgetRef ref, String patientId) {
  ref.invalidate(invoicesProvider(null));
  ref.invalidate(invoicesProvider(patientId));
  ref.invalidate(billedPlanItemsProvider(patientId));
  ref.invalidate(plansProvider(patientId));
  invalidatePayments(ref, patientId);
}

// ----------------------------------------------------------------- payments

final paymentsProvider = FutureProvider.family<List<Payment>, String?>(
  (ref, patientId) => ref.watch(repositoryProvider).payments(patientId: patientId),
);

final creditNotesProvider = FutureProvider.family<List<CreditNote>, String?>(
  (ref, patientId) => ref.watch(repositoryProvider).creditNotes(patientId: patientId),
);

final refundsProvider = FutureProvider.family<List<Refund>, String?>(
  (ref, patientId) => ref.watch(repositoryProvider).refunds(patientId: patientId),
);

/// What is paid and owed on each of a patient's invoices (or the branch's).
final balancesProvider = FutureProvider.family<List<InvoiceBalance>, String?>((ref, patientId) async {
  final invoices = await ref.watch(invoicesProvider(patientId).future);
  final payments = await ref.watch(paymentsProvider(patientId).future);
  final notes = await ref.watch(creditNotesProvider(patientId).future);
  return invoiceBalances(invoices.where((i) => i.status == InvoiceStatus.issued), payments, notes);
});

/// One business day at the branch: collections and, once closed, the count.
typedef DayTakings = ({List<Payment> payments, List<Refund> refunds, CashUp? closed});

final dayTakingsProvider = FutureProvider.family<DayTakings, DateTime>((ref, day) async {
  final repo = ref.watch(repositoryProvider);
  final (payments, refunds, closed) = await (repo.payments(day: day), repo.refunds(day: day), repo.cashUp(day)).wait;
  return (payments: payments, refunds: refunds, closed: closed);
});

void invalidatePayments(WidgetRef ref, String? patientId) {
  for (final id in {null, patientId}) {
    ref.invalidate(paymentsProvider(id));
    ref.invalidate(creditNotesProvider(id));
    ref.invalidate(refundsProvider(id));
    ref.invalidate(balancesProvider(id));
  }
  ref.invalidate(dayTakingsProvider);
  ref.invalidate(messageLogProvider);
}

// ---------------------------------------------------------------- messaging

final messageTemplatesProvider = FutureProvider<List<MessageTemplate>>(
  (ref) => ref.watch(repositoryProvider).messageTemplates(),
);

final messageLogProvider = FutureProvider.family<List<MessageLogEntry>, String?>(
  (ref, patientId) => ref.watch(repositoryProvider).messageLog(patientId: patientId),
);

final proceduresProvider = FutureProvider<List<Procedure>>((ref) => ref.watch(repositoryProvider).procedures());

// ---------------------------------------------------------------- scheduling

final chairsProvider = FutureProvider<List<Chair>>((ref) => ref.watch(repositoryProvider).chairs());

final dentistsProvider = FutureProvider<List<StaffMember>>((ref) => ref.watch(repositoryProvider).dentists());

final hoursProvider = Provider<ClinicHours>((ref) => ref.watch(repositoryProvider).hours);

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday of the week containing [d].
DateTime weekStart(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

class SelectedDay extends Notifier<DateTime> {
  @override
  DateTime build() => dateOnly(ref.watch(clockProvider)());
  void set(DateTime day) => state = dateOnly(day);
  void shift(int days) => state = DateTime(state.year, state.month, state.day + days);
}

final selectedDayProvider = NotifierProvider<SelectedDay, DateTime>(SelectedDay.new);

final dayAppointmentsProvider = FutureProvider.family<List<Appointment>, DateTime>(
  (ref, day) => ref.watch(repositoryProvider).appointmentsOn(day),
);

final weekAppointmentsProvider = FutureProvider.family<List<Appointment>, DateTime>((ref, monday) {
  return ref.watch(repositoryProvider).appointmentsBetween(monday, DateTime(monday.year, monday.month, monday.day + 7));
});

final waitlistProvider = FutureProvider<List<WaitlistEntry>>((ref) => ref.watch(repositoryProvider).waitlist());

final recallsProvider = FutureProvider<List<Recall>>((ref) => ref.watch(repositoryProvider).recalls());

/// Call after any booking, move or status change so every view refreshes.
void invalidateSchedule(WidgetRef ref) => _scheduleProviders.forEach(ref.invalidate);

/// The same, for work that can outlive the widget that started it (a sheet
/// closed while the change is still being sent).
void refreshSchedule(ProviderContainer container) => _scheduleProviders.forEach(container.invalidate);

final _scheduleProviders = <ProviderOrFamily>[
  todayAppointmentsProvider,
  dayAppointmentsProvider,
  weekAppointmentsProvider,
  waitlistProvider,
  recallsProvider,
];

// ---------------------------------------------------------- clinical records

final clinicProfileProvider = FutureProvider<ClinicProfile>((ref) => ref.watch(repositoryProvider).clinicProfile());

final meProvider = FutureProvider<StaffMember>((ref) => ref.watch(repositoryProvider).me());

final consentsProvider = FutureProvider.family<List<ConsentRecord>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).consents(patientId),
);

final encountersProvider = FutureProvider.family<List<Encounter>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).encounters(patientId),
);

final prescriptionsProvider = FutureProvider.family<List<Prescription>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).prescriptions(patientId),
);

final attachmentsProvider = FutureProvider.family<List<Attachment>, String>(
  (ref, patientId) => ref.watch(repositoryProvider).attachments(patientId),
);

/// File contents, cached per attachment while it is on screen.
final attachmentBytesProvider = FutureProvider.autoDispose.family<Uint8List, Attachment>(
  (ref, a) => ref.watch(repositoryProvider).attachmentBytes(a),
);

/// A small picture of the file for lists: the saved thumbnail, else the image
/// itself. Null when there is nothing to show but an icon.
final attachmentThumbnailProvider = FutureProvider.autoDispose.family<Uint8List?, Attachment>(
  (ref, a) async =>
      await ref.watch(repositoryProvider).attachmentThumbnail(a) ??
      (a.isImage ? await ref.watch(attachmentBytesProvider(a).future) : null),
);

void invalidatePatientRecords(WidgetRef ref, String patientId) {
  ref.invalidate(encountersProvider(patientId));
  ref.invalidate(prescriptionsProvider(patientId));
  ref.invalidate(attachmentsProvider(patientId));
  ref.invalidate(findingsProvider(patientId));
  ref.invalidate(planItemsProvider(patientId));
  ref.invalidate(plansProvider(patientId));
}

// ------------------------------------------------------------ reports, audit

final reportProvider = FutureProvider.family<ClinicReport, ReportPeriod>((ref, period) async {
  final input = await ref.watch(repositoryProvider).reportInput(period);
  return ClinicReport.compute(input, today: ref.watch(clockProvider)());
});

// ------------------------------------------------------------------- offline

/// The offline outbox's state, or null when the repository has none (demo).
/// Signs the staff member out; null in demo mode.
final signOutProvider = Provider<Future<void> Function()?>((ref) => null);

/// Two-step sign-in for this person's own account; null in demo mode.
final twoStepAuthProvider = Provider<TwoStepAuth?>((ref) => null);

final authenticatorsProvider = FutureProvider<List<Authenticator>>(
  (ref) async => await ref.watch(twoStepAuthProvider)?.authenticators() ?? const [],
);
final twoStepRequiredProvider = FutureProvider<bool>((ref) => ref.watch(repositoryProvider).twoStepRequired());
final staffWithTwoStepProvider = FutureProvider<Set<String>>((ref) => ref.watch(repositoryProvider).staffWithTwoStep());

final syncStatusProvider = Provider<ValueListenable<SyncStatus>?>((ref) {
  final repo = ref.watch(repositoryProvider);
  return repo is OfflineRepository ? repo.status : null;
});

// ------------------------------------------------------------ clinic setup

/// Everyone on staff, switched-off members included.
final staffProvider = FutureProvider<List<StaffMember>>((ref) => ref.watch(repositoryProvider).staff());
final staffInvitesProvider = FutureProvider<List<StaffInvite>>((ref) => ref.watch(repositoryProvider).staffInvites());

/// Chairs including retired ones (Settings); [chairsProvider] has only active ones.
final allChairsProvider = FutureProvider<List<Chair>>((ref) => ref.watch(repositoryProvider).allChairs());

/// Call after changing staff, chairs or hours so the schedule picks them up.
void invalidateClinicSetup(WidgetRef ref) {
  ref.invalidate(staffProvider);
  ref.invalidate(staffInvitesProvider);
  ref.invalidate(allChairsProvider);
  ref.invalidate(chairsProvider);
  ref.invalidate(dentistsProvider);
  ref.invalidate(hoursProvider);
  ref.invalidate(meProvider);
}
