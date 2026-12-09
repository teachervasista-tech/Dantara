import 'package:meta/meta.dart';

import '../common/money.dart';
import '../plans/treatment_plan.dart';
import 'gst.dart';

/// A line waiting to be invoiced, with the plan item it bills (if any).
@immutable
class BillableLine {
  const BillableLine(this.input, {this.planItemId, this.planId});
  final InvoiceLineInput input;
  final String? planItemId;
  final String? planId;
}

/// Completed items of [plan] as invoice lines. Each line carries the item's own
/// discount plus its share of the plan discount, so billing a plan visit by
/// visit adds up to what the patient accepted.
List<BillableLine> billablePlanItems(TreatmentPlan plan, Iterable<String> itemIds) {
  final wanted = itemIds.toSet();
  final discounts = plan.effectiveDiscounts();
  final lines = <BillableLine>[];
  for (final i in plan.items.where((i) => wanted.contains(i.id))) {
    if (i.status != PlanItemStatus.completed) {
      throw ArgumentError('"${i.displayName}" is not done yet, so it cannot be billed');
    }
    lines.add(BillableLine(
      InvoiceLineInput(description: i.displayName, unitPrice: i.price, discount: discounts[i.id] ?? i.discount, tax: i.tax),
      planItemId: i.id,
      planId: plan.id,
    ));
  }
  return lines;
}

@immutable
class InvoiceLine {
  const InvoiceLine({
    required this.description,
    required this.sacHsn,
    required this.unitPrice,
    required this.taxableValue,
    this.quantity = 1,
    this.discount = Money.none,
    this.rateBps = 0,
    this.cgst = Money.none,
    this.sgst = Money.none,
    this.igst = Money.none,
    this.planItemId,
  });

  factory InvoiceLine.fromTaxed(TaxedLine t, {String? planItemId}) => InvoiceLine(
        description: t.input.description,
        sacHsn: t.input.tax.code,
        quantity: t.input.quantity,
        unitPrice: t.input.unitPrice,
        discount: t.input.discount,
        rateBps: t.input.tax.treatment == TaxTreatment.taxable ? t.input.tax.rateBps : 0,
        taxableValue: t.taxableValue,
        cgst: t.cgst,
        sgst: t.sgst,
        igst: t.igst,
        planItemId: planItemId,
      );

  final String description;
  final String sacHsn;
  final int quantity;
  final Money unitPrice;
  final Money discount;
  final int rateBps;
  final Money taxableValue;
  final Money cgst;
  final Money sgst;
  final Money igst;
  final String? planItemId;

  bool get isTaxable => rateBps > 0;
  Money get totalTax => cgst + sgst + igst;
  Money get total => taxableValue + totalTax;
}

enum InvoiceStatus { issued, cancelled }

@immutable
class Invoice {
  const Invoice({
    required this.id,
    required this.number,
    required this.date,
    required this.patientId,
    required this.patientName,
    required this.supply,
    required this.placeOfSupply,
    required this.lines,
    this.patientCode = '',
    this.planId,
    this.customerGstin,
    this.status = InvoiceStatus.issued,
  });

  /// Empty until the server assigns them.
  final String id;
  final String number;
  final DateTime date;
  final String patientId;
  final String patientName;
  final String patientCode;
  final String? planId;
  final SupplyType supply;

  /// Two-digit GST state code.
  final String placeOfSupply;
  final String? customerGstin;
  final List<InvoiceLine> lines;
  final InvoiceStatus status;

  bool get isIssued => number.isNotEmpty;
  bool get hasTaxableLines => lines.any((l) => l.isTaxable);
  Money get subtotal => Money.sum(lines.map((l) => l.unitPrice.times(l.quantity)));
  Money get discount => Money.sum(lines.map((l) => l.discount));
  Money get taxableValue => Money.sum(lines.map((l) => l.taxableValue));
  Money get exemptValue => Money.sum(lines.where((l) => !l.isTaxable).map((l) => l.taxableValue));
  Money get cgst => Money.sum(lines.map((l) => l.cgst));
  Money get sgst => Money.sum(lines.map((l) => l.sgst));
  Money get igst => Money.sum(lines.map((l) => l.igst));
  Money get totalTax => cgst + sgst + igst;
  Money get total => taxableValue + totalTax;
  Set<String> get planItemIds => {for (final l in lines) ?l.planItemId};

  Invoice issuedAs({required String id, required String number, DateTime? date}) => Invoice(
        id: id,
        number: number,
        date: date ?? this.date,
        patientId: patientId,
        patientName: patientName,
        patientCode: patientCode,
        supply: supply,
        placeOfSupply: placeOfSupply,
        lines: lines,
        planId: planId,
        customerGstin: customerGstin,
        status: status,
      );
}

/// Computes GST for [billables] and returns an invoice ready to issue.
Invoice draftInvoice({
  required String patientId,
  required String patientName,
  required DateTime date,
  required String branchStateCode,
  required List<BillableLine> billables,
  String patientCode = '',
  String? patientStateCode,
  String? customerGstin,
}) {
  final gstin = customerGstin?.trim().toUpperCase();
  // A registered customer's GSTIN fixes their state; otherwise use their address.
  final customerState = (gstin != null && gstin.isNotEmpty) ? gstinStateCode(gstin) : patientStateCode;
  final supply = supplyTypeFor(branchStateCode: branchStateCode, patientStateCode: customerState);
  final planIds = {for (final b in billables) ?b.planId};
  return Invoice(
    id: '',
    number: '',
    date: date,
    patientId: patientId,
    patientName: patientName,
    patientCode: patientCode,
    planId: planIds.length == 1 ? planIds.single : null,
    supply: supply,
    placeOfSupply: (customerState == null || customerState.isEmpty) ? branchStateCode : customerState,
    customerGstin: (gstin == null || gstin.isEmpty) ? null : gstin,
    lines: [for (final b in billables) InvoiceLine.fromTaxed(taxLine(b.input, supply), planItemId: b.planItemId)],
  );
}

