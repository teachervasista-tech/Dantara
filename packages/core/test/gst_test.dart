import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

const whitening = TaxProfile.taxable(rateBps: 1800, code: '999722');

void main() {
  group('taxLine', () {
    test('exempt dental treatment carries no tax', () {
      final l = taxLine(
        InvoiceLineInput(description: 'RCT', unitPrice: Money.rupees(6000), tax: const TaxProfile.exempt()),
        SupplyType.intraState,
      );
      expect(l.taxableValue, Money.rupees(6000));
      expect(l.totalTax, Money.none);
      expect(l.total, Money.rupees(6000));
    });

    test('taxable intra-state splits into CGST and SGST', () {
      final l = taxLine(
        InvoiceLineInput(description: 'Whitening', unitPrice: Money.rupees(10000), tax: whitening),
        SupplyType.intraState,
      );
      expect(l.cgst, Money.rupees(900));
      expect(l.sgst, Money.rupees(900));
      expect(l.igst, Money.none);
      expect(l.total, Money.rupees(11800));
    });

    test('taxable inter-state charges IGST', () {
      final l = taxLine(
        InvoiceLineInput(description: 'Whitening', unitPrice: Money.rupees(10000), tax: whitening),
        SupplyType.interState,
      );
      expect(l.igst, Money.rupees(1800));
      expect(l.cgst + l.sgst, Money.none);
    });

    test('tax-inclusive price keeps the quoted total exactly', () {
      final l = taxLine(
        InvoiceLineInput(
          description: 'Whitening',
          unitPrice: const Money(999900),
          tax: whitening,
          priceIncludesTax: true,
        ),
        SupplyType.intraState,
      );
      expect(l.total, const Money(999900));
      expect(l.taxableValue, const Money(847373)); // 9999 / 1.18 = 8473.73
      expect(l.cgst + l.sgst, const Money(152527));
      expect((l.cgst - l.sgst).paise.abs() <= 1, isTrue);
    });

    test('discount reduces the taxable value and quantity multiplies', () {
      final l = taxLine(
        InvoiceLineInput(
          description: 'Kit',
          unitPrice: Money.rupees(500),
          quantity: 3,
          discount: Money.rupees(100),
          tax: const TaxProfile.taxable(rateBps: 1200, code: '3306'),
        ),
        SupplyType.intraState,
      );
      expect(l.taxableValue, Money.rupees(1400));
      expect(l.totalTax, Money.rupees(168));
    });

    test('discount larger than the line is rejected', () {
      expect(
        () => taxLine(
          InvoiceLineInput(
            description: 'x',
            unitPrice: Money.rupees(100),
            discount: Money.rupees(101),
            tax: const TaxProfile.exempt(),
          ),
          SupplyType.intraState,
        ),
        throwsArgumentError,
      );
    });
  });

  test('invoice totals mix exempt and taxable lines', () {
    final totals = computeInvoice([
      InvoiceLineInput(description: 'Scaling', unitPrice: Money.rupees(1500), tax: const TaxProfile.exempt()),
      InvoiceLineInput(description: 'Whitening', unitPrice: Money.rupees(8000), tax: whitening),
    ], SupplyType.intraState);
    expect(totals.exemptValue, Money.rupees(1500));
    expect(totals.taxableValue, Money.rupees(9500));
    expect(totals.cgst, Money.rupees(720));
    expect(totals.grandTotal, Money.rupees(10940));
  });

  test('supply type from state codes', () {
    expect(supplyTypeFor(branchStateCode: '29'), SupplyType.intraState);
    expect(supplyTypeFor(branchStateCode: '29', patientStateCode: '29'), SupplyType.intraState);
    expect(supplyTypeFor(branchStateCode: '29', patientStateCode: '33'), SupplyType.interState);
  });

  group('GSTIN', () {
    test('accepts a valid GSTIN', () {
      final body = '29ABCDE1234F1Z';
      final gstin = body + gstinCheckChar(body);
      expect(isValidGstin(gstin), isTrue);
      expect(isValidGstin(gstin.toLowerCase()), isTrue);
      expect(isValidGstin('27AAPFU0939F1ZV'), isTrue);
      expect(gstinStateCode(gstin), '29');
    });

    test('rejects bad format, state or check digit', () {
      expect(isValidGstin('27AAPFU0939F1ZW'), isFalse);
      expect(isValidGstin('27AAPFU0939F1Z'), isFalse);
      expect(isValidGstin('00AAPFU0939F1ZV'), isFalse);
      expect(isValidGstin('27AAPFU0939F1XV'), isFalse);
    });
  });
}
