import 'dart:convert';
import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'offline/codec.dart';
import 'repository.dart';
import 'telugu_drafts.dart';

/// In-memory data for demos, dentist interviews and widget tests.
/// Behaviour mirrors the database rules (chair conflicts, recalls on completion).
class DemoRepository implements ClinicRepository {
  DemoRepository({DateTime? today}) : _today = today ?? DateTime.now(), _fixedClock = today != null {
    _seed();
  }

  final DateTime _today;
  final bool _fixedClock;

  /// The demo's current time (frozen at [_today] in tests).
  DateTime get _now => _fixedClock ? _today : DateTime.now();
  final _patients = <String, Patient>{};
  final _consents = <String, List<ConsentRecord>>{}; // oldest first
  final _appointments = <String, Appointment>{};
  final _findings = <String, List<ToothFinding>>{};
  final _plans = <String, TreatmentPlan>{}; // plan id -> plan, in creation order
  final _planPatient = <String, String>{}; // plan id -> patient id
  final _versions = <(String, int), PlanVersion>{};
  final _decisions = <String, PlanDecision>{}; // plan id -> latest decision
  final _signatures = <String, String>{}; // storage path -> SVG
  final _invoices = <String, Invoice>{};
  final _invoiceSeq = <int, int>{}; // financial year start -> last number
  final _payments = <String, Payment>{};
  final _refunds = <String, Refund>{};
  final _creditNotes = <String, CreditNote>{};
  final _creditSeq = <int, int>{};
  final _cashUps = <DateTime, CashUp>{};
  final _templates = {
    for (final t in [...defaultTemplates, ...teluguTemplates]) (t.kind, t.language): t,
  };
  final _messages = <MessageLogEntry>[];
  final _messageVars = <String, Map<String, String>>{}; // message id -> values
  final _audit = <AuditEntry>[];
  final _requests = <PatientRequest>[];

  /// The demo user's role; only owners may read the audit log.
  var role = 'owner';

  /// Patients who replied STOP on WhatsApp.
  final optedOut = <String>{};
  var _profile = const ClinicProfile(
    clinicName: 'Dantara Demo Dental Clinic',
    branchName: 'Indiranagar',
    address: '100 Feet Road, Indiranagar, Bengaluru 560038',
    phone: '080 4000 0000',
    stateCode: '29',
    invoicePrefix: 'DEMO',
  );
  final _recalls = <String, Recall>{};
  final _recallProcedure = <String, String>{}; // recall id -> procedure id
  final _recallAppointment = <String, String>{}; // recall id -> appointment id
  final _waitlist = <String, WaitlistEntry>{};
  final _procedures = {for (final p in defaultCatalogue) p.id: p.copyWith(translations: teluguDraft(p.code))};
  final _encounters = <String, Encounter>{};
  final _prescriptions = <String, Prescription>{};
  final _attachments = <String, Attachment>{};
  final _files = <String, Uint8List>{};
  final _thumbnails = <String, Uint8List>{};

  /// Sample files loaded from the app's assets when first opened.
  final _demoAssets = <String, String>{};

