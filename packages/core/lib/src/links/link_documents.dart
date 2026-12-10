import 'package:meta/meta.dart';

import '../billing/gst.dart';
import '../billing/invoice.dart';
import '../clinical/prescription.dart';
import '../common/money.dart';
import '../records/records.dart';

/// The documents page behind a patient link: after-care instructions for
/// recent procedures, prescriptions and bills, each downloadable as a PDF.
/// Sent by the `patient-link` edge function only after the one-time code.
@immutable
class LinkDocuments {
  const LinkDocuments({
    required this.clinic,
    required this.patient,
    this.aftercare = const [],
    this.prescriptions = const [],
    this.invoices = const [],
  });

  factory LinkDocuments.fromJson(Map<String, Object?> j) {
    final p = _map(j['patient']);
    final patient = Patient(
      id: p['id']! as String,
      code: p['code'] as String? ?? '',
      fullName: p['full_name']! as String,
      phone: '',
      gender: switch (p['gender']) {
        final String g => Gender.values.byName(g),
        _ => null,
      },
      dateOfBirth: switch (p['date_of_birth']) {
        final String d => DateTime.parse(d),
        _ => null,
      },
      alerts: [
        for (final a in _list(p['allergies'])) MedicalAlert(kind: 'allergy', description: a as String),
      ],
    );
    return LinkDocuments(
      clinic: _clinic(_map(j['clinic'])),
      patient: patient,
      aftercare: [for (final a in _list(j['aftercare'])) AfterCareNote.fromJson(_map(a))],
      prescriptions: [for (final r in _list(j['prescriptions'])) _prescription(_map(r), patient.id)],
      invoices: [for (final i in _list(j['invoices'])) LinkInvoiceDocument.fromJson(_map(i), patient)],
    );
  }

  /// The patient's home branch, as printed on prescriptions.
  final ClinicProfile clinic;

  /// Name, code, age and allergies, as printed on prescriptions and bills.
  final Patient patient;
  final List<AfterCareNote> aftercare;
  final List<Prescription> prescriptions;
  final List<LinkInvoiceDocument> invoices;

  bool get isEmpty => aftercare.isEmpty && prescriptions.isEmpty && invoices.isEmpty;
}

/// Care instructions after one completed procedure.
@immutable
class AfterCareNote {
  const AfterCareNote({required this.procedure, required this.date, required this.steps, this.translations = const {}});

  factory AfterCareNote.fromJson(Map<String, Object?> j) => AfterCareNote(
        procedure: j['procedure']! as String,
        date: DateTime.parse(j['date']! as String),
        steps: aftercareLines(j['text']! as String),
        translations: {
          for (final MapEntry(:key, :value) in (j['translations'] as Map? ?? const {}).entries)
            key as String: aftercareLines(value as String),
        },
      );

  final String procedure;

  /// Day of the visit.
  final DateTime date;
  final List<String> steps;

  /// The same steps in other languages, by language code, once checked.
  final Map<String, List<String>> translations;
}

/// A bill with the branch that issued it: each branch has its own GSTIN.
@immutable
class LinkInvoiceDocument {
  const LinkInvoiceDocument({required this.seller, required this.invoice});

  factory LinkInvoiceDocument.fromJson(Map<String, Object?> j, Patient patient) => LinkInvoiceDocument(
        seller: _clinic(_map(j['seller'])),
        invoice: Invoice(
          id: j['id']! as String,
          number: j['number']! as String,
          date: DateTime.parse(j['date']! as String),
          patientId: patient.id,
          patientName: patient.fullName,
          patientCode: patient.code,
          supply: j['supply'] == 'inter_state' ? SupplyType.interState : SupplyType.intraState,
          placeOfSupply: j['place_of_supply']! as String,
          customerGstin: j['customer_gstin'] as String?,
          lines: [
            for (final l in _list(j['lines']).map(_map))
              InvoiceLine(
                description: l['description']! as String,
                sacHsn: l['sac_hsn']! as String,
                quantity: l['quantity']! as int,
                unitPrice: Money(l['unit_price_paise']! as int),
                discount: Money(l['discount_paise'] as int? ?? 0),
                rateBps: l['gst_rate_bps'] as int? ?? 0,
                taxableValue: Money(l['taxable_paise']! as int),
                cgst: Money(l['cgst_paise'] as int? ?? 0),
                sgst: Money(l['sgst_paise'] as int? ?? 0),
                igst: Money(l['igst_paise'] as int? ?? 0),
              ),
          ],
        ),
      );

  final ClinicProfile seller;
  final Invoice invoice;
}

ClinicProfile _clinic(Map<String, Object?> c) => ClinicProfile(
      clinicName: c['name']! as String,
      branchName: c['branch'] as String? ?? '',
      address: c['address'] as String? ?? '',
      phone: c['phone'] as String? ?? '',
      gstin: c['gstin'] as String?,
      stateCode: c['state_code'] as String? ?? '29',
    );

Prescription _prescription(Map<String, Object?> r, String patientId) => Prescription(
      id: r['id']! as String,
      patientId: patientId,
      date: DateTime.parse(r['date']! as String).toLocal(),
      prescriberName: r['prescriber'] as String?,
      prescriberRegistration: r['registration'] as String?,
      notes: r['notes'] as String? ?? '',
      items: [
        for (final i in _list(r['items']).map(_map))
          PrescriptionItem(
            drug: i['drug']! as String,
            dose: i['dose'] as String? ?? '',
            frequency: i['frequency'] as String? ?? '',
            duration: i['duration'] as String? ?? '',
            instructions: i['instructions'] as String? ?? '',
          ),
      ],
    );

Map<String, Object?> _map(Object? o) => (o! as Map).cast<String, Object?>();
List<Object?> _list(Object? o) => (o as List?) ?? const [];
