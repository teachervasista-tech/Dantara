import 'package:meta/meta.dart';

import '../common/money.dart';

/// How a line item is treated for GST.
///
/// Most dental treatment is a healthcare service by a clinical establishment
/// and is exempt (SAC 9993). Cosmetic procedures (e.g. whitening) and goods
/// sold over the counter are taxable. The clinic's CA should confirm the
/// setting for each procedure; this engine only applies what is configured.
enum TaxTreatment { exempt, taxable }

/// Intra-state supplies charge CGST + SGST; inter-state supplies charge IGST.
enum SupplyType { intraState, interState }

@immutable
class TaxProfile {
  const TaxProfile.exempt({this.code = '999312'})
      : treatment = TaxTreatment.exempt,
        rateBps = 0;
  const TaxProfile.taxable({required this.rateBps, required this.code})
      : treatment = TaxTreatment.taxable,
        assert(rateBps > 0);

  final TaxTreatment treatment;

  /// Total GST rate in basis points (1800 = 18%).
  final int rateBps;

  /// SAC (services) or HSN (goods) code printed on the invoice.
  final String code;
}

/// Decides the supply type from state codes (two-digit GST state codes, e.g. "29" Karnataka).
/// When the patient's state is unknown, the supply is treated as intra-state
/// (place of supply = supplier's location).
SupplyType supplyTypeFor({required String branchStateCode, String? patientStateCode}) {
  if (patientStateCode == null || patientStateCode.isEmpty) return SupplyType.intraState;
  return patientStateCode == branchStateCode ? SupplyType.intraState : SupplyType.interState;
}

@immutable
class InvoiceLineInput {
  const InvoiceLineInput({
    required this.description,
    required this.unitPrice,
    required this.tax,
    this.quantity = 1,
    this.discount = Money.none,
    this.priceIncludesTax = false,
  }) : assert(quantity > 0);

  final String description;
  final Money unitPrice;
  final int quantity;

  /// Discount on the whole line (not per unit).
  final Money discount;
  final TaxProfile tax;

  /// When true, `unitPrice` is the price the patient pays, GST included.
  final bool priceIncludesTax;
}

@immutable
class TaxedLine {
  const TaxedLine({
    required this.input,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
  });

  final InvoiceLineInput input;
  final Money taxableValue;
  final Money cgst;
  final Money sgst;
  final Money igst;

  Money get totalTax => cgst + sgst + igst;
  Money get total => taxableValue + totalTax;
}

TaxedLine taxLine(InvoiceLineInput line, SupplyType supply) {
  final gross = line.unitPrice.times(line.quantity) - line.discount;
  if (gross.isNegative) {
    throw ArgumentError('Discount exceeds line amount for "${line.description}"');
  }
  final rate = line.tax.treatment == TaxTreatment.exempt ? 0 : line.tax.rateBps;
  if (rate == 0) {
    return TaxedLine(input: line, taxableValue: gross, cgst: Money.none, sgst: Money.none, igst: Money.none);
  }

  final Money taxable;
  final Money totalTax;
  if (line.priceIncludesTax) {
    taxable = Money(roundDiv(gross.paise * 10000, 10000 + rate));
    totalTax = gross - taxable;
  } else {
    taxable = gross;
    totalTax = supply == SupplyType.intraState
        ? taxable.percentBps(rate ~/ 2) + taxable.percentBps(rate - rate ~/ 2)
        : taxable.percentBps(rate);
  }

  if (supply == SupplyType.interState) {
    return TaxedLine(input: line, taxableValue: taxable, cgst: Money.none, sgst: Money.none, igst: totalTax);
  }
  final cgst = Money(roundDiv(totalTax.paise, 2));
  return TaxedLine(input: line, taxableValue: taxable, cgst: cgst, sgst: totalTax - cgst, igst: Money.none);
}

@immutable
class InvoiceTotals {
  const InvoiceTotals(this.lines);
  final List<TaxedLine> lines;

  Money get taxableValue => Money.sum(lines.map((l) => l.taxableValue));
  Money get exemptValue => Money.sum(lines
      .where((l) => l.input.tax.treatment == TaxTreatment.exempt)
      .map((l) => l.taxableValue));
  Money get cgst => Money.sum(lines.map((l) => l.cgst));
  Money get sgst => Money.sum(lines.map((l) => l.sgst));
  Money get igst => Money.sum(lines.map((l) => l.igst));
  Money get totalTax => cgst + sgst + igst;
  Money get grandTotal => taxableValue + totalTax;
}

InvoiceTotals computeInvoice(Iterable<InvoiceLineInput> lines, SupplyType supply) =>
    InvoiceTotals([for (final l in lines) taxLine(l, supply)]);

// ---------------------------------------------------------------------------
// GSTIN
// ---------------------------------------------------------------------------

const _gstinChars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
final _gstinPattern = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');

/// Validates format and the mod-36 check digit of a 15-character GSTIN.
bool isValidGstin(String input) {
  final gstin = input.trim().toUpperCase();
  if (!_gstinPattern.hasMatch(gstin)) return false;
  final state = int.parse(gstin.substring(0, 2));
  if (state < 1 || (state > 38 && state != 97 && state != 99)) return false;
  return gstin[14] == gstinCheckChar(gstin.substring(0, 14));
}

String gstinCheckChar(String first14) {
  var sum = 0;
  for (var i = 0; i < 14; i++) {
    final value = _gstinChars.indexOf(first14[i]);
    final product = value * (i.isEven ? 1 : 2);
    sum += product ~/ 36 + product % 36;
  }
  return _gstinChars[(36 - sum % 36) % 36];
}

/// The state code embedded in a GSTIN (first two digits).
String gstinStateCode(String gstin) => gstin.substring(0, 2);
