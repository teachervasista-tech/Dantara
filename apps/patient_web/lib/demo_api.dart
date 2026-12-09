import 'package:dantara_core/dantara_core.dart';

import 'api.dart';

/// Works without a server, for demos and tests. Links: /p/demo-appointment,
/// /p/demo-plan (code 123456) and /p/demo-payment.
class DemoPatientLinkApi implements PatientLinkApi {
  DemoPatientLinkApi({DateTime? now}) : _now = now ?? DateTime.now() {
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
  String? lastSignedName;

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
        _ => throw const LinkException('This link has expired. Please ask the clinic to send a new one.', status: 410),
      };

  PatientLinkView _view(String token) {
    final purpose = _purpose(token);
    final locked = purpose == LinkPurpose.plan && !_otpVerified;
    return PatientLinkView(
      purpose: purpose,
      clinicName: 'Dantara Demo Dental Clinic',
      clinicPhone: '080 4000 0000',
      patientFirstName: 'Asha',
      otpRequired: locked,
      otpPhone: locked ? '******3210' : null,
      appointment: purpose == LinkPurpose.appointment ? _appointment : null,
      plan: purpose == LinkPurpose.plan && !locked
          ? LinkPlan(
              version: PlanVersion(planId: plan.id, version: 2, plan: plan, supply: SupplyType.intraState, createdAt: _now),
              status: _planStatus,
              consentText: consentText,
            )
          : null,
      payment: purpose == LinkPurpose.payment
          ? LinkPayment(amountDue: _outstanding, invoices: [
              LinkInvoice(number: 'DEMO/26-27/00007', date: _now, total: const Money(600000), outstanding: _outstanding),
              LinkInvoice(number: 'DEMO/26-27/00003', date: _now.subtract(const Duration(days: 20)), total: const Money(150000), outstanding: Money.none),
            ])
          : null,
    );
  }

  @override
  Future<PatientLinkView> view(String token) async => _view(token);

  @override
  Future<void> sendOtp(String token) async {
    _purpose(token);
    _otpSent = true;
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
  Future<PatientLinkView> decidePlan(String token, PlanDecision decision, {required String signedName}) async {
    if (_planStatus != PlanStatus.presented) {
      throw const LinkException('the plan has changed since it was shown; present it again', status: 409);
    }
    if (decision.isAcceptance && signedName.trim().isEmpty) throw const LinkException('the patient must sign to accept the plan', status: 409);
    lastDecision = decision;
    lastSignedName = signedName;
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
