import 'dart:convert';
import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import 'consent_texts.dart';
import 'repository.dart';

/// The signed-in staff member's organization and branch.
class StaffContext {
  const StaffContext({
    required this.orgId,
    required this.branchId,
    required this.staffId,
    required this.role,
    required this.branchStateCode,
    this.hours = const ClinicHours(),
  });
  final String orgId;
  final String branchStateCode;
  final ClinicHours hours;
  final String branchId;
  final String staffId;
  final String role;

  static Future<StaffContext?> load(SupabaseClient db) async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) return null;
    Future<Map<String, dynamic>?> member() => db
        .from('staff_members')
        .select('id, org_id, role, branch_ids')
        .eq('user_id', uid)
        .eq('active', true)
        .limit(1)
        .maybeSingle();
    var staff = await member();
    if (staff == null) {
      // Invited by a clinic? Joining happens on first sign-in with that email.
      final joined = await db.rpc<int>('accept_staff_invites');
      if (joined > 0) staff = await member();
    }
    if (staff == null) return null;
    final branchIds = (staff['branch_ids'] as List?)?.cast<String>();
    var branchQuery = db
        .from('branches')
        .select('id, state_code, opening_hours')
        .eq('org_id', staff['org_id'] as String);
    if (branchIds?.isNotEmpty == true) branchQuery = branchQuery.inFilter('id', branchIds!);
    final branch = await branchQuery.order('created_at').limit(1).single();
    return StaffContext(
      orgId: staff['org_id'] as String,
      branchId: branch['id'] as String,
      branchStateCode: branch['state_code'] as String,
      hours: ClinicHours.fromJson(branch['opening_hours'] as Map<String, dynamic>?),
      staffId: staff['id'] as String,
      role: staff['role'] as String,
    );
  }
}

String _snake(String camel) => camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
T _enumFromSnake<T extends Enum>(List<T> values, String s) => values.firstWhere((v) => _snake(v.name) == s);

class SupabaseRepository implements ClinicRepository {
  SupabaseRepository(this.db, this.ctx);

  final SupabaseClient db;
  final StaffContext ctx;

  static const _patientCols =
      'id, patient_code, full_name, phone, email, gender, date_of_birth, age_years_at_registration, created_at, state_code, preferred_language, '
      'medical_alerts(kind, description, severity, active), consents(purpose, version, withdrawn_at)';

  Patient _patient(Map<String, dynamic> r) {
    final consents = (r['consents'] as List? ?? const []).cast<Map<String, dynamic>>();
    return Patient(
      id: r['id'] as String,
      code: r['patient_code'] as String,
      fullName: r['full_name'] as String,
      phone: r['phone'] as String,
      email: r['email'] as String?,
      gender: r['gender'] == null ? null : Gender.values.byName(r['gender'] as String),
      dateOfBirth: r['date_of_birth'] == null ? null : DateTime.parse(r['date_of_birth'] as String),
      ageAtRegistration: r['age_years_at_registration'] as int?,
      registeredOn: DateTime.parse(r['created_at'] as String).toLocal(),
      stateCode: r['state_code'] as String?,
      language: patientLanguageOr(r['preferred_language'] as String?),
      alerts: [
        for (final a in (r['medical_alerts'] as List? ?? const []).cast<Map<String, dynamic>>())
          if (a['active'] == true)
            MedicalAlert(
              kind: a['kind'] as String,
              description: a['description'] as String,
              severity: a['severity'] as String,
            ),
      ],
      whatsappConsent: consents.any((c) => c['purpose'] == 'whatsapp_messages' && c['withdrawn_at'] == null),
      // Wording v1 named only WhatsApp; later versions also cover SMS.
      smsConsent: consents.any(
        (c) => c['purpose'] == 'whatsapp_messages' && c['withdrawn_at'] == null && c['version'] != 'v1',
      ),
      dataConsentWithdrawn:
          consents.any((c) => c['purpose'] == 'data_processing') &&
          !consents.any((c) => c['purpose'] == 'data_processing' && c['withdrawn_at'] == null),
    );
  }

  @override
  Future<List<Patient>> searchPatients(String query) async {
    var q = db.from('patients').select(_patientCols).isFilter('deleted_at', null);
    final term = query.trim();
    if (term.isNotEmpty) {
      final digits = term.replaceAll(RegExp(r'\D'), '');
      q = digits.length >= 4
          ? q.like('phone', '%$digits%')
          : q.or('full_name.ilike.%${term.replaceAll(RegExp(r'[,()%]'), '')}%,patient_code.eq.${term.toUpperCase()}');
    }
    final rows = await q.order('full_name').limit(50);
    return rows.map(_patient).toList();
  }

  @override
  Future<Patient> getPatient(String id) async {
    final row = await db.from('patients').select(_patientCols).eq('id', id).single();
    await db.rpc('log_patient_access', params: {'p_patient': id});
    return _patient(row);
  }

  @override
  Future<Patient> registerPatient(NewPatient p, RegistrationConsent consent) async {
    if (!consent.dataProcessing) {
      throw ArgumentError('Consent to process health data is required to register a patient');
    }
    final row = await db
        .from('patients')
        .insert({
          'org_id': ctx.orgId,
          'home_branch_id': ctx.branchId,
          'full_name': p.fullName.trim(),
          'phone': p.phone.trim(),
          'email': p.email,
          'gender': p.gender?.name,
          'date_of_birth': p.dateOfBirth?.toIso8601String().substring(0, 10),
          'age_years_at_registration': p.ageYears,
          'preferred_language': p.language,
        })
        .select('id')
        .single();
    final id = row['id'] as String;
    await db.from('consents').insert([
      _consent(id, 'data_processing', consent.version),
      if (consent.whatsapp) _consent(id, 'whatsapp_messages', consent.messagesVersion),
    ]);
    if (p.alerts.isNotEmpty) {
      await db.from('medical_alerts').insert([
        for (final a in p.alerts)
          {'org_id': ctx.orgId, 'patient_id': id, 'kind': a.kind, 'description': a.description, 'severity': a.severity},
      ]);
    }
    return getPatient(id);
  }

  @override
  Future<void> setPatientLanguage(String patientId, String language) async {
    // Selecting the row makes a refusal by the access rules an error, not silence.
    await db.from('patients').update({'preferred_language': language}).eq('id', patientId).select('id').single();
  }

  @override
  Future<List<ConsentRecord>> consents(String patientId) async {
    final rows = await db
        .from('consents')
        .select('purpose, version, granted_at, withdrawn_at')
        .eq('patient_id', patientId)
        .order('granted_at', ascending: false);
    return [
      for (final r in rows)
        ConsentRecord(
          purpose: r['purpose'] as String,
          version: r['version'] as String,
          grantedAt: DateTime.parse(r['granted_at'] as String).toLocal(),
          withdrawnAt: r['withdrawn_at'] == null ? null : DateTime.parse(r['withdrawn_at'] as String).toLocal(),
        ),
    ];
  }

  @override
  Future<void> recordConsent(String patientId, String purpose, String version) =>
      db.from('consents').insert(_consent(patientId, purpose, version));

  @override
  Future<void> withdrawConsent(String patientId, String purpose) async {
    final rows = await db
        .from('consents')
        .update({'withdrawn_at': DateTime.now().toUtc().toIso8601String()})
        .eq('patient_id', patientId)
        .eq('purpose', purpose)
        .isFilter('withdrawn_at', null)
        .select('id');
    if (rows.isEmpty) throw StateError('This consent was already withdrawn.');
  }

  Map<String, dynamic> _consent(String patientId, String purpose, String version) => {
    'org_id': ctx.orgId,
    'patient_id': patientId,
    'purpose': purpose,
    'version': version,
    'text_sha256': ConsentTexts.sha256Of(purpose, version),
    'channel': 'in_clinic',
    'captured_by': ctx.staffId,
  };

  static const _apptCols = '*, patients(full_name), chairs(name), staff_members(display_name), procedures(name)';

  Appointment _appointment(Map<String, dynamic> r) => Appointment(
    id: r['id'] as String,
    patientId: r['patient_id'] as String,
    patientName: (r['patients'] as Map)['full_name'] as String,
    startsAt: DateTime.parse(r['starts_at'] as String).toLocal(),
    endsAt: DateTime.parse(r['ends_at'] as String).toLocal(),
    status: _enumFromSnake(AppointmentStatus.values, r['status'] as String),
    source: _enumFromSnake(AppointmentSource.values, r['source'] as String),
    chairId: r['chair_id'] as String?,
    chairName: (r['chairs'] as Map?)?['name'] as String?,
    dentistId: r['dentist_id'] as String?,
    dentistName: (r['staff_members'] as Map?)?['display_name'] as String?,
    procedureId: r['procedure_id'] as String?,
    procedureName: (r['procedures'] as Map?)?['name'] as String?,
    notes: r['notes'] as String?,
  );

