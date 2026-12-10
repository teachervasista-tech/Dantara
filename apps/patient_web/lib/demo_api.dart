import 'package:dantara_core/dantara_core.dart';

import 'api.dart';

/// Works without a server, for demos and tests. Links: /p/demo-appointment,
/// /p/demo-plan and /p/demo-documents (code 123456 for both) and /p/demo-payment.
class DemoPatientLinkApi implements PatientLinkApi {
  DemoPatientLinkApi({DateTime? now, this.language = 'en', this.names = const {}, this.consentTranslations = const {}}) : _now = now ?? DateTime.now() {
    _appointment = LinkAppointment(
      id: 'a1',
      startsAt: DateTime(_now.year, _now.month, _now.day + 1, 17),
      endsAt: DateTime(_now.year, _now.month, _now.day + 1, 17, 45),
      status: AppointmentStatus.booked,
      dentistName: 'Dr. Kavya Rao',
      procedureName: 'Zirconia crown',
    );
  }

  final DateTime _now;

  /// The demo patient's language, and what the clinic has checked in it.
  final String language;
  final Map<String, Map<String, String>> names;
  final Map<String, ({String version, String text})> consentTranslations;
  /// Telugu names for the demo plan, as if the clinic had checked them.
  static const teluguNames = {
    'te': {
      'Scaling & polishing': 'పళ్ల క్లీనింగ్, పాలిషింగ్',
      'Root canal treatment': 'రూట్ కెనాల్ చికిత్స',
      'Zirconia crown': 'జిర్కోనియా క్రౌన్ (క్యాప్)',
      'Simple extraction': 'పన్ను తీయడం',
      'Implant (fixture + abutment)': 'డెంటల్ ఇంప్లాంట్',
      'Teeth whitening (cosmetic)': 'పళ్లు తెల్లబరచడం (వైటెనింగ్)',
    },
  };
  static const code = '123456';
  static const consentText =
      'The dentist has explained my diagnosis, the treatment I have accepted, the alternatives (including no '
      'treatment), the expected benefits and risks, and the estimated cost. I understand the estimate may change '
      'if the treatment needs to change, and that I will be told before any change. I agree to the treatment above.';

  late LinkAppointment _appointment;
  var _otpSent = false;
  var _otpVerified = false;
  var _planStatus = PlanStatus.presented;
  var _outstanding = const Money(350000);
  PlanDecision? lastDecision;

  /// How the demo "sends" the code: 'whatsapp', or 'sms' as when WhatsApp cannot reach the patient.
  String otpChannel = 'whatsapp';
  String? lastSignedName;
  String? lastConsentVersion;

  static final plan = TreatmentPlan(
    id: 'tp1',
    version: 2,
    status: PlanStatus.presented,
    items: [
      const PlanItem(id: 'scl', procedureCode: 'SCL', description: 'Scaling & polishing', price: Money(150000)),
      PlanItem(
        id: 'rct',
        procedureCode: 'RCT',
        description: 'Root canal treatment',
        tooth: Tooth(36),
        price: const Money(600000),
        phase: 2,
        optionGroup: '36',
        optionKey: 'A',
        optionLabel: 'Save the tooth',
      ),
      PlanItem(
        id: 'crown',
        procedureCode: 'ZRC',
        description: 'Zirconia crown',
        tooth: Tooth(36),
        price: const Money(1200000),
        phase: 3,
        optionGroup: '36',
        optionKey: 'A',
      ),
      PlanItem(
        id: 'ext',
        procedureCode: 'EXT',
        description: 'Simple extraction',
        tooth: Tooth(36),
        price: const Money(100000),
        phase: 2,
        optionGroup: '36',
        optionKey: 'B',
        optionLabel: 'Remove and replace with an implant',
      ),
      PlanItem(
        id: 'imp',
        procedureCode: 'IMP',
        description: 'Implant (fixture + abutment)',
        tooth: Tooth(36),
        price: const Money(3000000),
        phase: 3,
        optionGroup: '36',
        optionKey: 'B',
      ),
      const PlanItem(
        id: 'wht',
        procedureCode: 'WHT',
        description: 'Teeth whitening (cosmetic)',
        price: Money(1000000),
        phase: 4,
        tax: TaxProfile.taxable(rateBps: 1800, code: '999722'),
      ),
    ],
  );