  /// 1×1 PNG used as a stand-in image in demo mode.
  static final samplePng = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );
  var _seq = 0;

  String _id(String prefix) => '$prefix-${++_seq}';
  String _nextCode() => 'P${(_patients.length + 1).toString().padLeft(4, '0')}';
  DateTime _day(int offset, [int h = 0, int m = 0]) => DateTime(_today.year, _today.month, _today.day + offset, h, m);

  static const chairList = [
    Chair(id: 'c1', name: 'Chair 1'),
    Chair(id: 'c2', name: 'Chair 2'),
    Chair(id: 'c3', name: 'Chair 3'),
  ];
  static const dentistList = [
    StaffMember(id: 'd1', name: 'Dr. Kavya Rao', role: 'owner', registrationNumber: 'A-12345'),
    StaffMember(id: 'd2', name: 'Dr. Arjun Shetty', role: 'dentist', registrationNumber: 'A-67890'),
  ];

  final _chairs = {for (final c in chairList) c.id: c};
  final _staff = {
    for (final s in [...dentistList, const StaffMember(id: 's1', name: 'Lakshmi N', role: 'front_desk')]) s.id: s,
  };
  final _invites = <String, StaffInvite>{};
  var _hours = const ClinicHours();

  static const defaultCatalogue = [
    Procedure(
      id: 'p-cons',
      code: 'CONS',
      name: 'Consultation & examination',
      category: 'diagnostic',
      price: Money(50000),
      minutes: 15,
      toothLevel: false,
    ),
    Procedure(
      id: 'p-scl',
      code: 'SCL',
      name: 'Scaling & polishing',
      category: 'preventive',
      price: Money(150000),
      followUpDays: 180,
      toothLevel: false,
    ),
    Procedure(
      id: 'p-cmp',
      code: 'CMP',
      name: 'Composite filling',
      category: 'restorative',
      price: Money(200000),
      minutes: 45,
    ),
    Procedure(
      id: 'p-rct',
      code: 'RCT',
      name: 'Root canal treatment',
      category: 'endodontic',
      price: Money(600000),
      minutes: 60,
      followUpDays: 14,
      aftercare:
          'Do not eat until the numbness wears off.\n'
          'Avoid chewing hard food on this tooth until the crown or final filling is done.\n'
          'Mild soreness for a few days is normal.\n'
          'Call the clinic if the temporary filling falls out, or if you have swelling or severe pain.',
    ),
    Procedure(
      id: 'p-zrc',
      code: 'ZRC',
      name: 'Zirconia crown',
      category: 'prosthodontic',
      price: Money(1200000),
      minutes: 45,
    ),
    Procedure(
      id: 'p-ext',
      code: 'EXT',
      name: 'Simple extraction',
      category: 'surgical',
      price: Money(100000),
      followUpDays: 7,
      aftercare:
          'Keep biting on the gauze for 30–45 minutes, then remove it gently.\n'
          'Do not spit, rinse or use a straw for 24 hours.\n'
          'Eat soft, cool food today and chew on the other side.\n'
          'From tomorrow, rinse gently with warm salt water after meals.\n'
          'Call the clinic if bleeding is heavy, or if pain or swelling gets worse after 3 days.',
    ),
    Procedure(
      id: 'p-imp',
      code: 'IMP',
      name: 'Implant (fixture + abutment)',
      category: 'implant',
      price: Money(3000000),
      minutes: 90,
      followUpDays: 90,
    ),
    Procedure(
      id: 'p-orth',
      code: 'ORTH',
      name: 'Orthodontic adjustment visit',
      category: 'orthodontic',
      price: Money(100000),
      minutes: 20,
      followUpDays: 30,
      toothLevel: false,
    ),
    Procedure(
      id: 'p-wht',
      code: 'WHT',
      name: 'Teeth whitening (cosmetic)',
      category: 'cosmetic',
      price: Money(1000000),
      minutes: 60,
      toothLevel: false,
      tax: TaxProfile.taxable(rateBps: 1800, code: '999722'),
    ),
  ];

  void _seed() {
    final people = [
      (
        'Asha Rao',
        '9876543210',
        Gender.female,
        34,
        [const MedicalAlert(kind: 'allergy', description: 'Penicillin', severity: 'high')],
      ),
      (
        'Rahul Mehta',
        '9811122233',
        Gender.male,
        41,
        [const MedicalAlert(kind: 'condition', description: 'Type 2 diabetes')],
      ),
      ('Fatima Sheikh', '9900011122', Gender.female, 8, <MedicalAlert>[]),
      (
        'Venkat Iyer',
        '9845098450',
        Gender.male,
        67,
        [const MedicalAlert(kind: 'medication', description: 'Aspirin (blood thinner)', severity: 'high')],
      ),
      ('Priya Nair', '9886612345', Gender.female, 29, <MedicalAlert>[]),
    ];
    for (final (name, phone, gender, age, alerts) in people) {
      final id = _id('pt');
      _patients[id] = Patient(
        id: id,
        code: _nextCode(),
        fullName: name,
        phone: phone,
        gender: gender,
        ageAtRegistration: age,
        registeredOn: _today,
        alerts: alerts,
        whatsappConsent: true,
        // Registered before the SMS wording (v2), so no SMS until they agree again.
      );
    }
    final ids = _patients.keys.toList();

    void add(
      String pid,
      DateTime start,
      int chair,
      int dentist,
      String procId,
      AppointmentStatus status, {
      int? minutes,
    }) {
      final proc = _procedures[procId]!;
      final id = _id('ap');
      _appointments[id] = Appointment(
        id: id,
        patientId: pid,
        patientName: _patients[pid]!.fullName,
        startsAt: start,
        endsAt: start.add(Duration(minutes: minutes ?? 45)),
        chairId: chairList[chair].id,
        chairName: chairList[chair].name,
        dentistId: dentistList[dentist].id,
        dentistName: dentistList[dentist].name,
        procedureId: proc.id,
        procedureName: proc.name,
        status: status,
      );
    }

    add(ids[0], _day(0, 9, 30), 0, 0, 'p-rct', AppointmentStatus.completed);
    add(ids[1], _day(0, 10, 30), 0, 0, 'p-scl', AppointmentStatus.inChair);
    add(ids[2], _day(0, 10, 45), 1, 1, 'p-cons', AppointmentStatus.arrived);
    add(ids[3], _day(0, 11, 30), 0, 0, 'p-imp', AppointmentStatus.confirmed);
    add(ids[4], _day(0, 12, 30), 1, 1, 'p-cmp', AppointmentStatus.booked);
    add(ids[0], _day(1, 17, 0), 0, 0, 'p-zrc', AppointmentStatus.booked);
    add(ids[4], _day(2, 10, 0), 2, 1, 'p-orth', AppointmentStatus.confirmed, minutes: 20);
    add(ids[1], _day(3, 18, 0), 1, 0, 'p-cmp', AppointmentStatus.booked);

    void recall(String pid, String procId, int dueOffset, [RecallStatus status = RecallStatus.due]) {
      final id = _id('rc');
      final p = _patients[pid]!;
      _recalls[id] = Recall(
        id: id,
        patientId: pid,
        patientName: p.fullName,
        patientPhone: p.phone,
        reason: _procedures[procId]!.name,
        dueDate: _day(dueOffset),
        status: status,
      );
      _recallProcedure[id] = procId;
    }

    recall(ids[3], 'p-scl', -12);
    recall(ids[4], 'p-orth', 2, RecallStatus.messaged);
    recall(ids[2], 'p-scl', 25);

    final w = _id('wl');
    _waitlist[w] = WaitlistEntry(
      id: w,
      patientId: ids[3],
      patientName: _patients[ids[3]]!.fullName,
      procedureName: 'Scaling & polishing',
      note: 'Evenings only; call if a slot opens',
      createdAt: _day(-1, 18),
    );

    _findings[ids[0]] = [
      for (final f in [
        ToothFinding(tooth: Tooth(36), condition: ToothCondition.rootCanal, status: FindingStatus.completed),
        ToothFinding(
          tooth: Tooth(26),
          condition: ToothCondition.caries,
          surfaces: {ToothSurface.mesial, ToothSurface.occlusal},
        ),
        ToothFinding(tooth: Tooth(18), condition: ToothCondition.missing),
        ToothFinding(tooth: Tooth(46), condition: ToothCondition.restoration, surfaces: {ToothSurface.occlusal}),
      ])
        _withId(f),
    ];
    final enc = _id('en');
    _encounters[enc] = Encounter(
      id: enc,
      patientId: ids[0],
      date: _day(0, 9, 30),
      dentistId: 'd1',
      dentistName: 'Dr. Kavya Rao',
      chiefComplaint: 'Pain in lower left back tooth for 3 days',
      diagnosis: 'Irreversible pulpitis',
      treatmentDone: 'RCT 36 completed: access, BMP, obturation',
      materialsUsed: 'Lignocaine 2% with adrenaline 1.8 ml, GP points, AH Plus sealer',
      nextVisitPlan: 'Zirconia crown on 36',
      bloodPressure: '124/82',
      signedAt: _day(0, 10, 20),
    );
    final rx = _id('rx');
    _prescriptions[rx] = Prescription(
      id: rx,
      patientId: ids[0],
      encounterId: enc,
      date: _day(0, 10, 20),
      prescriberName: 'Dr. Kavya Rao',
      prescriberRegistration: 'A-12345',
      items: [drugTemplates[7], drugTemplates[2]],
    );
    void file(String name, AttachmentKind kind, DateTime at, String caption, int size, {List<Tooth> teeth = const []}) {
      final id = _id('at');
      _attachments[id] = Attachment(
        id: id,
        patientId: ids[0],
        kind: kind,
        fileName: name,
        mimeType: mimeFromFileName(name),
        createdAt: at,
        teeth: teeth,
        caption: caption,
        encounterId: kind == AttachmentKind.iopa ? enc : null,
        sizeBytes: size,
      );
      _demoAssets[id] = 'assets/demo/$name';
    }

    file(
      'iopa-36-postop.jpg',
      AttachmentKind.iopa,
      _day(0, 10, 15),
      'After root canal (sample)',
      32529,
      teeth: [Tooth(36)],
    );
    file(
      'iopa-36-preop.jpg',
      AttachmentKind.iopa,
      _day(0, 9, 35),
      'Before root canal (sample)',
      33040,
      teeth: [Tooth(36)],
    );
    file('sample-blood-report.pdf', AttachmentKind.document, _day(-34, 16, 5), 'Blood report (sample)', 2914);
    // The RCT was planned, accepted and done today; it is ready to bill.
    final rctPlan = _id('tp');
    _planPatient[rctPlan] = ids[0];
    _plans[rctPlan] = TreatmentPlan(
      id: rctPlan,
      title: 'Root canal 36',
      version: 1,
      status: PlanStatus.completed,
      items: [
        PlanItem(
          id: _id('pi'),
          procedureCode: 'RCT',
          description: 'Root canal treatment',
          tooth: Tooth(36),
          price: const Money(600000),
          chairMinutes: 60,
          status: PlanItemStatus.completed,
        ),
      ],
    );
    final shown = _plans[rctPlan]!.copyWith(
      status: PlanStatus.presented,
      items: [for (final i in _plans[rctPlan]!.items) i.copyWith(status: PlanItemStatus.planned)],
    );
    _versions[(rctPlan, 1)] = PlanVersion(
      planId: rctPlan,
      version: 1,
      plan: shown,
      supply: SupplyType.intraState,
      createdAt: _day(-3, 11),
    );
    final sigPath = 'demo/${ids[0]}/plan-$rctPlan-v1.svg';
    _signatures[sigPath] =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 100" width="300" height="100">'
        '<path d="M20 70L60 30L90 75L130 25L170 70L210 40L260 60" fill="none" stroke="#000" stroke-width="2.5"/></svg>';
    _decisions[rctPlan] = decidePlan(shown, at: _day(-3, 11, 20)).signed(name: 'Asha Rao', signaturePath: sigPath);
    // The crown and a filling are planned but not yet shown to her.
    final draft = _id('tp');
    _planPatient[draft] = ids[0];
    _plans[draft] = TreatmentPlan(
      id: draft,
      items: [
        PlanItem(
          id: _id('pi'),
          procedureCode: 'ZRC',
          description: 'Zirconia crown',
          tooth: Tooth(36),
          price: const Money(1200000),
        ),
        PlanItem(
          id: _id('pi'),
          procedureCode: 'CMP',
          description: 'Composite filling',
          tooth: Tooth(26),
          surfaces: {ToothSurface.mesial, ToothSurface.occlusal},
          price: const Money(200000),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- patients

  @override
  Future<List<Patient>> searchPatients(String query) async {
    final q = query.trim().toLowerCase();
    final all = _patients.values.toList()..sort((a, b) => a.fullName.compareTo(b.fullName));
    if (q.isEmpty) return all;
    return all
        .where((p) => p.fullName.toLowerCase().contains(q) || p.phone.contains(q) || p.code.toLowerCase() == q)
        .toList();
  }

  @override
  Future<Patient> getPatient(String id) async => _patients[id] ?? (throw StateError('Patient $id not found'));

  @override
  Future<Patient> registerPatient(NewPatient p, RegistrationConsent consent) async {
    if (!consent.dataProcessing) {
      throw ArgumentError('Consent to process health data is required to register a patient');
    }
    final id = _id('pt');
    final patient = Patient(
      id: id,
      code: _nextCode(),
      fullName: p.fullName.trim(),
      phone: p.phone.trim(),
      gender: p.gender,
      dateOfBirth: p.dateOfBirth,
      ageAtRegistration: p.ageYears,
      registeredOn: _today,
      email: p.email,
      alerts: p.alerts,
      whatsappConsent: consent.whatsapp,
      smsConsent: consent.whatsapp && consent.messagesVersion != 'v1',
      language: p.language,
    );
    _patients[id] = patient;
    return patient;
  }

  @override
  Future<void> setPatientLanguage(String patientId, String language) async =>
      _patients[patientId] = (await getPatient(patientId)).copyWith(language: language);

  List<ConsentRecord> _consentsOf(String patientId) => _consents[patientId] ??= () {
    final p = _patients[patientId]!;
    final at = p.registeredOn ?? _today;
    return [
      ConsentRecord(purpose: 'data_processing', version: 'v1', grantedAt: at),
      if (p.whatsappConsent)
        ConsentRecord(purpose: 'whatsapp_messages', version: p.smsConsent ? 'v2' : 'v1', grantedAt: at),
    ];
  }();

  @override
  Future<List<ConsentRecord>> consents(String patientId) async => [..._consentsOf(patientId).reversed];

  void _setConsents(String patientId, List<ConsentRecord> list) {
    _consents[patientId] = list;
    bool active(String purpose, {bool sms = false}) =>
        list.any((c) => c.purpose == purpose && c.isActive && !(sms && c.version == 'v1'));
    _patients[patientId] = _patients[patientId]!.copyWith(
      whatsappConsent: active('whatsapp_messages'),
      smsConsent: active('whatsapp_messages', sms: true),
      dataConsentWithdrawn: !active('data_processing'),
    );
  }

  @override
  Future<void> recordConsent(String patientId, String purpose, String version) async {
    if (!canManageConsent(role)) throw StateError('Your role cannot change consent.');
    _setConsents(patientId, [
      ..._consentsOf(patientId),
      ConsentRecord(purpose: purpose, version: version, grantedAt: _now),
    ]);
    _log(AuditAction.insert, 'consents', null, patientId);
  }

  @override
  Future<void> withdrawConsent(String patientId, String purpose) async {
    if (!canManageConsent(role)) throw StateError('Your role cannot change consent.');
    _setConsents(patientId, [
      for (final c in _consentsOf(patientId))
        c.isActive && (c.purpose == purpose || (purpose == 'data_processing' && c.purpose == 'whatsapp_messages'))
            ? ConsentRecord(purpose: c.purpose, version: c.version, grantedAt: c.grantedAt, withdrawnAt: _now)
            : c,
    ]);
    _log(AuditAction.update, 'consents', null, patientId, changed: {'withdrawn_at': (null, isoDate(_now))});
  }

  // ------------------------------------------------------------ scheduling

  @override
  ClinicHours get hours => _hours;

  @override
  Future<List<Chair>> chairs() async =>
      _chairs.values.where((c) => c.active).toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<List<StaffMember>> dentists() async =>
      _staff.values.where((s) => s.active && (s.role == 'dentist' || s.role == 'owner')).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<List<Appointment>> appointmentsOn(DateTime day) =>
      appointmentsBetween(DateTime(day.year, day.month, day.day), DateTime(day.year, day.month, day.day + 1));

  @override
  Future<List<Appointment>> appointmentsBetween(DateTime from, DateTime to) async =>
      _appointments.values.where((a) => !a.startsAt.isBefore(from) && a.startsAt.isBefore(to)).toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

  void _checkFree(String chairId, DateTime start, DateTime end, {String? excludeId}) {
    final clash = findChairConflict(
      _appointments.values,
      chairId: chairId,
      start: start,
      end: end,
      excludeId: excludeId,
    );
    if (clash != null) throw SlotConflictException(clash);
  }

  @override
  Future<Appointment> book(NewAppointment n) async {
    _checkFree(n.chair.id, n.startsAt, n.endsAt);
    final id = _id('ap');
    final a = Appointment(
      id: id,
      patientId: n.patientId,
      patientName: (await getPatient(n.patientId)).fullName,
      startsAt: n.startsAt,
      endsAt: n.endsAt,
      status: n.status,
      chairId: n.chair.id,
      chairName: n.chair.name,
      dentistId: n.dentist?.id,
      dentistName: n.dentist?.name,
      procedureId: n.procedure?.id,
      procedureName: n.procedure?.name,
      source: n.source,
      notes: n.notes,
    );
    _appointments[id] = a;
    if (n.recallId case final r?) {
      _recalls[r] = _recalls[r]!.withStatus(RecallStatus.booked);
      _recallAppointment[r] = id;
    }
    return a;
  }

  @override
  Future<Appointment> reschedule(Appointment a, DateTime start, Chair chair) async {
    if (a.status.isTerminal) throw StateError('A ${a.status.name} appointment cannot be moved');
    final moved = a.movedTo(start, chair: chair);
    _checkFree(chair.id, moved.startsAt, moved.endsAt, excludeId: a.id);
    _appointments[a.id] = moved;
    return moved;
  }

  @override
  Future<Appointment> setAppointmentStatus(Appointment a, AppointmentStatus next) async {
    final updated = (_appointments[a.id] ?? a).withStatus(next);
    _appointments[a.id] = updated;
    _log(
      AuditAction.update,
      'appointments',
      a.id,
      a.patientId,
      changed: {'status': (_snake(a.status.name), _snake(next.name))},
    );
    if (next == AppointmentStatus.completed) _onCompleted(updated);
    return updated;
  }

  /// Same rule as the `recall_on_completion` database trigger.
  void _onCompleted(Appointment a) {
    for (final e in _recallAppointment.entries.where((e) => e.value == a.id).toList()) {
      if (_recalls[e.key]?.status == RecallStatus.booked) {
        _recalls[e.key] = _recalls[e.key]!.withStatus(RecallStatus.done);
      }
    }
    final proc = _procedures[a.procedureId];
    final due = proc == null ? null : recallDueDate(a.endsAt, proc.followUpDays);
    if (due == null) return;
    final open = _recalls.entries.where(
      (e) => e.value.patientId == a.patientId && _recallProcedure[e.key] == proc!.id && e.value.isOpen,
    );
    final patient = _patients[a.patientId]!;
    final id = open.isEmpty ? _id('rc') : open.first.key;
    _recalls[id] = Recall(
      id: id,
      patientId: a.patientId,
      patientName: patient.fullName,
      patientPhone: patient.phone,
      reason: proc!.name,
      dueDate: due,
    );
    _recallProcedure[id] = proc.id;
  }

  // ------------------------------------------------------ waitlist & recalls

  @override
  Future<List<WaitlistEntry>> waitlist() async =>
      _waitlist.values.where((w) => w.resolvedAt == null).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<WaitlistEntry> addToWaitlist({required String patientId, Procedure? procedure, String? note}) async {
    final id = _id('wl');
    final entry = WaitlistEntry(
      id: id,
      patientId: patientId,
      patientName: (await getPatient(patientId)).fullName,
      procedureName: procedure?.name,
      note: note,
      createdAt: DateTime.now(),
    );
    _waitlist[id] = entry;
    return entry;
  }

  @override
  Future<void> resolveWaitlist(String id) async {
    final w = _waitlist[id]!;
    _waitlist[id] = WaitlistEntry(
      id: w.id,
      patientId: w.patientId,
      patientName: w.patientName,
      procedureName: w.procedureName,
      note: w.note,
      createdAt: w.createdAt,
      resolvedAt: DateTime.now(),
    );
  }

  @override
  Future<List<Recall>> recalls() async =>
      _recalls.values.where((r) => r.isOpen || r.status == RecallStatus.booked).toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

  @override
  Future<void> setRecallStatus(String id, RecallStatus status) async {
    _recalls[id] = _recalls[id]!.withStatus(status);
  }

  // -------------------------------------------------------------- catalogue

  @override
  Future<List<Procedure>> procedures() async => _procedures.values.toList();

  @override
  Future<Procedure> saveProcedure(Procedure p) async {
    if (_procedures.values.any((x) => x.code == p.code && x.id != p.id)) {
      throw ArgumentError('Procedure code ${p.code} is already used');
    }
    final saved = p.id.isEmpty
        ? Procedure(
            id: _id('p'),
            code: p.code,
            name: p.name,
            category: p.category,
            price: p.price,
            minutes: p.minutes,
            tax: p.tax,
            followUpDays: p.followUpDays,
            toothLevel: p.toothLevel,
            aftercare: p.aftercare,
            translations: p.translations.isEmpty ? teluguDraft(p.code) : p.translations,
          )
        : p;
    _procedures[saved.id] = saved;
    return saved;
  }

  // ---------------------------------------------------------------- clinical

  @override
  Future<List<ToothFinding>> findings(String patientId) async => List.of(_findings[patientId] ?? const []);

  ToothFinding _withId(ToothFinding f) => ToothFinding(
    id: f.id ?? _id('tf'),
    tooth: f.tooth,
    condition: f.condition,
    surfaces: f.surfaces,
    status: f.status,
    note: f.note,
  );

  @override
  Future<void> addFinding(String patientId, ToothFinding finding) async {
    _findings.putIfAbsent(patientId, () => []).add(_withId(finding));
  }

  @override
  Future<void> supersedeFinding(String patientId, ToothFinding finding) async {
    _findings[patientId]?.removeWhere((f) => f.id == finding.id);
  }

  @override
  Future<void> completePlanItem(String patientId, PlanItem item, {String? encounterId}) async {
    final plan = _planOf(item.id);
    final current = plan.items.firstWhere((x) => x.id == item.id);
    if (current.status == PlanItemStatus.completed) return;
    if (current.status == PlanItemStatus.declined) throw StateError('The patient declined this treatment');
    _plans[plan.id] = _completeIfDone(
      plan.copyWith(
        items: [for (final x in plan.items) x.id == item.id ? x.copyWith(status: PlanItemStatus.completed) : x],
      ),
    );
    final condition = conditionForProcedure(item.procedureCode);
    if (condition != null && item.tooth != null) {
      await addFinding(
        patientId,
        ToothFinding(
          tooth: item.tooth!,
          condition: condition,
          surfaces: condition.surfaceLevel ? item.surfaces : const {},
          status: FindingStatus.completed,
        ),
      );
    }
  }

  // ------------------------------------------------------- clinical records

  @override
  Future<ClinicProfile> clinicProfile() async => _profile;

  @override
  Future<StaffMember> me() async {
    final d = _staff['d1']!;
    return StaffMember(id: d.id, name: d.name, role: role, registrationNumber: d.registrationNumber);
  }

  @override
  Future<List<Encounter>> encounters(String patientId) async =>
      _encounters.values.where((e) => e.patientId == patientId).toList()..sort((a, b) => b.date.compareTo(a.date));

  @override
  Future<Encounter> encounter(String patientId, String encounterId) async =>
      _encounters[encounterId] ?? (throw StateError('Visit note not found'));

  @override
  Future<Encounter> saveEncounter(Encounter e) async {
    if (e.id.isNotEmpty && (_encounters[e.id]?.isSigned ?? false)) {
      throw StateError('A signed visit note cannot be changed; add an addendum.');
    }
    final saved = e.id.isEmpty
        ? Encounter(
            id: _id('en'),
            patientId: e.patientId,
            date: e.date,
            appointmentId: e.appointmentId,
            dentistId: e.dentistId,
            dentistName: e.dentistName,
            chiefComplaint: e.chiefComplaint,
            diagnosis: e.diagnosis,
            notes: e.notes,
            treatmentDone: e.treatmentDone,
            materialsUsed: e.materialsUsed,
            nextVisitPlan: e.nextVisitPlan,
            bloodPressure: e.bloodPressure,
          )
        : e;
    _encounters[saved.id] = saved;
    return saved;
  }

  @override
  Future<Encounter> signEncounter(Encounter e) async {
    final saved = await saveEncounter(e);
    if (signingRefusal(dentistId: saved.dentistId, me: await me()) case final refusal?) throw StateError(refusal);
    final signed = saved.sign(DateTime.now());
    _encounters[signed.id] = signed;
    _log(AuditAction.update, 'encounters', signed.id, signed.patientId, changed: {'status': ('draft', 'signed')});
    return signed;
  }

  @override
  Future<Encounter> addAddendum(Encounter e, String text) async {
    final current = _encounters[e.id]!;
    if (!current.isSigned) throw StateError('Edit the draft instead of adding an addendum.');
    final updated = current.copyWith(
      addenda: [
        ...current.addenda,
        Addendum(text: text.trim(), at: DateTime.now(), authorName: (await me()).name),
      ],
    );
    _encounters[e.id] = updated;
    return updated;
  }

  @override
  Future<List<Prescription>> prescriptions(String patientId) async =>
      _prescriptions.values.where((p) => p.patientId == patientId).toList()..sort((a, b) => b.date.compareTo(a.date));

  @override
  Future<Prescription> issuePrescription(Prescription p) async {
    if (p.items.isEmpty) throw ArgumentError('Add at least one medicine.');
    final doctor = await me();
    final id = _id('rx');
    final issued = Prescription(
      id: id,
      patientId: p.patientId,
      encounterId: p.encounterId,
      date: p.date,
      items: p.items,
      notes: p.notes,
      prescriberName: p.prescriberName ?? doctor.name,
      prescriberRegistration: p.prescriberRegistration ?? doctor.registrationNumber,
    );
    _prescriptions[id] = issued;
    return issued;
  }

  @override
  Future<List<Attachment>> attachments(String patientId) async =>
      _attachments.values.where((a) => a.patientId == patientId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Future<Attachment> uploadAttachment(NewAttachment n) async {
    final problem = attachmentProblem(fileName: n.fileName, sizeBytes: n.bytes.length);
    if (problem != null) throw ArgumentError(problem);
    final id = _id('at');
    final a = Attachment(
      id: id,
      patientId: n.patientId,
      kind: n.kind,
      fileName: n.fileName,
      mimeType: mimeFromFileName(n.fileName),
      createdAt: DateTime.now(),
      teeth: n.teeth,
      caption: n.caption,
      encounterId: n.encounterId,
      sizeBytes: n.bytes.length,
    );
    _attachments[id] = a;
    _files[id] = n.bytes;
    if (n.thumbnail case final small?) _thumbnails[id] = small;
    return a;
  }

  @override
  Future<Uint8List> attachmentBytes(Attachment a) async {
    if (_files[a.id] case final bytes?) return bytes;
    final asset = _demoAssets[a.id] ?? (throw StateError('File missing'));
    final data = await rootBundle.load(asset);
    return _files[a.id] = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Future<Uint8List?> attachmentThumbnail(Attachment a) async {
    if (_thumbnails[a.id] case final small?) return small;
    if (a.isImage || !_demoAssets.containsKey(a.id)) return null;
    final data = await rootBundle.load('${_demoAssets[a.id]}_thumb.png');
    return _thumbnails[a.id] = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  // ---------------------------------------------------------- treatment plans

  TreatmentPlan _planOf(String itemId) => _plans.values.firstWhere(
    (p) => p.items.any((i) => i.id == itemId),
    orElse: () => throw StateError('Plan item not found'),
  );

  TreatmentPlan _plan(String planId) => _plans[planId] ?? (throw StateError('Plan not found'));

  /// Same rule as the `complete_finished_plan` database trigger.
  TreatmentPlan _completeIfDone(TreatmentPlan p) =>
      p.isAccepted && !p.items.any((i) => i.status == PlanItemStatus.planned || i.status == PlanItemStatus.scheduled)
      ? p.copyWith(status: PlanStatus.completed)
      : p;

  @override
  Future<List<PlanItem>> planItems(String patientId) async => [
    for (final p in await plans(patientId))
      if (p.isEditable || p.isAccepted)
        for (final i in p.items)
          if (i.status != PlanItemStatus.declined) i,
  ];

  @override
  Future<void> addPlanItem(String patientId, PlanItem item) async {
    final open = (await plans(patientId)).where((p) => p.isEditable).firstOrNull;
    if (open == null) {
      final id = _id('tp');
      _planPatient[id] = patientId;
      _plans[id] = TreatmentPlan(id: id, items: [item]);
    } else {
      _plans[open.id] = open.edited(items: [...open.items, item]);
    }
  }

  @override
  Future<List<TreatmentPlan>> plans(String patientId) async => [
    for (final e in _plans.entries)
      if (_planPatient[e.key] == patientId) e.value,
  ].reversed.toList();

  @override
  Future<void> updatePlanItem(String planId, PlanItem item) async {
    if (item.problem case final problem?) throw ArgumentError(problem);
    final plan = _plan(planId);
    _plans[planId] = plan.edited(items: [for (final x in plan.items) x.id == item.id ? item : x]);
  }

  @override
  Future<void> removePlanItem(String planId, PlanItem item) async {
    final plan = _plan(planId);
    if (item.status != PlanItemStatus.planned) throw StateError('Only planned items can be removed');
    _plans[planId] = plan.edited(items: plan.items.where((x) => x.id != item.id).toList());
  }

  @override
  Future<void> setPlanDiscount(String planId, Money discount) async {
    if (discount.isNegative) throw ArgumentError('Discount cannot be negative');
    _plans[planId] = _plan(planId).edited(planDiscount: discount);
  }

  @override
  Future<PlanVersion> presentPlan(TreatmentPlan plan, {required SupplyType supply}) async {
    final current = _plan(plan.id);
    final presented = current.present();
    _plans[plan.id] = presented;
    return _versions.putIfAbsent((
      plan.id,
      presented.version,
    ), () => PlanVersion.of(presented, supply: supply, at: DateTime.now()));
  }

  @override
  Future<PlanVersion> planVersion(String planId, int version) async =>
      _versions[(planId, version)] ?? (throw StateError('Version $version not found'));

  @override
  Future<TreatmentPlan> recordPlanDecision(
    String patientId,
    PlanDecision decision, {
    String? signatureSvg,
    String consentVersion = 'v1',
  }) async {
    var d = decision;
    if (d.isAcceptance) {
      if (signatureSvg == null || (d.signedName?.trim().isEmpty ?? true)) {
        throw ArgumentError('The patient must sign to accept the plan');
      }
      final path = 'demo/$patientId/plan-${d.planId}-v${d.version}.svg';
      _signatures[path] = signatureSvg;
      d = d.signed(name: d.signedName!.trim(), signaturePath: path);
    }
    final updated = _completeIfDone(applyDecision(_plan(d.planId), d));
    _plans[d.planId] = updated;
    _decisions[d.planId] = d;
    _log(AuditAction.insert, 'plan_acceptances', d.planId, patientId);
    return updated;
  }

  @override
  Future<PlanDecision?> planDecision(String planId) async => _decisions[planId];

  @override
  Future<String?> signatureSvg(PlanDecision decision) async => _signatures[decision.signaturePath];

  // ------------------------------------------------------------------ billing

  @override
  Future<List<Invoice>> invoices({String? patientId}) async =>
      _invoices.values.where((i) => patientId == null || i.patientId == patientId).toList()
        ..sort((a, b) => b.number.compareTo(a.number));

  @override
  Future<Set<String>> billedPlanItemIds(String patientId) async => {
    for (final i in await invoices(patientId: patientId)) ...i.planItemIds,
  };

  @override
  Future<Invoice> issueInvoice(Invoice draft) async {
    final problem = invoiceProblem(
      draft,
      branchGstin: _profile.gstin,
      alreadyBilled: await billedPlanItemIds(draft.patientId),
    );
    if (problem != null) throw ArgumentError(problem);
    for (final itemId in draft.planItemIds) {
      final plan = _planOf(itemId);
      if (_planPatient[plan.id] != draft.patientId ||
          plan.items.firstWhere((i) => i.id == itemId).status != PlanItemStatus.completed) {
        throw ArgumentError('Only completed treatment for this patient can be billed');
      }
    }
    final fy = financialYear(draft.date).startYear;
    final seq = _invoiceSeq[fy] = (_invoiceSeq[fy] ?? 0) + 1;
    final issued = draft.issuedAs(
      id: _id('inv'),
      number: invoiceNumber(prefix: _profile.invoicePrefix, date: draft.date, sequence: seq),
    );
    _invoices[issued.id] = issued;
    _log(AuditAction.insert, 'invoices', issued.id, issued.patientId);
    return issued;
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
    final problem = clinicDetailsProblem(current: current, updated: updated, actorRole: role);
    if (problem != null) throw ArgumentError(problem);
    _log(
      AuditAction.update,
      'branches',
      'b1',
      null,
      changed: {
        if (updated.address != current.address) 'address': (current.address, updated.address),
        if (updated.phone != current.phone) 'phone': (current.phone, updated.phone),
      },
    );
    return _profile = updated;
  }

  var _twoStepRequired = false;
  final _twoStep = {'d1'};

  @override
  Future<bool> twoStepRequired() async => _twoStepRequired;

  @override
  Future<void> requireTwoStep(bool on) async {
    if (role != 'owner') throw StateError('Only an owner can change this.');
    _log(AuditAction.update, 'organizations', 'o1', null, changed: {'two_step_required': (_twoStepRequired, on)});
    _twoStepRequired = on;
  }

  @override
  Future<Set<String>> staffWithTwoStep() async => {..._twoStep};

  @override
  Future<void> resetTwoStep(String staffId) async {
    if (role != 'owner') throw StateError('Only an owner can do this.');
    if (!_twoStep.remove(staffId)) throw StateError('Two-step sign-in is not set up for this person.');
    _log(AuditAction.update, 'staff_members', staffId, null, changed: {'two_step_sign_in': ('on', 'reset')});
  }

  @override
  Future<ClinicProfile> saveBillingSettings({
    String? gstin,
    required String stateCode,
    required String invoicePrefix,
  }) async {
    final problem = billingSettingsProblem(gstin: gstin, stateCode: stateCode, invoicePrefix: invoicePrefix);
    if (problem != null) throw ArgumentError(problem);
    return _profile = _profile.withBilling(gstin: gstin, stateCode: stateCode, invoicePrefix: invoicePrefix);
  }

  // ----------------------------------------------------------------- payments

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Payment _withRefunds(Payment p) {
    final refunded = Money.sum(_refunds.values.where((r) => r.paymentId == p.id).map((r) => r.amount));
    return Payment(
      id: p.id,
      patientId: p.patientId,
      invoiceId: p.invoiceId,
      amount: p.amount,
      method: p.method,
      status: p.status,
      receivedAt: p.receivedAt,
      reference: p.reference,
      gateway: p.gateway,
      paymentUrl: p.paymentUrl,
      refunded: refunded,
      cashUpId: p.cashUpId,
    );
  }

  Future<InvoiceBalance> _balance(Invoice invoice) async => invoiceBalances(
    [invoice],
    await payments(patientId: invoice.patientId),
    await creditNotes(patientId: invoice.patientId),
  ).single;

  @override
  Future<List<Payment>> payments({String? patientId, DateTime? day}) async => _payments.values
      .where((p) => patientId == null || p.patientId == patientId)
      .where((p) => day == null || (_sameDay(p.receivedAt, day) && p.isCaptured))
      .map(_withRefunds)
      .toList()
      .reversed
      .toList();

  @override
  Future<List<Refund>> refunds({String? patientId, DateTime? day}) async => _refunds.values
      .where((r) => patientId == null || _payments[r.paymentId]!.patientId == patientId)
      .where((r) => day == null || _sameDay(r.at, day))
      .toList();

  @override
  Future<List<CreditNote>> creditNotes({String? patientId}) async =>
      _creditNotes.values.where((c) => patientId == null || _invoices[c.invoiceId]!.patientId == patientId).toList();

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
    final invoice = invoiceId == null ? null : _invoices[invoiceId];
    if (invoice != null && invoice.patientId != patientId) throw ArgumentError('That invoice belongs to someone else');
    final problem = paymentProblem(amount: amount, against: invoice == null ? null : await _balance(invoice));
    if (problem != null) throw ArgumentError(problem);
    final p = Payment(
      id: _id('pay'),
      patientId: patientId,
      invoiceId: invoiceId,
      amount: amount,
      method: method,
      receivedAt: _now,
      reference: reference?.trim().isEmpty ?? true ? null : reference!.trim(),
    );
    _payments[p.id] = p;
    _log(AuditAction.insert, 'payments', p.id, p.patientId);
    return p;
  }

  @override
  Future<Refund> refundPayment(
    Payment payment, {
    required Money amount,
    required PaymentMethod method,
    required String reason,
  }) async {
    final current = _withRefunds(_payments[payment.id]!);
    final problem = refundProblem(payment: current, amount: amount, reason: reason);
    if (problem != null) throw ArgumentError(problem);
    final r = Refund(
      id: _id('rf'),
      paymentId: payment.id,
      amount: amount,
      method: method,
      reason: reason.trim(),
      at: _now,
    );
    _refunds[r.id] = r;
    _log(AuditAction.insert, 'refunds', r.id, payment.patientId);
    return r;
  }

  @override
  Future<CreditNote> issueCreditNote(Invoice invoice, {required Money amount, required String reason}) async {
    final problem = creditNoteProblem(balance: await _balance(invoice), amount: amount, reason: reason);
    if (problem != null) throw ArgumentError(problem);
    final fy = financialYear(_now).startYear;
    final seq = _creditSeq[fy] = (_creditSeq[fy] ?? 0) + 1;
    final c = CreditNote(
      id: _id('cn'),
      number: creditNoteNumber(prefix: _profile.invoicePrefix, date: _now, sequence: seq),
      invoiceId: invoice.id,
      amount: amount,
      reason: reason.trim(),
      at: _now,
    );
    _creditNotes[c.id] = c;
    _log(AuditAction.insert, 'credit_notes', c.id, invoice.patientId);
    return c;
  }

  @override
  Future<Payment> createPaymentLink(Invoice invoice, {Money? amount, bool sendWhatsApp = false}) async {
    final due = (await _balance(invoice)).outstanding;
    final value = amount ?? due;
    if (value < const Money(100)) throw ArgumentError('Amount must be at least ₹1');
    if (value > due) throw ArgumentError('Only ${formatInr(due)} is due on ${invoice.number}');
    final id = _id('pay');
    final p = Payment(
      id: id,
      patientId: invoice.patientId,
      invoiceId: invoice.id,
      amount: value,
      method: PaymentMethod.paymentLink,
      status: PaymentStatus.pending,
      receivedAt: _now,
      gateway: 'razorpay',
      paymentUrl: 'https://rzp.io/demo/$id',
    );
    _payments[id] = p;
    if (sendWhatsApp) {
      await queueMessage(
        patientId: invoice.patientId,
        kind: MessageKind.paymentLink,
        relatedType: 'payment',
        relatedId: id,
      );
    }
    return p;
  }

  /// Demo stand-in for the Razorpay webhook.
  Future<void> markLinkPaid(String paymentId) async {
    final p = _payments[paymentId]!;
    if (p.status != PaymentStatus.pending) return;
    _payments[paymentId] = Payment(
      id: p.id,
      patientId: p.patientId,
      invoiceId: p.invoiceId,
      amount: p.amount,
      method: p.method,
      status: PaymentStatus.captured,
      receivedAt: _now,
      gateway: p.gateway,
      reference: 'pay_demo_${p.id}',
    );
  }

  @override
  Future<void> cancelPaymentLink(Payment payment) async {
    final p = _payments[payment.id]!;
    if (p.status != PaymentStatus.pending) throw StateError('Only an unpaid link can be cancelled');
    _payments[p.id] = Payment(
      id: p.id,
      patientId: p.patientId,
      invoiceId: p.invoiceId,
      amount: p.amount,
      method: p.method,
      status: PaymentStatus.failed,
      receivedAt: p.receivedAt,
      gateway: p.gateway,
    );
  }

  @override
  Future<CashUp?> cashUp(DateTime day) async => _cashUps[DateTime(day.year, day.month, day.day)];

  @override
  Future<CashUp> closeCashUp(DateTime day, {required Money countedCash, String? note}) async {
    final key = DateTime(day.year, day.month, day.day);
    if (_cashUps.containsKey(key)) throw StateError('This day is already closed');
    if (key.isAfter(_now)) throw ArgumentError('A future day cannot be closed');
    if (countedCash.isNegative) throw ArgumentError('Enter the cash counted in the drawer');
    final computed = CashUp.compute(
      key,
      payments: await payments(day: key),
      refunds: await refunds(day: key),
    );
    final id = _id('cu');
    final closed = CashUp(
      day: key,
      expected: computed.expected,
      countedCash: countedCash,
      closedAt: _now,
      note: note?.trim().isEmpty ?? true ? null : note!.trim(),
    );
    for (final p
        in _payments.values.where((p) => p.isCaptured && p.cashUpId == null && _sameDay(p.receivedAt, key)).toList()) {
      _payments[p.id] = Payment(
        id: p.id,
        patientId: p.patientId,
        invoiceId: p.invoiceId,
        amount: p.amount,
        method: p.method,
        status: p.status,
        receivedAt: p.receivedAt,
        reference: p.reference,
        gateway: p.gateway,
        cashUpId: id,
      );
    }
    _log(AuditAction.insert, 'cash_up_sessions', id, null);
    return _cashUps[key] = closed;
  }

  // ---------------------------------------------------------------- messaging

  /// The wording seeded for every new clinic (see 20270427000001_confirmation_wording.sql;
  /// the suggested SMS wording is in 20270504000001_sms_wording.sql). No SMS
  /// template ids: each clinic registers its own on DLT.
  static const defaultTemplates = [
    MessageTemplate(
      kind: MessageKind.appointmentConfirmation,
      waTemplateName: 'appt_confirm_v2',
      smsBody: 'Hi {{name}}, your appointment at {{clinic}} is on {{datetime}}. To change or cancel, call {{phone}}.',
      body: 'Hi {{name}}, your appointment at {{clinic}} is booked for {{datetime}}. Reply 1 to confirm, or call {{phone}} to change it.',
    ),
    MessageTemplate(
      kind: MessageKind.appointmentReminder,
      waTemplateName: 'appt_reminder_v1',
      smsBody:
          'Reminder: {{name}}, your dental appointment at {{clinic}} is on {{datetime}}. To change or cancel, call {{phone}}.',
      body: 'Reminder: {{name}}, you have a dental appointment at {{clinic}} on {{datetime}}. Reply 1 to confirm.',
    ),
    MessageTemplate(
      kind: MessageKind.planShare,
      waTemplateName: 'plan_share_v1',
      smsBody: 'Hi {{name}}, your treatment plan from {{clinic}} is ready: {{link}}',
      body: 'Hi {{name}}, Dr. {{dentist}} has shared your treatment plan. View options and costs: {{link}}',
    ),
    MessageTemplate(
      kind: MessageKind.postOp,
      waTemplateName: 'post_op_v1',
      smsBody:
          'Care instructions after your {{procedure}} at {{clinic}}: {{link}} Call {{phone}} if you have concerns.',
      body: 'Care instructions after your {{procedure}} today: {{link}}. Call {{phone}} if you have concerns.',
    ),
    MessageTemplate(
      kind: MessageKind.paymentLink,
      waTemplateName: 'payment_link_v1',
      smsBody: 'Hi {{name}}, pay {{amount}} to {{clinic}} securely: {{link}}',
      body: 'Hi {{name}}, pay {{amount}} to {{clinic}} securely via UPI or card: {{link}}',
    ),
    MessageTemplate(
      kind: MessageKind.receipt,
      waTemplateName: 'receipt_v1',
      smsBody: 'Thank you {{name}}. {{clinic}} received {{amount}}. Receipt: {{link}}',
      body: 'Thank you {{name}}. We received {{amount}}. Your receipt: {{link}}',
    ),
    MessageTemplate(
      kind: MessageKind.reviewRequest,
      waTemplateName: 'review_request_v1',
      smsBody: 'Hi {{name}}, how was your visit to {{clinic}}? Tell us: {{link}}',
      body: 'Hi {{name}}, how was your visit to {{clinic}}? Tell us here: {{link}}',
    ),
    MessageTemplate(
      kind: MessageKind.recall,
      waTemplateName: 'recall_v2',
      smsBody: 'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Call {{phone}} to book a visit.',
      body: 'Hi {{name}}, it is time for your {{reason}} at {{clinic}}. Call {{phone}} to book a visit.',
    ),
  ];

  @override
  Future<List<MessageTemplate>> messageTemplates() async => _templates.values.toList()..sort(compareTemplates);

  @override
  Future<MessageTemplate> saveMessageTemplate(MessageTemplate template) async {
    final problem = templateProblem(template);
    if (problem != null) throw ArgumentError(problem);
    final english = _templates[(template.kind, 'en')]!;
    if (template.language != 'en' && template.active && !english.active) {
      throw StateError('Switch on the English message first');
    }
    if (template.language == 'en' && !template.active) {
      // English is everyone's fallback, so its switch stops the other languages too.
      _templates.updateAll((key, t) => key.$1 == template.kind ? t.copyWith(active: false) : t);
    }
    return _templates[(template.kind, template.language)] = template;
  }

  @override
  Future<MessageStatus> queueMessage({
    required String patientId,
    required MessageKind kind,
    String? relatedType,
    String? relatedId,
  }) async {
    if (!(_templates[(kind, 'en')]?.active ?? false)) {
      throw StateError('The ${kind.label} message is switched off in Settings');
    }
    final patient = _patients[patientId]!;
    final status = whatsappBlock(patient, optedOut: optedOut.contains(patientId)) == null
        ? MessageStatus.queued
        : MessageStatus.skippedNoConsent;
    final entry = MessageLogEntry(
      id: _id('msg'),
      patientId: patientId,
      kind: kind,
      status: status,
      toPhone: patient.phone,
      createdAt: _now,
    );
    _messages.add(entry);
    _messageVars[entry.id] = switch (kind) {
      MessageKind.paymentLink => {'link': ?_payments[relatedId]?.paymentUrl},
      MessageKind.postOp => {'procedure': _appointments[relatedId]?.procedureName ?? 'visit'},
      MessageKind.recall => {'reason': ?_recalls[relatedId]?.reason},
      _ => const {},
    };
    return status;
  }

  /// What was queued with a message (demo and tests only).
  Map<String, String> messageVars(String messageId) => _messageVars[messageId] ?? const {};

  @override
  Future<List<MessageLogEntry>> messageLog({String? patientId}) async =>
      _messages.where((m) => patientId == null || m.patientId == patientId).toList().reversed.toList();

  // ----------------------------------------------------------- reports, audit

  static String _snake(String camel) => camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

  void _log(
    AuditAction action,
    String table,
    String? rowId,
    String? patientId, {
    Map<String, (Object?, Object?)> changed = const {},
  }) {
    _audit.add(
      AuditEntry(
        id: 'au-${_audit.length + 1}',
        at: _now,
        action: action,
        tableName: table,
        rowId: rowId,
        patientId: patientId,
        patientName: patientId == null ? null : _patients[patientId]?.fullName,
        actorName: _staff['d1']!.name,
        changed: changed,
      ),
    );
  }

  @override
  Future<ReportInput> reportInput(ReportPeriod period) async {
    final allPayments = await payments();
    final plans = <PlanOutcome>[];
    for (final p in _plans.values) {
      final v = _versions[(p.id, p.version)];
      if (v == null || p.status == PlanStatus.draft || !period.contains(v.createdAt)) continue;
      plans.add(
        PlanOutcome(
          status: p.status,
          presentedAt: v.createdAt,
          value: v.recommendedTotal,
          acceptedValue: p.isAccepted || p.status == PlanStatus.completed
              ? p.estimate(supply: v.supply).total
              : Money.none,
        ),
      );
    }
    return ReportInput(
      period: period,
      appointments: _appointments.values.where((a) => period.contains(a.startsAt)).toList(),
      invoices: _invoices.values.where((i) => period.contains(i.date)).toList(),
      payments: allPayments.where((p) => period.contains(p.receivedAt)).toList(),
      refunds: _refunds.values.where((r) => period.contains(r.at)).toList(),
      creditNotes: _creditNotes.values.toList(),
      plans: plans,
      recalls: _recalls.values.where((r) => period.contains(r.dueDate)).toList(),
      chairCount: _chairs.values.where((c) => c.active).length,
      balances: invoiceBalances(
        _invoices.values.where((i) => i.status == InvoiceStatus.issued),
        allPayments,
        _creditNotes.values,
      ),
    );
  }

  @override
  Future<List<AuditEntry>> auditLog({String? tableName, String? patientId, DateTime? before, int limit = 100}) async {
    if (role != 'owner') throw StateError('Only the clinic owner can see the audit log');
    return _audit.reversed
        .where((e) => tableName == null || e.tableName == tableName)
        .where((e) => patientId == null || e.patientId == patientId)
        .where((e) => before == null || e.at.isBefore(before))
        .take(limit)
        .toList();
  }

  @override
  Future<void> logFileUse(AuditAction action, String table, String rowId) async {
    final patientId = switch (table) {
      'attachments' => _attachments[rowId]?.patientId,
      'invoices' => _invoices[rowId]?.patientId,
      'payments' => _payments[rowId]?.patientId,
      'prescriptions' => _prescriptions[rowId]?.patientId,
      'treatment_plans' => _planPatient[rowId],
      _ => throw ArgumentError('$table is not a file or document'),
    };
    _log(action, table, rowId, patientId);
  }

  @override
  Future<void> logReportExport(ReportPeriod period) async => _log(AuditAction.export, 'reports', 'b1', null);

  // ------------------------------------------------------- patient requests

  DateTime get _todayDate => DateTime(_now.year, _now.month, _now.day);

  final _accounts = <AccountProvider, (ClinicAccount, Map<String, String>)>{};

  @override
  Future<List<ClinicAccount>> clinicAccounts() async {
    if (role != 'owner' && role != 'manager') return const [];
    return [for (final p in AccountProvider.values) if (_accounts[p] case (final a, _)) a];
  }

  @override
  Future<void> saveClinicAccount(AccountProvider provider, {required Map<String, Object?> settings, required Map<String, String> keys}) async {
    if (role != 'owner') throw StateError('Only an owner can change the clinic\'s accounts.');
    final saved = _accounts[provider]?.$2 ?? const <String, String>{};
    final merged = {
      for (final k in provider.keyNames)
        k: (keys[k]?.trim().isNotEmpty ?? false) ? keys[k]!.trim() : (saved[k] ?? ''),
    };
    if (merged.values.any((v) => v.isEmpty)) throw StateError('Enter every key the first time.');
    final kept = Map<String, Object?>.of(settings)..removeWhere((_, v) => v == null || v == '');
    if (provider == AccountProvider.whatsapp) {
      kept['otp_languages'] = {'en', ...?(settings['otp_languages'] as List?)?.cast<String>()}.toList()..sort();
      kept['otp_template'] ??= 'dantara_otp';
      kept['verify_token'] = _accounts[provider]?.$1.text('verify_token') ?? 'demo0verify0token0000000000000000';
    }
    final changed = merged.entries.any((e) => saved[e.key] != e.value);
    _accounts[provider] = (
      ClinicAccount(
        provider: provider,
        settings: kept,
        keysChangedAt: changed ? _now : _accounts[provider]!.$1.keysChangedAt,
        updatedBy: 'd1',
      ),
      merged,
    );
    _log(AuditAction.update, 'clinic_accounts', provider.key, null);
  }

  @override
  Future<void> removeClinicAccount(AccountProvider provider) async {
    if (role != 'owner') throw StateError('Only an owner can change the clinic\'s accounts.');
    if (_accounts.remove(provider) != null) _log(AuditAction.delete, 'clinic_accounts', provider.key, null);
  }

  @override
  String? webhookAddress(AccountProvider provider) =>
      provider.webhookAddress(supabaseUrl: 'https://your-project.supabase.co', orgId: 'your-clinic-id');

  @override
  Future<List<PatientRequest>> patientRequests({String? patientId}) async {
    if (role != 'owner' && role != 'manager') throw StateError('Only owners and managers can see patients\' requests');
    return _requests.where((r) => patientId == null || r.patientId == patientId).toList()
      ..sort(PatientRequest.byUrgency);
  }

  @override
  Future<void> recordPatientRequest({
    required String patientId,
    required PatientRequestKind kind,
    String? details,
    DateTime? receivedOn,
  }) async {
    final received = receivedOn == null ? _todayDate : DateTime(receivedOn.year, receivedOn.month, receivedOn.day);
    if (received.isAfter(_todayDate) || _todayDate.difference(received).inDays > 30) {
      throw StateError('The date received must be within the last 30 days.');
    }
    final id = _id('req');
    _requests.add(
      PatientRequest(
        id: id,
        patientId: patientId,
        patientName: _patients[patientId]?.fullName,
        kind: kind,
        details: details?.trim().isEmpty ?? true ? null : details!.trim(),
        receivedOn: received,
        dueOn: received.add(Duration(days: kind.daysAllowed)),
        recordedBy: _staff['d1']!.name,
      ),
    );
    _log(AuditAction.insert, 'patient_requests', id, patientId);
  }

  @override
  Future<void> closePatientRequest(String id, {required bool done, required String outcome}) async {
    if (role != 'owner' && role != 'manager') throw StateError('not allowed');
    final i = _requests.indexWhere((r) => r.id == id);
    final r = _requests[i];
    if (!r.isOpen) throw StateError('This request is already closed.');
    if (outcome.trim().isEmpty) throw StateError('Say what was done.');
    _requests[i] = PatientRequest(
      id: r.id,
      patientId: r.patientId,
      patientName: r.patientName,
      kind: r.kind,
      details: r.details,
      receivedOn: r.receivedOn,
      dueOn: r.dueOn,
      status: done ? PatientRequestStatus.done : PatientRequestStatus.refused,
      outcome: outcome.trim(),
      recordedBy: r.recordedBy,
      closedBy: _staff['d1']!.name,
      closedAt: _now,
    );
    _log(AuditAction.update, 'patient_requests', id, r.patientId, changed: {'status': ('open', _requests[i].status.name)});
  }

  /// A smaller export than the real one: the demo keeps fewer records.
  @override
  Future<Map<String, Object?>> exportPatient(String patientId) async {
    if (role != 'owner') throw StateError('Only an owner can export a patient\'s data.');
    final patient = await getPatient(patientId);
    _log(AuditAction.export, 'patients', patientId, patientId);
    return {
      'exported_at': _now.toUtc().toIso8601String(),
      'clinic': _profile.clinicName,
      'staff': [
        for (final s in _staff.values) {'id': s.id, 'name': s.name, 'role': s.role},
      ],
      'tables': {
        'patients': [patientToJson(patient)],
        'appointments': [
          for (final a in _appointments.values)
            if (a.patientId == patientId) appointmentToJson(a),
        ],
        'encounters': [for (final e in await encounters(patientId)) encounterToJson(e)],
        'treatment_plans': [for (final p in await plans(patientId)) p.toJson()],
        'patient_requests': [
          for (final r in _requests)
            if (r.patientId == patientId)
              {'kind': r.kind.key, 'received_on': isoDate(r.receivedOn), 'status': r.status.name, 'outcome': r.outcome},
        ],
      },
    };
  }

  // ------------------------------------------------- staff, chairs and hours

  @override
  Future<List<StaffMember>> staff() async => _staff.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<StaffMember> updateStaff(StaffMember member) async {
    final current = _staff[member.id] ?? (throw StateError('Staff member not found'));
    final problem = staffChangeProblem(
      current: current,
      updated: member,
      meId: 'd1',
      actorRole: role,
      everyone: _staff.values,
    );
    if (problem != null) throw StateError(problem);
    _staff[member.id] = member;
    _log(
      AuditAction.update,
      'staff_members',
      member.id,
      null,
      changed: {
        if (current.name != member.name) 'display_name': (current.name, member.name),
        if (current.role != member.role) 'role': (current.role, member.role),
        if (current.active != member.active) 'active': (current.active, member.active),
        if (current.registrationNumber != member.registrationNumber)
          'registration_number': (current.registrationNumber, member.registrationNumber),
      },
    );
    return member;
  }

  @override
  Future<List<StaffInvite>> staffInvites() async {
    if (!canManageClinic(role)) return const [];
    return _invites.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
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
      actorRole: this.role,
      openInvites: _invites.values,
    );
    if (problem != null) throw ArgumentError(problem);
    final invite = StaffInvite(
      id: _id('inv'),
      email: normaliseEmail(email),
      name: name.trim(),
      role: role,
      registrationNumber: registrationNumber?.trim().isEmpty ?? true ? null : registrationNumber!.trim(),
      createdAt: _now,
      expiresAt: _now.add(const Duration(days: 14)),
    );
    _invites[invite.id] = invite;
    _log(AuditAction.insert, 'staff_invites', invite.id, null);
    return invite;
  }

  @override
  Future<void> revokeInvite(String id) async {
    if (!canManageClinic(role)) throw StateError('Only an owner or a manager can change staff.');
    if (_invites.remove(id) != null) {
      _log(AuditAction.update, 'staff_invites', id, null, changed: {'revoked_at': (null, 'now')});
    }
  }

  @override
  Future<List<Chair>> allChairs() async => _chairs.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<Chair> saveChair(Chair chair) async {
    if (!canManageClinic(role)) throw StateError('Only an owner or a manager can change chairs.');
    final problem = chairNameProblem(chair.name, _chairs.values, exceptId: chair.id);
    if (problem != null) throw ArgumentError(problem);
    final old = _chairs[chair.id];
    if (old != null && old.active && !chair.active) {
      final booked = _appointments.values.where(
        (a) =>
            a.chairId == chair.id &&
            a.startsAt.isAfter(_now) &&
            !{AppointmentStatus.cancelled, AppointmentStatus.noShow, AppointmentStatus.completed}.contains(a.status),
      );
      if (booked.isNotEmpty) {
        final first = booked.map((a) => a.startsAt).reduce((a, b) => a.isBefore(b) ? a : b);
        throw StateError(
          '${old.name} has bookings from ${first.day}/${first.month}/${first.year} onwards. '
          'Move them to another chair first.',
        );
      }
    }
    final saved = chair.id.isEmpty
        ? Chair(id: _id('c'), name: chair.name.trim())
        : chair.copyWith(name: chair.name.trim());
    _chairs[saved.id] = saved;
    _log(
      old == null ? AuditAction.insert : AuditAction.update,
      'chairs',
      saved.id,
      null,
      changed: {
        if (old != null && old.name != saved.name) 'name': (old.name, saved.name),
        if (old != null && old.active != saved.active) 'active': (old.active, saved.active),
      },
    );
    return saved;
  }

  @override
  Future<ClinicHours> saveHours(ClinicHours hours) async {
    if (!canManageClinic(role)) throw StateError('Only an owner or a manager can change opening hours.');
    final problems = hours.problems();
    if (problems.isNotEmpty) throw ArgumentError(problems.join(' '));
    _hours = hours;
    _log(AuditAction.update, 'branches', 'b1', null, changed: {'opening_hours': ('…', 'changed')});
    return hours;
  }
}