/// Why [invoice] cannot be issued yet, or null when it can.
///
/// A clinic without a GSTIN cannot charge GST, so taxable procedures need the
/// branch GSTIN first. A plan item can be billed only once.
String? invoiceProblem(Invoice invoice, {required String? branchGstin, Set<String> alreadyBilled = const {}}) {
  if (invoice.lines.isEmpty) return 'Add at least one item to bill.';
  if (invoice.total.isNegative) return 'The invoice total cannot be negative.';
  if (invoice.hasTaxableLines && (branchGstin == null || branchGstin.isEmpty)) {
    return 'Some items carry GST. Add the clinic GSTIN in Settings → Invoice series and GSTIN before billing them.';
  }
  final gstin = invoice.customerGstin;
  if (gstin != null && !isValidGstin(gstin)) return 'The customer GSTIN $gstin is not valid.';
  final twice = invoice.planItemIds.intersection(alreadyBilled);
  if (twice.isNotEmpty) return 'Some of these treatments were already billed.';
  return null;
}

/// The heading GST rules require on the document.
///
/// A registered clinic issues a tax invoice when anything is taxable and a bill
/// of supply when everything is exempt. An unregistered clinic issues a bill.
String invoiceDocumentTitle({required bool gstRegistered, required bool hasTaxableLines}) {
  if (!gstRegistered) return 'Bill';
  return hasTaxableLines ? 'Tax Invoice' : 'Bill of Supply';
}

// ---------------------------------------------------------------------------
// Amount in words (Indian numbering: thousand, lakh, crore)
// ---------------------------------------------------------------------------

const _ones = [
  '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve',
  'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
];
const _tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

String _belowHundred(int n) => n < 20 ? _ones[n] : [_tens[n ~/ 10], if (n % 10 > 0) _ones[n % 10]].join(' ');

String _belowThousand(int n) => [
      if (n >= 100) '${_ones[n ~/ 100]} Hundred',
      if (n % 100 > 0) _belowHundred(n % 100),
    ].join(' ');

String _wholeNumberInWords(int n) {
  if (n == 0) return 'Zero';
  final parts = <String>[];
  if (n >= 10000000) {
    parts.add('${_wholeNumberInWords(n ~/ 10000000)} Crore');
    n %= 10000000;
  }
  if (n >= 100000) {
    parts.add('${_belowHundred(n ~/ 100000)} Lakh');
    n %= 100000;
  }
  if (n >= 1000) {
    parts.add('${_belowHundred(n ~/ 1000)} Thousand');
    n %= 1000;
  }
  if (n > 0) parts.add(_belowThousand(n));
  return parts.join(' ');
}

/// "Rupees Twelve Thousand Three Hundred Only", as printed on Indian invoices.
String amountInWords(Money amount) {
  final abs = amount.paise.abs();
  final rupees = abs ~/ 100;
  final paise = abs % 100;
  final words = StringBuffer(amount.isNegative ? 'Minus Rupees ' : 'Rupees ')..write(_wholeNumberInWords(rupees));
  if (paise > 0) words.write(' and ${_belowHundred(paise)} Paise');
  words.write(' Only');
  return words.toString();
}

// ---------------------------------------------------------------------------
// GST state codes
// ---------------------------------------------------------------------------

/// GST state and union territory codes, for place of supply.
const gstStates = <String, String>{
  '01': 'Jammu and Kashmir',
  '02': 'Himachal Pradesh',
  '03': 'Punjab',
  '04': 'Chandigarh',
  '05': 'Uttarakhand',
  '06': 'Haryana',
  '07': 'Delhi',
  '08': 'Rajasthan',
  '09': 'Uttar Pradesh',
  '10': 'Bihar',
  '11': 'Sikkim',
  '12': 'Arunachal Pradesh',
  '13': 'Nagaland',
  '14': 'Manipur',
  '15': 'Mizoram',
  '16': 'Tripura',
  '17': 'Meghalaya',
  '18': 'Assam',
  '19': 'West Bengal',
  '20': 'Jharkhand',
  '21': 'Odisha',
  '22': 'Chhattisgarh',
  '23': 'Madhya Pradesh',
  '24': 'Gujarat',
  '26': 'Dadra and Nagar Haveli and Daman and Diu',
  '27': 'Maharashtra',
  '29': 'Karnataka',
  '30': 'Goa',
  '31': 'Lakshadweep',
  '32': 'Kerala',
  '33': 'Tamil Nadu',
  '34': 'Puducherry',
  '35': 'Andaman and Nicobar Islands',
  '36': 'Telangana',
  '37': 'Andhra Pradesh',
  '38': 'Ladakh',
  '97': 'Other Territory',
};

/// "29 – Karnataka".
String stateLabel(String code) => gstStates[code] == null ? code : '$code – ${gstStates[code]}';