  LinkPurpose _purpose(String token) => switch (token) {
        'demo-appointment' => LinkPurpose.appointment,
        'demo-plan' => LinkPurpose.plan,
        'demo-payment' => LinkPurpose.payment,
        'demo-documents' => LinkPurpose.documents,
        _ => throw const LinkException('This link has expired. Please ask the clinic to send a new one.', status: 410),
      };

  PatientLinkView _view(String token) {
    final purpose = _purpose(token);
    final locked = (purpose == LinkPurpose.plan || purpose == LinkPurpose.documents) && !_otpVerified;
    return PatientLinkView(
      purpose: purpose,
      clinicName: 'Dantara Demo Dental Clinic',
      clinicPhone: '080 4000 0000',
      patientFirstName: 'Asha',
      language: language,
      names: names,
      otpRequired: locked,
      otpPhone: locked ? '******3210' : null,
      appointment: purpose == LinkPurpose.appointment ? _appointment : null,
      plan: purpose == LinkPurpose.plan && !locked
          ? LinkPlan(
              version: PlanVersion(planId: plan.id, version: 2, plan: plan, supply: SupplyType.intraState, createdAt: _now),
              status: _planStatus,
              consentText: consentText,
              consentTranslations: consentTranslations,
            )
          : null,
      payment: purpose == LinkPurpose.payment
          ? LinkPayment(amountDue: _outstanding, invoices: [
              LinkInvoice(number: 'DEMO/26-27/00007', date: _now, total: const Money(600000), outstanding: _outstanding),
              LinkInvoice(number: 'DEMO/26-27/00003', date: _now.subtract(const Duration(days: 20)), total: const Money(150000), outstanding: Money.none),
            ])
          : null,
      documents: purpose == LinkPurpose.documents && !locked ? documents : null,
    );
  }

  static const _clinic = ClinicProfile(
    clinicName: 'Dantara Demo Dental Clinic',
    branchName: 'Indiranagar',
    address: '100 Feet Road, Indiranagar, Bengaluru 560038',
    phone: '080 4000 0000',
    gstin: '29ABCDE1234F1Z5',
  );