  /// Maps the chair exclusion constraint (SQLSTATE 23P01) to a typed error.
  Future<T> _guardConflict<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      if (e.code == '23P01') throw const SlotConflictException(null);
      rethrow;
    }
  }

  late ClinicHours _hours = ctx.hours;

  @override
  ClinicHours get hours => _hours;

  @override
  Future<List<Chair>> chairs() async {
    final rows = await db
        .from('chairs')
        .select('id, name')
        .eq('branch_id', ctx.branchId)
        .eq('active', true)
        .order('name');
    return [for (final r in rows) Chair(id: r['id'] as String, name: r['name'] as String)];
  }

  @override
  Future<List<StaffMember>> dentists() async {
    final rows = await db
        .from('staff_members')
        .select('id, display_name, role')
        .eq('org_id', ctx.orgId)
        .eq('active', true)
        .inFilter('role', ['dentist', 'owner'])
        .order('display_name');
    return [
      for (final r in rows)
        StaffMember(id: r['id'] as String, name: r['display_name'] as String, role: r['role'] as String),
    ];
  }

  @override
  Future<List<Appointment>> appointmentsOn(DateTime day) =>
      appointmentsBetween(DateTime(day.year, day.month, day.day), DateTime(day.year, day.month, day.day + 1));

  @override
  Future<List<Appointment>> appointmentsBetween(DateTime from, DateTime to) async {
    final rows = await db
        .from('appointments')
        .select(_apptCols)
        .eq('branch_id', ctx.branchId)
        .gte('starts_at', from.toUtc().toIso8601String())
        .lt('starts_at', to.toUtc().toIso8601String())
        .order('starts_at');
    return rows.map(_appointment).toList();
  }

  @override
  Future<Appointment> book(NewAppointment n) => _guardConflict(() async {
    final row = await db
        .from('appointments')
        .insert({
          'org_id': ctx.orgId,
          'branch_id': ctx.branchId,
          'patient_id': n.patientId,
          'chair_id': n.chair.id,
          'dentist_id': n.dentist?.id,
          'procedure_id': n.procedure?.id,
          'starts_at': n.startsAt.toUtc().toIso8601String(),
          'ends_at': n.endsAt.toUtc().toIso8601String(),
          'status': _snake(n.status.name),
          'source': _snake(n.source.name),
          'notes': n.notes,
        })
        .select(_apptCols)
        .single();
    final a = _appointment(row);
    if (n.recallId != null) {
      await db.from('recalls').update({'status': 'booked', 'appointment_id': a.id}).eq('id', n.recallId!);
    }
    return a;
  });

  @override
  Future<Appointment> reschedule(Appointment a, DateTime start, Chair chair) => _guardConflict(() async {
    if (a.status.isTerminal) throw StateError('A ${a.status.name} appointment cannot be moved');
    final moved = a.movedTo(start, chair: chair);
    final rows = await db
        .from('appointments')
        .update({
          'starts_at': moved.startsAt.toUtc().toIso8601String(),
          'ends_at': moved.endsAt.toUtc().toIso8601String(),
          'chair_id': chair.id,
        })
        .eq('id', a.id)
        .eq('status', _snake(a.status.name))
        .select(_apptCols);
    if (rows.isEmpty) throw StateError('This appointment was changed by someone else. Refresh and try again.');
    return _appointment(rows.single);
  });

  @override
  Future<Appointment> setAppointmentStatus(Appointment a, AppointmentStatus next) async {
    a.withStatus(next); // validates the transition locally first; the DB trigger re-checks
    final rows = await db
        .from('appointments')
        .update({'status': _snake(next.name)})
        .eq('id', a.id)
        .eq('status', _snake(a.status.name)) // optimistic concurrency
        .select(_apptCols);
    if (rows.isEmpty) throw StateError('This appointment was changed by someone else. Refresh and try again.');
    return _appointment(rows.single);
  }

  @override
  Future<List<WaitlistEntry>> waitlist() async {
    final rows = await db
        .from('waitlist')
        .select('*, patients(full_name), procedures(name)')
        .eq('branch_id', ctx.branchId)
        .isFilter('resolved_at', null)
        .order('created_at');
    return [
      for (final r in rows)
        WaitlistEntry(
          id: r['id'] as String,
          patientId: r['patient_id'] as String,
          patientName: (r['patients'] as Map)['full_name'] as String,
          procedureName: (r['procedures'] as Map?)?['name'] as String?,
          note: r['note'] as String?,
          createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
        ),
    ];
  }

  @override
  Future<WaitlistEntry> addToWaitlist({required String patientId, Procedure? procedure, String? note}) async {
    final r = await db
        .from('waitlist')
        .insert({
          'org_id': ctx.orgId,
          'branch_id': ctx.branchId,
          'patient_id': patientId,
          'procedure_id': procedure?.id,
          'note': note,
        })
        .select('*, patients(full_name)')
        .single();
    return WaitlistEntry(
      id: r['id'] as String,
      patientId: patientId,
      patientName: (r['patients'] as Map)['full_name'] as String,
      procedureName: procedure?.name,
      note: note,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }

  @override
  Future<void> resolveWaitlist(String id) =>
      db.from('waitlist').update({'resolved_at': DateTime.now().toUtc().toIso8601String()}).eq('id', id);

  @override
  Future<List<Recall>> recalls() async {
    final rows = await db
        .from('recalls')
        .select('*, patients(full_name, phone)')
        .inFilter('status', ['due', 'messaged', 'booked'])
        .order('due_date')
        .limit(500);
    return [
      for (final r in rows)
        Recall(
          id: r['id'] as String,
          patientId: r['patient_id'] as String,
          patientName: (r['patients'] as Map)['full_name'] as String,
          patientPhone: (r['patients'] as Map)['phone'] as String?,
          reason: r['reason'] as String,
          dueDate: DateTime.parse(r['due_date'] as String),
          status: RecallStatus.values.byName(r['status'] as String),
        ),
    ];
  }

  @override
  Future<void> setRecallStatus(String id, RecallStatus status) =>
      db.from('recalls').update({'status': status.name}).eq('id', id);

  Procedure _procedure(Map<String, dynamic> r) => Procedure(
    id: r['id'] as String,
    code: r['code'] as String,
    name: r['name'] as String,
    category: r['category'] as String,
    price: Money(r['price_paise'] as int),
    minutes: r['default_minutes'] as int,
    followUpDays: r['followup_days'] as int?,
    toothLevel: r['tooth_level'] as bool,
    aftercare: r['aftercare'] as String? ?? '',
    translations: {
      for (final MapEntry(:key, :value) in (r['translations'] as Map? ?? const {}).entries)
        key as String: ProcedureTranslation.fromJson((value as Map).cast<String, Object?>()),
    },
    tax: r['tax_treatment'] == 'taxable'
        ? TaxProfile.taxable(rateBps: r['gst_rate_bps'] as int, code: r['sac_hsn'] as String)
        : TaxProfile.exempt(code: r['sac_hsn'] as String),
  );

  @override
  Future<List<Procedure>> procedures() async {
    final rows = await db.from('procedures').select().eq('active', true).order('category').order('name');
    return rows.map(_procedure).toList();
  }

  @override
  Future<Procedure> saveProcedure(Procedure p) async {
    final values = {
      'org_id': ctx.orgId,
      'code': p.code,
      'name': p.name,
      'category': p.category,
      'price_paise': p.price.paise,
      'default_minutes': p.minutes,
      'followup_days': p.followUpDays,
      'tooth_level': p.toothLevel,
      // Empty on a new procedure lets the database fill in its default advice.
      if (p.id.isNotEmpty || p.aftercare.trim().isNotEmpty) 'aftercare': p.aftercare.trim().isEmpty ? null : p.aftercare.trim(),
      // Likewise: an empty value on a new procedure brings the default drafts.
      if (p.id.isNotEmpty || p.translations.isNotEmpty)
        'translations': {for (final MapEntry(:key, :value) in p.translations.entries) key: value.toJson()},
      'tax_treatment': p.tax.treatment.name,
      'gst_rate_bps': p.tax.rateBps,
      'sac_hsn': p.tax.code,
    };
    final row = p.id.isEmpty
        ? await db.from('procedures').insert(values).select().single()
        : await db.from('procedures').update(values).eq('id', p.id).select().single();
    return _procedure(row);
  }

  @override
  Future<List<ToothFinding>> findings(String patientId) async {
    final rows = await db
        .from('tooth_findings')
        .select()
        .eq('patient_id', patientId)
        .isFilter('superseded_at', null)
        .order('created_at');
    return [
      for (final r in rows)
        ToothFinding(
          id: r['id'] as String,
          tooth: Tooth(r['tooth'] as int),
          condition: _enumFromSnake(ToothCondition.values, r['condition'] as String),
          surfaces: {for (final s in (r['surfaces'] as List).cast<String>()) ToothSurface.fromCode(s)},
          status: FindingStatus.values.byName(r['status'] as String),
          note: r['note'] as String?,
        ),
    ];
  }

  @override
  Future<void> addFinding(String patientId, ToothFinding f) => db.from('tooth_findings').insert({
    'org_id': ctx.orgId,
    'patient_id': patientId,
    'tooth': f.tooth.fdi,
    'surfaces': [for (final s in f.surfaces) s.code],
    'condition': _snake(f.condition.name),
    'status': f.status.name,
    'note': f.note,
  });

  Future<String> _draftPlanId(String patientId) async {
    final existing = await db
        .from('treatment_plans')
        .select('id')
        .eq('patient_id', patientId)
        .inFilter('status', ['draft', 'presented'])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (existing != null) return existing['id'] as String;
    final created = await db
        .from('treatment_plans')
        .insert({'org_id': ctx.orgId, 'branch_id': ctx.branchId, 'patient_id': patientId, 'created_by': ctx.staffId})
        .select('id')
        .single();
    return created['id'] as String;
  }

  @override
  Future<List<PlanItem>> planItems(String patientId) async {
    final rows = await db
        .from('plan_items')
        .select('*, treatment_plans!inner(patient_id, status)')
        .eq('treatment_plans.patient_id', patientId)
        .inFilter('treatment_plans.status', ['draft', 'presented', 'accepted', 'partially_accepted'])
        .neq('status', 'declined')
        .order('sort');
    return rows.map(PlanItem.fromJson).toList();
  }

  @override
  Future<void> addPlanItem(String patientId, PlanItem i) => _dbRules(() async {
    final planId = await _draftPlanId(patientId);
    final last = await db
        .from('plan_items')
        .select('sort')
        .eq('plan_id', planId)
        .order('sort', ascending: false)
        .limit(1);
    await db.from('plan_items').insert({
      ...i.toJson()
        ..remove('id')
        ..remove('status'),
      'org_id': ctx.orgId,
      'plan_id': planId,
      'sort': last.isEmpty ? 1 : (last.single['sort'] as int) + 1,
    });
  });

  @override
  Future<void> supersedeFinding(String patientId, ToothFinding finding) => db
      .from('tooth_findings')
      .update({'superseded_at': DateTime.now().toUtc().toIso8601String()})
      .eq('id', finding.id!);

  @override
  Future<void> completePlanItem(String patientId, PlanItem item, {String? encounterId}) async {
    final rows = await db
        .from('plan_items')
        .update({'status': 'completed', 'completed_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', item.id)
        .neq('status', 'completed')
        .select('id');
    if (rows.isEmpty) return; // already completed elsewhere
    final condition = conditionForProcedure(item.procedureCode);
    if (condition != null && item.tooth != null) {
      await db.from('tooth_findings').insert({
        'org_id': ctx.orgId,
        'patient_id': patientId,
        'encounter_id': encounterId,
        'plan_item_id': item.id,
        'tooth': item.tooth!.fdi,
        'surfaces': condition.surfaceLevel ? [for (final s in item.surfaces) s.code] : <String>[],
        'condition': _snake(condition.name),
        'status': 'completed',
      });
    }
  }

  // ---------------------------------------------------------- treatment plans

  /// Plan and signing rules live in database triggers; their errors become [StateError]s
  /// with the database's own message.
  Future<T> _dbRules<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      if (e.code == '42501' || e.code == '22000') throw StateError(e.message);
      rethrow;
    }
  }

  TreatmentPlan _plan(Map<String, dynamic> r) {
    final items = (r['plan_items'] as List? ?? const []).cast<Map<String, dynamic>>().toList()
      ..sort((a, b) => (a['sort'] as int).compareTo(b['sort'] as int));
    return TreatmentPlan(
      id: r['id'] as String,
      title: r['title'] as String,
      version: r['current_version'] as int,
      status: planStatusFromDb(r['status'] as String),
      planDiscount: Money(r['plan_discount_paise'] as int),
      items: items.map(PlanItem.fromJson).toList(),
    );
  }

  Future<TreatmentPlan> _planById(String id) async =>
      _plan(await db.from('treatment_plans').select('*, plan_items(*)').eq('id', id).single());

  @override
  Future<List<TreatmentPlan>> plans(String patientId) async {
    final rows = await db
        .from('treatment_plans')
        .select('*, plan_items(*)')
        .eq('patient_id', patientId)
        .order('created_at', ascending: false);
    return rows.map(_plan).toList();
  }

  @override
  Future<void> updatePlanItem(String planId, PlanItem item) => _dbRules(() async {
    if (item.problem case final problem?) throw ArgumentError(problem);
    await db
        .from('plan_items')
        .update({
          'phase': item.phase,
          'discount_paise': item.discount.paise,
          'option_group': item.optionGroup,
          'option_key': item.optionKey,
          'option_label': item.optionLabel,
        })
        .eq('id', item.id);
  });

  @override
  Future<void> removePlanItem(String planId, PlanItem item) =>
      _dbRules(() => db.from('plan_items').delete().eq('id', item.id));

  @override
  Future<void> setPlanDiscount(String planId, Money discount) => _dbRules(() async {
    (await _planById(planId)).edited(planDiscount: discount); // validates locally first
    await db.from('treatment_plans').update({'plan_discount_paise': discount.paise}).eq('id', planId);
  });

  @override
  Future<PlanVersion> presentPlan(TreatmentPlan plan, {required SupplyType supply}) => _dbRules(() async {
    final fresh = await _planById(plan.id);
    if (fresh.status == PlanStatus.presented) return planVersion(plan.id, fresh.version);
    final snapshot = PlanVersion.of(fresh.present(), supply: supply, at: DateTime.now());
    final version = await db.rpc(
      'present_plan',
      params: {'p_plan': plan.id, 'p_snapshot': snapshot.toJson(), 'p_total_paise': snapshot.recommendedTotal.paise},
    ) as int;
    return PlanVersion.fromJson(snapshot.toJson(), version: version, createdAt: snapshot.createdAt);
  });

  @override
  Future<PlanVersion> planVersion(String planId, int version) async {
    final r = await db
        .from('treatment_plan_versions')
        .select('snapshot, created_at')
        .eq('plan_id', planId)
        .eq('version', version)
        .single();
    return PlanVersion.fromJson(
      (r['snapshot'] as Map).cast<String, Object?>(),
      version: version,
      createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }

  @override
  Future<TreatmentPlan> recordPlanDecision(
    String patientId,
    PlanDecision d, {
    String? signatureSvg,
    String consentVersion = 'v1',
  }) =>
      _dbRules(() async {
        String? path;
        if (d.isAcceptance) {
          if (signatureSvg == null || (d.signedName?.trim().isEmpty ?? true)) {
            throw ArgumentError('The patient must sign to accept the plan');
          }
          path = '${ctx.orgId}/$patientId/${const Uuid().v4()}.svg';
          await db.storage
              .from('clinical')
              .uploadBinary(
                path,
                Uint8List.fromList(utf8.encode(signatureSvg)),
                fileOptions: const FileOptions(contentType: 'image/svg+xml'),
              );
        }
        await db.rpc(
          'record_plan_decision',
          params: {
            'p_plan': d.planId,
            'p_version': d.version,
            'p_selection': d.selection,
            'p_accepted': d.acceptedItemIds.toList(),
            'p_signed_name': d.signedName?.trim(),
            'p_signature_path': path,
            'p_consent_version': d.isAcceptance ? consentVersion : null,
            'p_consent_sha256': d.isAcceptance ? ConsentTexts.sha256Of('treatment_plan', consentVersion) : null,
          },
        );
        return _planById(d.planId);
      });

  @override
  Future<PlanDecision?> planDecision(String planId) async {
    final r = await db
        .from('plan_acceptances')
        .select()
        .eq('plan_id', planId)
        .order('accepted_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (r == null) return null;
    final plan = await _planById(planId);
    return PlanDecision(
      planId: planId,
      version: r['version'] as int,
      selection: (r['selection'] as Map).cast<String, String>(),
      acceptedItemIds: {...(r['accepted_item_ids'] as List).cast<String>()},
      declinedItemIds: {
        for (final i in plan.items)
          if (i.status == PlanItemStatus.declined) i.id,
      },
      status: plan.status == PlanStatus.completed ? PlanStatus.accepted : plan.status,
      at: DateTime.parse(r['accepted_at'] as String).toLocal(),
      signedName: r['signed_name'] as String?,
      signaturePath: r['signature_path'] as String?,
    );
  }

  @override
  Future<String?> signatureSvg(PlanDecision decision) async {
    if (decision.signaturePath == null) return null;
    return utf8.decode(await db.storage.from('clinical').download(decision.signaturePath!));
  }

  // ------------------------------------------------------------------ billing

  Invoice _invoice(Map<String, dynamic> r) => Invoice(
    id: r['id'] as String,
    number: r['number'] as String,
    date: DateTime.parse(r['invoice_date'] as String),
    patientId: r['patient_id'] as String,
    patientName: (r['patients'] as Map)['full_name'] as String,
    patientCode: (r['patients'] as Map)['patient_code'] as String? ?? '',
    planId: r['plan_id'] as String?,
    supply: r['supply_type'] == 'inter_state' ? SupplyType.interState : SupplyType.intraState,
    placeOfSupply: r['place_of_supply'] as String,
    customerGstin: r['customer_gstin'] as String?,
    status: InvoiceStatus.values.byName(r['status'] as String),
    lines: [
      for (final l in (r['invoice_lines'] as List).cast<Map<String, dynamic>>())
        InvoiceLine(
          description: l['description'] as String,
          sacHsn: l['sac_hsn'] as String,
          quantity: l['quantity'] as int,
          unitPrice: Money(l['unit_price_paise'] as int),
          discount: Money(l['discount_paise'] as int),
          rateBps: l['gst_rate_bps'] as int,
          taxableValue: Money(l['taxable_paise'] as int),
          cgst: Money(l['cgst_paise'] as int),
          sgst: Money(l['sgst_paise'] as int),
          igst: Money(l['igst_paise'] as int),
          planItemId: l['plan_item_id'] as String?,
        ),
    ],
  );

  static const _invoiceCols = '*, invoice_lines(*), patients(full_name, patient_code)';

  @override
  Future<List<Invoice>> invoices({String? patientId}) async {
    var q = db.from('invoices').select(_invoiceCols).eq('branch_id', ctx.branchId);
    if (patientId != null) q = q.eq('patient_id', patientId);
    final rows = await q.order('created_at', ascending: false).limit(200);
    return rows.map(_invoice).toList();
  }

  @override
  Future<Set<String>> billedPlanItemIds(String patientId) async {
    final rows = await db
        .from('invoice_lines')
        .select('plan_item_id, invoices!inner(patient_id)')
        .eq('invoices.patient_id', patientId)
        .not('plan_item_id', 'is', null);
    return {for (final r in rows) r['plan_item_id'] as String};
  }

  @override
  Future<Invoice> issueInvoice(Invoice draft) async {
    final profile = await clinicProfile();
    final problem = invoiceProblem(
      draft,
      branchGstin: profile.gstin,
      alreadyBilled: await billedPlanItemIds(draft.patientId),
    );
    if (problem != null) throw ArgumentError(problem);
    try {
      final row = await db.rpc(
        'issue_invoice',
        params: {
          'p_invoice': {
            'branch_id': ctx.branchId,
            'patient_id': draft.patientId,
            'plan_id': draft.planId,
            'invoice_date': draft.date.toIso8601String().substring(0, 10),
            'supply_type': draft.supply == SupplyType.intraState ? 'intra_state' : 'inter_state',
            'place_of_supply': draft.placeOfSupply,
            'customer_gstin': draft.customerGstin,
            'taxable_paise': draft.taxableValue.paise,
            'cgst_paise': draft.cgst.paise,
            'sgst_paise': draft.sgst.paise,
            'igst_paise': draft.igst.paise,
            'total_paise': draft.total.paise,
          },
          'p_lines': [
            for (final l in draft.lines)
              {
                'plan_item_id': l.planItemId,
                'description': l.description,
                'sac_hsn': l.sacHsn,
                'quantity': l.quantity,
                'unit_price_paise': l.unitPrice.paise,
                'discount_paise': l.discount.paise,
                'gst_rate_bps': l.rateBps,
                'taxable_paise': l.taxableValue.paise,
                'cgst_paise': l.cgst.paise,
                'sgst_paise': l.sgst.paise,
                'igst_paise': l.igst.paise,
                'total_paise': l.total.paise,
              },
          ],
        },
      ) as Map<String, dynamic>;
      return _invoice(await db.from('invoices').select(_invoiceCols).eq('id', row['id'] as String).single());
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw ArgumentError('Some of these treatments were already billed.');
      if (e.code == '22000' || e.code == '23514') throw ArgumentError(e.message);
      rethrow;
    }
  }

  @override
  Future<ClinicProfile> saveClinicDetails({
    required String clinicName,
    required String branchName,
    required String address,
    required String phone,
  }) async {
    final current = await clinicProfile();
    final updated = current.withDetails(clinicName: clinicName, branchName: branchName, address: address, phone: phone);
    final problem = clinicDetailsProblem(current: current, updated: updated, actorRole: ctx.role);
    if (problem != null) throw ArgumentError(problem);
    await db.rpc(
      'save_clinic_details',
      params: {
        'p_branch': ctx.branchId,
        'p_clinic_name': updated.clinicName,
        'p_branch_name': updated.branchName,
        'p_address': updated.address,
        'p_phone': updated.phone,
      },
    );
    return updated;
  }

  @override
  Future<bool> twoStepRequired() async {
    final row = await db.from('organizations').select('two_step_required').eq('id', ctx.orgId).single();
    return row['two_step_required'] as bool;
  }

  @override
  Future<void> requireTwoStep(bool on) async {
    await db.rpc('require_two_step', params: {'p_org': ctx.orgId, 'p_on': on});
  }

  @override
  Future<Set<String>> staffWithTwoStep() async {
    final ids = await db.rpc<List<dynamic>>('staff_with_two_step', params: {'p_org': ctx.orgId});
    return {for (final id in ids) id as String};
  }

  @override
  Future<void> resetTwoStep(String staffId) async {
    await db.rpc('reset_two_step', params: {'p_staff': staffId});
  }

  @override
  Future<ClinicProfile> saveBillingSettings({
    String? gstin,
    required String stateCode,
    required String invoicePrefix,
  }) async {
    final problem = billingSettingsProblem(gstin: gstin, stateCode: stateCode, invoicePrefix: invoicePrefix);
    if (problem != null) throw ArgumentError(problem);
    final updated = (await clinicProfile()).withBilling(
      gstin: gstin,
      stateCode: stateCode,
      invoicePrefix: invoicePrefix,
    );
    await db
        .from('branches')
        .update({'gstin': updated.gstin, 'state_code': updated.stateCode, 'invoice_prefix': updated.invoicePrefix})
        .eq('id', ctx.branchId);
    return updated;
  }

  // ------------------------------------------------------- clinical records

  @override
  Future<ClinicProfile> clinicProfile() async {
    final b = await db
        .from('branches')
        .select('name, address, phone, gstin, state_code, invoice_prefix, organizations(name)')
        .eq('id', ctx.branchId)
        .single();
    final address = (b['address'] as Map?)?.values.whereType<String>().where((v) => v.isNotEmpty).join(', ') ?? '';
    return ClinicProfile(
      clinicName: (b['organizations'] as Map)['name'] as String,
      branchName: b['name'] as String,
      address: address,
      phone: b['phone'] as String? ?? '',
      gstin: b['gstin'] as String?,
      stateCode: b['state_code'] as String,
      invoicePrefix: b['invoice_prefix'] as String,
    );
  }

  @override
  Future<StaffMember> me() async {
    final r = await db
        .from('staff_members')
        .select('id, display_name, role, registration_number')
        .eq('id', ctx.staffId)
        .single();
    return StaffMember(
      id: r['id'] as String,
      name: r['display_name'] as String,
      role: r['role'] as String,
      registrationNumber: r['registration_number'] as String?,
    );
  }

  static const _encounterCols =
      '*, staff_members(display_name), encounter_addenda(text, created_at, staff_members(display_name))';

  Encounter _encounter(Map<String, dynamic> r) => Encounter(
    id: r['id'] as String,
    patientId: r['patient_id'] as String,
    date: DateTime.parse(r['created_at'] as String).toLocal(),
    appointmentId: r['appointment_id'] as String?,
    dentistId: r['dentist_id'] as String?,
    dentistName: (r['staff_members'] as Map?)?['display_name'] as String?,
    chiefComplaint: r['chief_complaint'] as String? ?? '',
    diagnosis: r['diagnosis'] as String? ?? '',
    notes: r['notes'] as String? ?? '',
    treatmentDone: r['treatment_done'] as String? ?? '',
    materialsUsed: r['materials_used'] as String? ?? '',
    nextVisitPlan: r['next_visit_plan'] as String? ?? '',
    bloodPressure: r['blood_pressure'] as String?,
    signedAt: r['signed_at'] == null ? null : DateTime.parse(r['signed_at'] as String).toLocal(),
    addenda: [
      for (final a in ((r['encounter_addenda'] as List?) ?? const []).cast<Map<String, dynamic>>())
        Addendum(
          text: a['text'] as String,
          at: DateTime.parse(a['created_at'] as String).toLocal(),
          authorName: (a['staff_members'] as Map?)?['display_name'] as String?,
        ),
    ]..sort((a, b) => a.at.compareTo(b.at)),
  );

  @override
  Future<List<Encounter>> encounters(String patientId) async {
    final rows = await db
        .from('encounters')
        .select(_encounterCols)
        .eq('patient_id', patientId)
        .order('created_at', ascending: false);
    return rows.map(_encounter).toList();
  }

  @override
  Future<Encounter> encounter(String patientId, String encounterId) async =>
      _encounter(await db.from('encounters').select(_encounterCols).eq('id', encounterId).single());

  Map<String, dynamic> _encounterValues(Encounter e) => {
    'dentist_id': e.dentistId,
    'chief_complaint': e.chiefComplaint,
    'diagnosis': e.diagnosis,
    'notes': e.notes,
    'treatment_done': e.treatmentDone,
    'materials_used': e.materialsUsed,
    'next_visit_plan': e.nextVisitPlan,
    'blood_pressure': (e.bloodPressure?.trim().isEmpty ?? true) ? null : e.bloodPressure!.replaceAll(' ', ''),
  };

  @override
  Future<Encounter> saveEncounter(Encounter e) async {
    if (e.isSigned) throw StateError('A signed visit note cannot be changed; add an addendum.');
    final row = e.id.isEmpty
        ? await db
              .from('encounters')
              .insert({
                ..._encounterValues(e),
                'org_id': ctx.orgId,
                'branch_id': ctx.branchId,
                'patient_id': e.patientId,
                'appointment_id': e.appointmentId,
              })
              .select(_encounterCols)
              .single()
        : await db.from('encounters').update(_encounterValues(e)).eq('id', e.id).select(_encounterCols).single();
    return _encounter(row);
  }

  @override
  Future<Encounter> signEncounter(Encounter e) => _dbRules(() async {
    final saved = await saveEncounter(e);
    saved.sign(DateTime.now()); // validate locally; the database re-checks
    final row = await db
        .from('encounters')
        .update({'signed_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', saved.id)
        .select(_encounterCols)
        .single();
    return _encounter(row);
  });

  @override
  Future<Encounter> addAddendum(Encounter e, String text) async {
    await db.from('encounter_addenda').insert({
      'org_id': ctx.orgId,
      'encounter_id': e.id,
      'patient_id': e.patientId,
      'text': text.trim(),
      'author_id': ctx.staffId,
    });
    return encounter(e.patientId, e.id);
  }

  Prescription _prescription(Map<String, dynamic> r) => Prescription(
    id: r['id'] as String,
    patientId: r['patient_id'] as String,
    encounterId: r['encounter_id'] as String?,
    date: DateTime.parse(r['created_at'] as String).toLocal(),
    notes: r['notes'] as String? ?? '',
    prescriberName: (r['staff_members'] as Map?)?['display_name'] as String?,
    prescriberRegistration: (r['staff_members'] as Map?)?['registration_number'] as String?,
    items: [
      for (final i in ((r['prescription_items'] as List?) ?? const []).cast<Map<String, dynamic>>())
        PrescriptionItem(
          drug: i['drug'] as String,
          dose: i['dose'] as String? ?? '',
          frequency: i['frequency'] as String? ?? '',
          duration: i['duration'] as String? ?? '',
          instructions: i['instructions'] as String? ?? '',
        ),
    ],
  );

  static const _rxCols = '*, prescription_items(*), staff_members(display_name, registration_number)';

  @override
  Future<List<Prescription>> prescriptions(String patientId) async {
    final rows = await db
        .from('prescriptions')
        .select(_rxCols)
        .eq('patient_id', patientId)
        .order('created_at', ascending: false);
    return rows.map(_prescription).toList();
  }

  @override
  Future<Prescription> issuePrescription(Prescription p) async {
    if (p.items.isEmpty) throw ArgumentError('Add at least one medicine.');
    final head = await db
        .from('prescriptions')
        .insert({
          'org_id': ctx.orgId,
          'patient_id': p.patientId,
          'encounter_id': p.encounterId,
          'prescribed_by': ctx.staffId,
          'notes': p.notes,
        })
        .select('id')
        .single();
    await db.from('prescription_items').insert([
      for (final i in p.items)
        {
          'org_id': ctx.orgId,
          'prescription_id': head['id'],
          'drug': i.drug,
          'dose': i.dose,
          'frequency': i.frequency,
          'duration': i.duration,
          'instructions': i.instructions,
        },
    ]);
    return _prescription(await db.from('prescriptions').select(_rxCols).eq('id', head['id'] as String).single());
  }

  Attachment _attachment(Map<String, dynamic> r) => Attachment(
    id: r['id'] as String,
    patientId: r['patient_id'] as String,
    kind: AttachmentKind.values.byName(r['kind'] as String),
    fileName: r['file_name'] as String? ?? (r['storage_path'] as String).split('/').last,
    mimeType: r['mime_type'] as String? ?? 'application/octet-stream',
    createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    teeth: [for (final t in (r['teeth'] as List).cast<int>()) Tooth(t)],
    caption: r['caption'] as String? ?? '',
    encounterId: r['encounter_id'] as String?,
    storagePath: r['storage_path'] as String,
    sizeBytes: r['size_bytes'] as int?,
  );

  @override
  Future<List<Attachment>> attachments(String patientId) async {
    final rows = await db
        .from('attachments')
        .select()
        .eq('patient_id', patientId)
        .order('created_at', ascending: false);
    return rows.map(_attachment).toList();
  }

  @override
  Future<Attachment> uploadAttachment(NewAttachment n) async {
    final problem = attachmentProblem(fileName: n.fileName, sizeBytes: n.bytes.length);
    if (problem != null) throw ArgumentError(problem);
    final mime = mimeFromFileName(n.fileName);
    final ext = n.fileName.contains('.') ? n.fileName.split('.').last.toLowerCase() : 'bin';
    final path = '${ctx.orgId}/${n.patientId}/${const Uuid().v4()}.$ext';
    await db.storage.from('clinical').uploadBinary(path, n.bytes, fileOptions: FileOptions(contentType: mime));
    final row = await db
        .from('attachments')
        .insert({
          'org_id': ctx.orgId,
          'patient_id': n.patientId,
          'encounter_id': n.encounterId,
          'kind': n.kind.name,
          'teeth': [for (final t in n.teeth) t.fdi],
          'storage_path': path,
          'mime_type': mime,
          'caption': n.caption,
          'file_name': n.fileName,
          'size_bytes': n.bytes.length,
          'uploaded_by': ctx.staffId,
        })
        .select()
        .single();
    if (n.thumbnail case final small?) {
      try {
        await db.storage
            .from('clinical')
            .uploadBinary(_thumbnailPath(path), small, fileOptions: const FileOptions(contentType: 'image/png'));
      } catch (_) {
        // The file itself is saved; lists fall back to it or to an icon.
      }
    }
    return _attachment(row);
  }

  static String _thumbnailPath(String storagePath) => '${storagePath}_thumb.png';

  @override
  Future<Uint8List> attachmentBytes(Attachment a) => db.storage.from('clinical').download(a.storagePath!);

  @override
  Future<Uint8List?> attachmentThumbnail(Attachment a) async {
    try {
      return await db.storage.from('clinical').download(_thumbnailPath(a.storagePath!));
    } on StorageException {
      return null; // Uploaded before thumbnails, or a format without one.
    }
  }

  // ----------------------------------------------------------------- payments

  static String _methodToDb(PaymentMethod m) => _snake(m.name);

  /// Money rules live in database triggers too; their messages become [ArgumentError]s.
  Future<T> _moneyWrite<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PostgrestException catch (e) {
      if (e.code == '42501' || e.code == '22000' || e.code == '23514') throw ArgumentError(e.message);
      rethrow;
    }
  }

  (String, String) _dayRange(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    return (start.toUtc().toIso8601String(), DateTime(day.year, day.month, day.day + 1).toUtc().toIso8601String());
  }

  Payment _payment(Map<String, dynamic> r) => Payment(
    id: r['id'] as String,
    patientId: r['patient_id'] as String,
    invoiceId: r['invoice_id'] as String?,
    amount: Money(r['amount_paise'] as int),
    method: _enumFromSnake(PaymentMethod.values, r['method'] as String),
    status: PaymentStatus.values.byName(r['status'] as String),
    receivedAt: DateTime.parse(r['received_at'] as String).toLocal(),
    reference: (r['reference'] ?? r['gateway_payment_id']) as String?,
    gateway: r['gateway'] as String?,
    paymentUrl: r['payment_url'] as String?,
    refunded: Money.sum([
      for (final f in (r['refunds'] as List? ?? const [])) Money((f as Map)['amount_paise'] as int),
    ]),
    cashUpId: r['cash_up_id'] as String?,
  );

  @override
  Future<List<Payment>> payments({String? patientId, DateTime? day}) async {
    var q = db.from('payments').select('*, refunds(amount_paise)').eq('branch_id', ctx.branchId);
    if (patientId != null) q = q.eq('patient_id', patientId);
    if (day != null) {
      final (from, to) = _dayRange(day);
      q = q.eq('status', 'captured').gte('received_at', from).lt('received_at', to);
    }
    final rows = await q.order('received_at', ascending: false).limit(500);
    return rows.map(_payment).toList();
  }

  @override
  Future<List<Refund>> refunds({String? patientId, DateTime? day}) async {
    var q = db
        .from('refunds')
        .select('*, payments!inner(patient_id, branch_id)')
        .eq('payments.branch_id', ctx.branchId);
    if (patientId != null) q = q.eq('payments.patient_id', patientId);
    if (day != null) {
      final (from, to) = _dayRange(day);
      q = q.gte('created_at', from).lt('created_at', to);
    }
    final rows = await q.order('created_at', ascending: false).limit(500);
    return [
      for (final r in rows)
        Refund(
          id: r['id'] as String,
          paymentId: r['payment_id'] as String,
          amount: Money(r['amount_paise'] as int),
          method: _enumFromSnake(PaymentMethod.values, r['method'] as String),
          reason: r['reason'] as String,
          at: DateTime.parse(r['created_at'] as String).toLocal(),
        ),
    ];
  }

  CreditNote _creditNote(Map<String, dynamic> r) => CreditNote(
    id: r['id'] as String,
    number: r['number'] as String,
    invoiceId: r['invoice_id'] as String,
    amount: Money(r['amount_paise'] as int),
    reason: r['reason'] as String,
    at: DateTime.parse(r['created_at'] as String).toLocal(),
  );

  @override
  Future<List<CreditNote>> creditNotes({String? patientId}) async {
    var q = db
        .from('credit_notes')
        .select('*, invoices!inner(patient_id, branch_id)')
        .eq('invoices.branch_id', ctx.branchId);
    if (patientId != null) q = q.eq('invoices.patient_id', patientId);
    final rows = await q.order('created_at', ascending: false).limit(500);
    return rows.map(_creditNote).toList();
  }

  Future<InvoiceBalance> _balance(Invoice invoice) async => invoiceBalances(
    [invoice],
    await payments(patientId: invoice.patientId),
    await creditNotes(patientId: invoice.patientId),
  ).single;

  @override
  Future<Payment> recordPayment({
    required String patientId,
    String? invoiceId,
    required Money amount,
    required PaymentMethod method,
    String? reference,
    String? note,
  }) async {
    if (method == PaymentMethod.paymentLink) throw ArgumentError('Payment links are paid online');
    if (invoiceId != null) {
      final invoice = _invoice(await db.from('invoices').select(_invoiceCols).eq('id', invoiceId).single());
      final problem = paymentProblem(amount: amount, against: await _balance(invoice));
      if (problem != null) throw ArgumentError(problem);
    } else if (amount <= Money.none) {
      throw ArgumentError('Enter an amount more than zero');
    }
    return _moneyWrite(
      () async => _payment(
        await db
            .from('payments')
            .insert({
              'org_id': ctx.orgId,
              'branch_id': ctx.branchId,
              'patient_id': patientId,
              'invoice_id': invoiceId,
              'amount_paise': amount.paise,
              'method': _methodToDb(method),
              'status': 'captured',
              'reference': reference?.trim().isEmpty ?? true ? null : reference!.trim(),
              'note': note?.trim().isEmpty ?? true ? null : note!.trim(),
            })
            .select('*, refunds(amount_paise)')
            .single(),
      ),
    );
  }

  @override
  Future<Refund> refundPayment(
    Payment payment, {
    required Money amount,
    required PaymentMethod method,
    required String reason,
  }) async {
    final problem = refundProblem(payment: payment, amount: amount, reason: reason);
    if (problem != null) throw ArgumentError(problem);
    final r = await _moneyWrite(
      () => db
          .from('refunds')
          .insert({
            'org_id': ctx.orgId,
            'payment_id': payment.id,
            'amount_paise': amount.paise,
            'method': _methodToDb(method),
            'reason': reason.trim(),
          })
          .select()
          .single(),
    );
    return Refund(
      id: r['id'] as String,
      paymentId: payment.id,
      amount: amount,
      method: method,
      reason: reason.trim(),
      at: DateTime.parse(r['created_at'] as String).toLocal(),
    );
  }

  @override
  Future<CreditNote> issueCreditNote(Invoice invoice, {required Money amount, required String reason}) async {
    final problem = creditNoteProblem(balance: await _balance(invoice), amount: amount, reason: reason);
    if (problem != null) throw ArgumentError(problem);
    final row = await _moneyWrite(
      () => db.rpc(
        'issue_credit_note',
        params: {'p_invoice': invoice.id, 'p_amount_paise': amount.paise, 'p_reason': reason.trim()},
      ),
    );
    return _creditNote(row as Map<String, dynamic>);
  }

  /// Calls an edge function; its `{error}` message becomes an [ArgumentError].
  Future<Map<String, dynamic>> _invoke(String name, Map<String, Object?> body) async {
    try {
      final res = await db.functions.invoke(name, body: body);
      return (res.data as Map).cast<String, dynamic>();
    } on FunctionException catch (e) {
      final details = e.details;
      throw ArgumentError(
        details is Map && details['error'] is String ? details['error'] as String : 'The server could not do that',
      );
    }
  }

  @override
  Future<Payment> createPaymentLink(Invoice invoice, {Money? amount, bool sendWhatsApp = false}) async {
    final res = await _invoke('payment-link', {
      'invoice_id': invoice.id,
      if (amount != null) 'amount_paise': amount.paise,
      'send_whatsapp': sendWhatsApp,
    });
    return _payment(
      await db.from('payments').select('*, refunds(amount_paise)').eq('id', res['payment_id'] as String).single(),
    );
  }

  @override
  Future<void> cancelPaymentLink(Payment payment) async {
    await _invoke('payment-link', {'action': 'cancel', 'payment_id': payment.id});
  }

  CashUp _cashUp(Map<String, dynamic> r) => CashUp(
    day: DateTime.parse(r['business_date'] as String),
    expected: {
      for (final e in (r['expected'] as Map).entries)
        _enumFromSnake(PaymentMethod.values, e.key as String): Money((e.value as num).toInt()),
    },
    countedCash: Money(((r['counted'] as Map)['cash'] as num).toInt()),
    closedAt: DateTime.parse(r['closed_at'] as String).toLocal(),
    note: r['note'] as String?,
  );

  @override
  Future<CashUp?> cashUp(DateTime day) async {
    final row = await db
        .from('cash_up_sessions')
        .select()
        .eq('branch_id', ctx.branchId)
        .eq('business_date', DateTime(day.year, day.month, day.day).toIso8601String().substring(0, 10))
        .maybeSingle();
    return row == null ? null : _cashUp(row);
  }

  @override
  Future<CashUp> closeCashUp(DateTime day, {required Money countedCash, String? note}) async {
    final row = await _moneyWrite(
      () => db.rpc(
        'close_cash_up',
        params: {
          'p_branch': ctx.branchId,
          'p_date': DateTime(day.year, day.month, day.day).toIso8601String().substring(0, 10),
          'p_counted_cash_paise': countedCash.paise,
          'p_note': note,
        },
      ),
    );
    return _cashUp(row as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------- messaging

  @override
  Future<List<MessageTemplate>> messageTemplates() async {
    final rows = await db.from('message_templates').select().eq('org_id', ctx.orgId);
    final templates = [
      for (final r in rows)
        MessageTemplate(
          id: r['id'] as String,
          kind: MessageKind.fromKey(r['key'] as String),
          waTemplateName: r['wa_template_name'] as String,
          language: r['language'] as String,
          body: r['body_preview'] as String,
          active: r['active'] as bool,
          smsTemplateId: r['sms_template_id'] as String?,
          smsBody: r['sms_body'] as String?,
        ),
    ]..sort(compareTemplates);
    return templates;
  }

  @override
  Future<MessageTemplate> saveMessageTemplate(MessageTemplate template) async {
    final problem = templateProblem(template);
    if (problem != null) throw ArgumentError(problem);
    await _moneyWrite(
      () => db
          .from('message_templates')
          .update({
            'wa_template_name': template.waTemplateName,
            'body_preview': template.body,
            'active': template.active,
            'sms_template_id': template.smsTemplateId,
            'sms_body': template.smsBody,
          })
          .eq('id', template.id),
    );
    return template;
  }

  @override
  Future<MessageStatus> queueMessage({
    required String patientId,
    required MessageKind kind,
    String? relatedType,
    String? relatedId,
  }) async {
    try {
      final row = await db.rpc(
        'queue_message',
        params: {
          'p_patient': patientId,
          'p_key': kind.key,
          'p_related_type': relatedType,
          'p_related_id': relatedId,
        },
      ) as Map<String, dynamic>;
      return _enumFromSnake(MessageStatus.values, row['status'] as String);
    } on PostgrestException catch (e) {
      if (e.code == '22000' || e.code == '42501') throw StateError(e.message);
      rethrow;
    }
  }

  @override
  Future<List<MessageLogEntry>> messageLog({String? patientId}) async {
    var q = db.from('message_log').select();
    if (patientId != null) q = q.eq('patient_id', patientId);
    final rows = await q.order('created_at', ascending: false).limit(200);
    return [
      for (final r in rows)
        MessageLogEntry(
          id: r['id'] as String,
          patientId: r['patient_id'] as String?,
          kind: MessageKind.fromKey(r['template_key'] as String),
          status: _enumFromSnake(MessageStatus.values, r['status'] as String),
          toPhone: r['to_phone'] as String,
          createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
          error: r['error'] as String?,
          channel: r['channel'] == 'sms' ? MessageChannel.sms : MessageChannel.whatsapp,
          fallbackFor: r['fallback_for'] as String?,
        ),
    ];
  }

  // ----------------------------------------------------------- reports, audit

  @override
  Future<ReportInput> reportInput(ReportPeriod period) async {
    final from = period.from.toUtc().toIso8601String();
    final to = period.end.toUtc().toIso8601String();
    final fromDate = isoDate(period.from);
    final toDate = isoDate(period.to);

    final appointments = appointmentsBetween(period.from, period.end);
    final invoiceRows = db
        .from('invoices')
        .select(_invoiceCols)
        .eq('branch_id', ctx.branchId)
        .gte('invoice_date', fromDate)
        .lte('invoice_date', toDate)
        .limit(5000);
    final paymentRows = db
        .from('payments')
        .select('*, refunds(amount_paise)')
        .eq('branch_id', ctx.branchId)
        .gte('received_at', from)
        .lt('received_at', to)
        .limit(10000);
    final refundRows = db
        .from('refunds')
        .select('*, payments!inner(branch_id)')
        .eq('payments.branch_id', ctx.branchId)
        .gte('created_at', from)
        .lt('created_at', to);
    final planRows = db
        .from('treatment_plans')
        .select('*, plan_items(*), treatment_plan_versions(version, total_paise)')
        .eq('branch_id', ctx.branchId)
        .gte('presented_at', from)
        .lt('presented_at', to);
    final recallRows = db
        .from('recalls')
        .select('*, patients!inner(full_name, phone, home_branch_id)')
        .gte('due_date', fromDate)
        .lte('due_date', toDate);
    // Server-side balances: every invoice of the branch with something still due.
    final openRows = db
        .from('invoice_balances_v')
        .select()
        .eq('branch_id', ctx.branchId)
        .gt('outstanding_paise', 0)
        .limit(5000);

    final (appts, invoices, pays, refs, plans, recalls, open, chairCount) = await (
      appointments,
      invoiceRows,
      paymentRows,
      refundRows,
      planRows,
      recallRows,
      openRows,
      chairs().then((c) => c.length),
    ).wait;

    final openIds = [for (final r in open) r['id'] as String];
    final openInvoices = openIds.isEmpty
        ? const <Invoice>[]
        : (await db.from('invoices').select(_invoiceCols).inFilter('id', openIds)).map(_invoice).toList();
    final byId = {for (final r in open) r['id'] as String: r};

    return ReportInput(
      period: period,
      appointments: appts,
      invoices: invoices.map(_invoice).toList(),
      payments: pays.map(_payment).toList(),
      refunds: [
        for (final r in refs)
          Refund(
            id: r['id'] as String,
            paymentId: r['payment_id'] as String,
            amount: Money(r['amount_paise'] as int),
            method: _enumFromSnake(PaymentMethod.values, r['method'] as String),
            reason: r['reason'] as String,
            at: DateTime.parse(r['created_at'] as String).toLocal(),
          ),
      ],
      plans: [
        for (final r in plans)
          () {
            final plan = _plan(r);
            final versions = (r['treatment_plan_versions'] as List? ?? const []).cast<Map<String, dynamic>>();
            final current = versions.where((v) => v['version'] == plan.version).firstOrNull;
            final accepted = plan.isAccepted || plan.status == PlanStatus.completed;
            return PlanOutcome(
              status: plan.status,
              presentedAt: DateTime.parse(r['presented_at'] as String).toLocal(),
              value: Money((current?['total_paise'] as int?) ?? 0),
              acceptedValue: accepted ? plan.estimate().total : Money.none,
            );
          }(),
      ],
      recalls: [
        for (final r in recalls)
          if ((r['patients'] as Map)['home_branch_id'] == null ||
              (r['patients'] as Map)['home_branch_id'] == ctx.branchId)
            Recall(
              id: r['id'] as String,
              patientId: r['patient_id'] as String,
              patientName: (r['patients'] as Map)['full_name'] as String,
              reason: r['reason'] as String,
              dueDate: DateTime.parse(r['due_date'] as String),
              status: RecallStatus.values.byName(r['status'] as String),
            ),
      ],
      chairCount: chairCount == 0 ? 1 : chairCount,
      hours: ctx.hours,
      balances: [
        for (final i in openInvoices)
          InvoiceBalance(
            invoice: i,
            paid: Money(byId[i.id]!['paid_paise'] as int),
            credited: Money(byId[i.id]!['credited_paise'] as int),
          ),
      ],
    );
  }

  @override
  Future<List<AuditEntry>> auditLog({String? tableName, String? patientId, DateTime? before, int limit = 100}) async {
    if (ctx.role != 'owner') throw StateError('Only the clinic owner can see the audit log');
    var q = db.from('audit_log').select().eq('org_id', ctx.orgId);
    if (tableName != null) q = q.eq('table_name', tableName);
    if (patientId != null) q = q.eq('patient_id', patientId);
    if (before != null) q = q.lt('at', before.toUtc().toIso8601String());
    final rows = await q.order('at', ascending: false).limit(limit);

    final actorIds = {for (final r in rows) ?r['actor'] as String?};
    final patientIds = {for (final r in rows) ?r['patient_id'] as String?};
    final staff = actorIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await db
              .from('staff_members')
              .select('user_id, display_name')
              .eq('org_id', ctx.orgId)
              .inFilter('user_id', actorIds.toList());
    final patients = patientIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await db.from('patients').select('id, full_name').inFilter('id', patientIds.toList());
    final names = {for (final s in staff) s['user_id'] as String: s['display_name'] as String};
    final patientNames = {for (final p in patients) p['id'] as String: p['full_name'] as String};

    return [
      for (final r in rows)
        AuditEntry(
          id: '${r['id']}',
          at: DateTime.parse(r['at'] as String).toLocal(),
          action: AuditAction.values.byName(r['action'] as String),
          tableName: r['table_name'] as String,
          rowId: r['row_id'] as String?,
          patientId: r['patient_id'] as String?,
          patientName: patientNames[r['patient_id']],
          actorName: r['actor'] == null ? null : (names[r['actor']] ?? 'Former staff member'),
          changed: {
            for (final e in ((r['changed'] as Map?) ?? const {}).entries)
              e.key as String: ((e.value as Map)['old'], (e.value as Map)['new']),
          },
          row: (r['row_data'] as Map?)?.cast<String, Object?>(),
        ),
    ];
  }

  @override
  Future<void> logFileUse(AuditAction action, String table, String rowId) async {
    await db.rpc('log_file_use', params: {'p_action': action.name, 'p_table': table, 'p_row': rowId});
  }

  @override
  Future<void> logReportExport(ReportPeriod period) async {
    await db.rpc(
      'log_file_use',
      params: {
        'p_action': 'export',
        'p_table': 'reports',
        'p_row': ctx.branchId,
        'p_from': isoDate(period.from),
        'p_to': isoDate(period.to),
      },
    );
  }

  // ------------------------------------------------------- patient requests

  @override
  Future<List<PatientRequest>> patientRequests({String? patientId}) async {
    if (ctx.role != 'owner' && ctx.role != 'manager') {
      throw StateError('Only owners and managers can see patients\' requests');
    }
    var q = db
        .from('patient_requests')
        .select(
          '*, patients(full_name), '
          'recorded:staff_members!patient_requests_recorded_by_fkey(display_name), '
          'closed:staff_members!patient_requests_closed_by_fkey(display_name)',
        )
        .eq('org_id', ctx.orgId);
    if (patientId != null) q = q.eq('patient_id', patientId);
    final rows = await q.order('received_on', ascending: false).limit(500);
    return [
      for (final r in rows)
        PatientRequest(
          id: r['id'] as String,
          patientId: r['patient_id'] as String,
          patientName: (r['patients'] as Map?)?['full_name'] as String?,
          kind: PatientRequestKind.fromKey(r['kind'] as String),
          details: r['details'] as String?,
          receivedOn: DateTime.parse(r['received_on'] as String),
          dueOn: DateTime.parse(r['due_on'] as String),
          status: PatientRequestStatus.values.byName(r['status'] as String),
          outcome: r['outcome'] as String?,
          recordedBy: (r['recorded'] as Map?)?['display_name'] as String?,
          closedBy: (r['closed'] as Map?)?['display_name'] as String?,
          closedAt: r['closed_at'] == null ? null : DateTime.parse(r['closed_at'] as String).toLocal(),
        ),
    ]..sort(PatientRequest.byUrgency);
  }

  @override
  Future<void> recordPatientRequest({
    required String patientId,
    required PatientRequestKind kind,
    String? details,
    DateTime? receivedOn,
  }) => _dbRules(() async {
    await db.rpc(
      'record_patient_request',
      params: {
        'p_patient': patientId,
        'p_kind': kind.key,
        'p_details': details,
        'p_received_on': receivedOn == null ? null : isoDate(receivedOn),
      },
    );
  });

  @override
  Future<void> closePatientRequest(String id, {required bool done, required String outcome}) => _dbRules(() async {
    await db.rpc(
      'close_patient_request',
      params: {'p_request': id, 'p_status': done ? 'done' : 'refused', 'p_outcome': outcome},
    );
  });

  @override
  Future<Map<String, Object?>> exportPatient(String patientId) => _dbRules(() async {
    final data = await db.rpc('export_patient', params: {'p_patient': patientId});
    return (data as Map).cast<String, Object?>();
  });

  // ------------------------------------------------- the clinic's own accounts

  @override
  Future<List<ClinicAccount>> clinicAccounts() async {
    final rows = await db.from('clinic_accounts').select('provider, settings, keys_changed_at, updated_by').eq('org_id', ctx.orgId);
    return [
      for (final r in rows)
        ClinicAccount(
          provider: AccountProvider.fromKey(r['provider'] as String),
          settings: (r['settings'] as Map).cast<String, Object?>(),
          keysChangedAt: DateTime.parse(r['keys_changed_at'] as String),
          updatedBy: r['updated_by'] as String?,
        ),
    ];
  }

  @override
  Future<void> saveClinicAccount(AccountProvider provider, {required Map<String, Object?> settings, required Map<String, String> keys}) =>
      _dbRules(() async {
        try {
          await db.rpc(
            'save_clinic_account',
            params: {'p_branch': ctx.branchId, 'p_provider': provider.key, 'p_settings': settings, 'p_keys': keys},
          );
        } on PostgrestException catch (e) {
          if (e.code == '22023') throw StateError(e.message);
          rethrow;
        }
      });

  @override
  Future<void> removeClinicAccount(AccountProvider provider) => _dbRules(() async {
    await db.rpc('remove_clinic_account', params: {'p_branch': ctx.branchId, 'p_provider': provider.key});
  });

  @override
  String? webhookAddress(AccountProvider provider) =>
      provider.webhookAddress(supabaseUrl: AppConfig.supabaseUrl, orgId: ctx.orgId);

  // ------------------------------------------------- staff, chairs and hours

  StaffMember _staffMember(Map<String, dynamic> r) => StaffMember(
    id: r['id'] as String,
    name: r['display_name'] as String,
    role: r['role'] as String,
    registrationNumber: r['registration_number'] as String?,
    active: r['active'] as bool? ?? true,
  );

  static const _staffCols = 'id, display_name, role, registration_number, active';

  @override
  Future<List<StaffMember>> staff() async {
    final rows = await db.from('staff_members').select(_staffCols).eq('org_id', ctx.orgId).order('display_name');
    return [for (final r in rows) _staffMember(r)];
  }

  @override
  Future<StaffMember> updateStaff(StaffMember member) async {
    final everyone = await staff();
    final current = everyone.firstWhere(
      (s) => s.id == member.id,
      orElse: () => throw StateError('Staff member not found'),
    );
    final problem = staffChangeProblem(
      current: current,
      updated: member,
      meId: ctx.staffId,
      actorRole: ctx.role,
      everyone: everyone,
    );
    if (problem != null) throw StateError(problem);
    try {
      final row = await db
          .from('staff_members')
          .update({
            'display_name': member.name.trim(),
            'role': member.role,
            'registration_number': member.registrationNumber?.trim().isEmpty ?? true
                ? null
                : member.registrationNumber!.trim(),
            'active': member.active,
          })
          .eq('id', member.id)
          .eq('org_id', ctx.orgId)
          .select(_staffCols)
          .maybeSingle();
      if (row == null) throw StateError('You are not allowed to change this staff member.');
      return _staffMember(row);
    } on PostgrestException catch (e) {
      if (e.code == '22000' || e.code == '42501') throw StateError(e.message);
      rethrow;
    }
  }

  StaffInvite _invite(Map<String, dynamic> r) => StaffInvite(
    id: r['id'] as String,
    email: r['email'] as String,
    name: r['display_name'] as String,
    role: r['role'] as String,
    registrationNumber: r['registration_number'] as String?,
    createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    expiresAt: DateTime.parse(r['expires_at'] as String).toLocal(),
  );

  static const _inviteCols = 'id, email, display_name, role, registration_number, created_at, expires_at';

  @override
  Future<List<StaffInvite>> staffInvites() async {
    if (!canManageClinic(ctx.role)) return const [];
    final rows = await db
        .from('staff_invites')
        .select(_inviteCols)
        .eq('org_id', ctx.orgId)
        .isFilter('accepted_at', null)
        .isFilter('revoked_at', null)
        .order('created_at', ascending: false);
    return [for (final r in rows) _invite(r)];
  }

  @override
  Future<StaffInvite> inviteStaff({
    required String email,
    required String name,
    required String role,
    String? registrationNumber,
  }) async {
    final problem = inviteProblem(
      email: email,
      name: name,
      role: role,
      actorRole: ctx.role,
      openInvites: await staffInvites(),
    );
    if (problem != null) throw ArgumentError(problem);
    try {
      final row = await db
          .from('staff_invites')
          .insert({
            'org_id': ctx.orgId,
            'email': normaliseEmail(email),
            'display_name': name.trim(),
            'role': role,
            'registration_number': registrationNumber?.trim().isEmpty ?? true ? null : registrationNumber!.trim(),
            'invited_by': ctx.staffId,
          })
          .select(_inviteCols)
          .single();
      return _invite(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw ArgumentError('${normaliseEmail(email)} already has an invitation waiting.');
      if (e.code == '42501' || e.code == '23514') throw ArgumentError(e.message);
      rethrow;
    }
  }

  @override
  Future<void> revokeInvite(String id) async {
    try {
      await db
          .from('staff_invites')
          .update({'revoked_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', id)
          .eq('org_id', ctx.orgId);
    } on PostgrestException catch (e) {
      if (e.code == '22000' || e.code == '42501') throw StateError(e.message);
      rethrow;
    }
  }

  @override
  Future<List<Chair>> allChairs() async {
    final rows = await db.from('chairs').select('id, name, active').eq('branch_id', ctx.branchId).order('name');
    return [for (final r in rows) Chair(id: r['id'] as String, name: r['name'] as String, active: r['active'] as bool)];
  }

  @override
  Future<Chair> saveChair(Chair chair) async {
    if (!canManageClinic(ctx.role)) throw StateError('Only an owner or a manager can change chairs.');
    final problem = chairNameProblem(chair.name, await allChairs(), exceptId: chair.id);
    if (problem != null) throw ArgumentError(problem);
    try {
      final values = {'name': chair.name.trim(), 'active': chair.active};
      final row = chair.id.isEmpty
          ? await db
                .from('chairs')
                .insert({...values, 'org_id': ctx.orgId, 'branch_id': ctx.branchId})
                .select('id, name, active')
                .single()
          : await db
                .from('chairs')
                .update(values)
                .eq('id', chair.id)
                .eq('branch_id', ctx.branchId)
                .select('id, name, active')
                .single();
      return Chair(id: row['id'] as String, name: row['name'] as String, active: row['active'] as bool);
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw ArgumentError('There is already a chair called ${chair.name.trim()}.');
      if (e.code == '22000' || e.code == '42501') throw StateError(e.message);
      rethrow;
    }
  }

  @override
  Future<ClinicHours> saveHours(ClinicHours hours) async {
    if (!canManageClinic(ctx.role)) throw StateError('Only an owner or a manager can change opening hours.');
    final problems = hours.problems();
    if (problems.isNotEmpty) throw ArgumentError(problems.join(' '));
    try {
      await db.from('branches').update({'opening_hours': hours.toJson()}).eq('id', ctx.branchId);
    } on PostgrestException catch (e) {
      if (e.code == '23514') throw ArgumentError('These opening hours are not valid.');
      rethrow;
    }
    return _hours = hours;
  }
}
