import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

import 'treatment_plan_test.dart' show samplePlan;

TreatmentPlan acceptedWithDone(Set<String> done, {Money planDiscount = Money.none}) {
  final plan = samplePlan(planDiscount: planDiscount).present();
  final accepted = applyDecision(plan, decidePlan(plan, at: DateTime(2026, 12, 8)));
  return accepted.copyWith(items: [
    for (final i in accepted.items) done.contains(i.id) ? i.copyWith(status: PlanItemStatus.completed) : i,
  ]);
}

Invoice draft(List<BillableLine> lines, {String? patientState, String? gstin}) => draftInvoice(
      patientId: 'pt',
      patientName: 'Asha Rao',
      date: DateTime(2026, 12, 8),
      branchStateCode: '29',
      patientStateCode: patientState,
      customerGstin: gstin,
      billables: lines,
    );

void main() {
  test('only completed plan items can be billed', () {
    final plan = acceptedWithDone({'scale'});
    expect(billablePlanItems(plan, ['scale']).single.planItemId, 'scale');
    expect(() => billablePlanItems(plan, ['fill']), throwsArgumentError);
  });

  test('billing every item visit by visit adds up to the accepted plan total', () {
    final ids = ['scale', 'fill', 'rct', 'crown', 'white'];
    final plan = acceptedWithDone(ids.toSet(), planDiscount: const Money(100001));
    final perVisit = [
      for (final id in ids) draft(billablePlanItems(plan, [id])).total,
    ];
    expect(Money.sum(perVisit), plan.estimate().total);
  });

  test('intra-state invoice splits GST into CGST and SGST on taxable lines only', () {
    final plan = acceptedWithDone({'scale', 'white'});
    final inv = draft(billablePlanItems(plan, ['scale', 'white']));
    expect(inv.supply, SupplyType.intraState);
    expect(inv.placeOfSupply, '29');
    expect(inv.exemptValue, Money.rupees(1500));
    expect((inv.cgst, inv.sgst, inv.igst), (Money.rupees(720), Money.rupees(720), Money.none));
    expect(inv.total, Money.rupees(1500 + 8000 + 1440));
    expect(inv.hasTaxableLines, isTrue);
    expect(inv.planId, plan.id);
    expect(inv.planItemIds, {'scale', 'white'});
  });

  test('a patient from another state is billed IGST', () {
    final plan = acceptedWithDone({'white'});
    final inv = draft(billablePlanItems(plan, ['white']), patientState: '33');
    expect(inv.supply, SupplyType.interState);
    expect(inv.placeOfSupply, '33');
    expect(inv.igst, Money.rupees(1440));
  });

  test('a customer GSTIN decides the place of supply', () {
    final gstin = '33AAAAA0000A1Z${gstinCheckChar('33AAAAA0000A1Z')}';
    final plan = acceptedWithDone({'white'});
    final inv = draft(billablePlanItems(plan, ['white']), gstin: gstin.toLowerCase());
    expect(inv.customerGstin, gstin);
    expect(inv.supply, SupplyType.interState);
  });

  test('ad-hoc lines without a plan', () {
    final inv = draft([
      BillableLine(InvoiceLineInput(description: 'Consultation', unitPrice: Money.rupees(500), tax: const TaxProfile.exempt())),
    ]);
    expect(inv.planId, isNull);
    expect(inv.total, Money.rupees(500));
    expect(inv.isIssued, isFalse);
    expect(inv.issuedAs(id: 'i1', number: 'KRM/26-27/00001').isIssued, isTrue);
  });

  group('problems before issuing', () {
    final plan = acceptedWithDone({'scale', 'white'});
    test('empty invoice', () => expect(invoiceProblem(draft([]), branchGstin: null), isNotNull));
    test('exempt work needs no GSTIN', () {
      expect(invoiceProblem(draft(billablePlanItems(plan, ['scale'])), branchGstin: null), isNull);
    });
    test('taxable work needs the clinic GSTIN', () {
      expect(invoiceProblem(draft(billablePlanItems(plan, ['white'])), branchGstin: null), contains('GSTIN'));
      expect(invoiceProblem(draft(billablePlanItems(plan, ['white'])), branchGstin: '29ABCDE1234F1Z5'), isNull);
    });
    test('bad customer GSTIN', () {
      expect(invoiceProblem(draft(billablePlanItems(plan, ['scale']), gstin: '29ABCDE1234F1Z0'), branchGstin: null),
          contains('not valid'));
    });
    test('an item cannot be billed twice', () {
      expect(invoiceProblem(draft(billablePlanItems(plan, ['scale'])), branchGstin: null, alreadyBilled: {'scale'}),
          contains('already billed'));
    });
  });

  test('document title follows GST registration and taxability', () {
    expect(invoiceDocumentTitle(gstRegistered: true, hasTaxableLines: true), 'Tax Invoice');
    expect(invoiceDocumentTitle(gstRegistered: true, hasTaxableLines: false), 'Bill of Supply');
    expect(invoiceDocumentTitle(gstRegistered: false, hasTaxableLines: false), 'Bill');
  });

  test('amount in words uses lakh and crore', () {
    expect(amountInWords(Money.rupees(0)), 'Rupees Zero Only');
    expect(amountInWords(Money.rupees(15)), 'Rupees Fifteen Only');
    expect(amountInWords(Money.rupees(1440)), 'Rupees One Thousand Four Hundred Forty Only');
    expect(amountInWords(Money.rupees(30940)), 'Rupees Thirty Thousand Nine Hundred Forty Only');
    expect(amountInWords(Money.rupees(250000)), 'Rupees Two Lakh Fifty Thousand Only');
    expect(amountInWords(Money.rupees(12345678)), 'Rupees One Crore Twenty Three Lakh Forty Five Thousand Six Hundred Seventy Eight Only');
    expect(amountInWords(const Money(10050)), 'Rupees One Hundred and Fifty Paise Only');
  });

  test('state labels', () {
    expect(stateLabel('29'), '29 – Karnataka');
    expect(stateLabel('99'), '99');
  });
}