  /// What the documents link shows once the code is entered.
  LinkDocuments get documents {
    final yesterday = DateTime(_now.year, _now.month, _now.day - 1);
    const patient = Patient(
      id: 'p1',
      code: 'DEMO-0042',
      fullName: 'Asha Rao',
      phone: '',
      gender: Gender.female,
      alerts: [MedicalAlert(kind: 'allergy', description: 'Penicillin')],
    );
    return LinkDocuments(
      clinic: _clinic,
      patient: patient,
      aftercare: [
        AfterCareNote(procedure: 'Simple extraction', date: yesterday, steps: const [
          'Keep biting on the gauze for 30–45 minutes, then remove it gently.',
          'Do not spit, rinse or use a straw for 24 hours.',
          'Eat soft, cool food today and chew on the other side.',
          'From tomorrow, rinse gently with warm salt water after meals.',
          'Call the clinic if bleeding is heavy, or if pain or swelling gets worse after 3 days.',
        ], translations: const {
          'te': [
            'గాజ్‌ను 30–45 నిమిషాలు గట్టిగా కొరికి పట్టుకోండి, తర్వాత నెమ్మదిగా తీసేయండి.',
            '24 గంటలు ఉమ్మవద్దు, నోరు పుక్కిలించవద్దు, స్ట్రాతో తాగవద్దు.',
            'ఈరోజు మెత్తని, చల్లని ఆహారం తినండి. రెండో వైపుతో నమలండి.',
            'రేపటి నుంచి భోజనం తర్వాత గోరువెచ్చని ఉప్పు నీటితో నెమ్మదిగా పుక్కిలించండి.',
            'కనీసం 48 గంటలు పొగ తాగవద్దు.',
            'కొద్దిగా రక్తం ఊరడం సహజం. రక్తం ఎక్కువగా వస్తుంటే, లేదా 3 రోజుల తర్వాత నొప్పి లేదా వాపు పెరుగుతుంటే క్లినిక్‌కు కాల్ చేయండి.',
          ],
        }),
      ],
      prescriptions: [
        Prescription(
          id: 'rx1',
          patientId: patient.id,
          date: yesterday.add(const Duration(hours: 11)),
          prescriberName: 'Dr. Kavya Rao',
          prescriberRegistration: 'KA-12345',
          items: const [
            PrescriptionItem(drug: 'Metronidazole 400 mg', dose: '1 tablet', frequency: 'three times a day', duration: '5 days', instructions: 'after food; no alcohol'),
            PrescriptionItem(drug: 'Ibuprofen 400 mg', dose: '1 tablet', frequency: 'three times a day', duration: '3 days', instructions: 'after food'),
          ],
        ),
      ],
      invoices: [
        LinkInvoiceDocument(
          seller: _clinic,
          invoice: Invoice(
            id: 'inv7',
            number: 'DEMO/26-27/00007',
            date: yesterday,
            patientId: patient.id,
            patientName: patient.fullName,
            patientCode: patient.code,
            supply: SupplyType.intraState,
            placeOfSupply: '29',
            lines: const [
              InvoiceLine(description: 'Simple extraction (36)', sacHsn: '999312', unitPrice: Money(100000), taxableValue: Money(100000)),
              InvoiceLine(description: 'IOPA X-ray (36)', sacHsn: '999312', unitPrice: Money(30000), taxableValue: Money(30000)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Future<PatientLinkView> view(String token) async => _view(token);

  @override
  Future<String> sendOtp(String token) async {
    _purpose(token);
    _otpSent = true;
    return otpChannel;
  }

  @override
  Future<PatientLinkView> verifyOtp(String token, String code) async {
    if (!_otpSent) throw const LinkException('Ask for a code first.', status: 422);
    if (code.trim() != DemoPatientLinkApi.code) throw const LinkException('That code is not right. Please check and try again.', status: 422);
    _otpVerified = true;
    return _view(token);
  }

  @override
  Future<PatientLinkView> appointmentAction(String token, String action) async {
    final a = _appointment;
    if (!a.canAct(_now)) throw const LinkException('This appointment can no longer be changed online; please call the clinic', status: 409);
    _appointment = LinkAppointment(
      id: a.id,
      startsAt: a.startsAt,
      endsAt: a.endsAt,
      dentistName: a.dentistName,
      procedureName: a.procedureName,
      status: switch (action) {
        'confirm' => AppointmentStatus.confirmed,
        'cancel' => AppointmentStatus.cancelled,
        _ => a.status,
      },
      rescheduleRequested: action == 'reschedule' || a.rescheduleRequested,
    );
    return _view(token);
  }

  @override
  Future<PatientLinkView> decidePlan(
    String token,
    PlanDecision decision, {
    required String signedName,
    String consentVersion = 'v1',
  }) async {
    if (_planStatus != PlanStatus.presented) {
      throw const LinkException('the plan has changed since it was shown; present it again', status: 409);
    }
    if (decision.isAcceptance && signedName.trim().isEmpty) throw const LinkException('the patient must sign to accept the plan', status: 409);
    lastDecision = decision;
    lastSignedName = signedName;
    lastConsentVersion = consentVersion;
    _planStatus = decision.status;
    return _view(token);
  }

  @override
  Future<Uri> pay(String token, {String? invoiceNumber}) async {
    if (_outstanding.isZero) throw const LinkException('Nothing is due', status: 409);
    return Uri.parse('https://rzp.io/demo/${invoiceNumber ?? 'due'}');
  }

  /// Demo stand-in for the Razorpay webhook.
  void markPaid() => _outstanding = Money.none;
}
