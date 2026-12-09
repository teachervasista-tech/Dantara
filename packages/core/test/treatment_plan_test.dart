import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

TreatmentPlan samplePlan({Money planDiscount = Money.none}) => TreatmentPlan(
      id: 'p1',
      planDiscount: planDiscount,
      items: [
        PlanItem(id: 'scale', procedureCode: 'SCL', description: 'Scaling', price: Money.rupees(1500), phase: 1),
        PlanItem(
          id: 'fill',
          procedureCode: 'CMP',
          description: 'Composite filling',
          tooth: Tooth(26),
          surfaces: {ToothSurface.occlusal, ToothSurface.mesial},
          price: Money.rupees(2000),
          phase: 2,
        ),
        // Tooth 36: option A = RCT + crown, option B = extraction + implant.
        PlanItem(
          id: 'rct',
          procedureCode: 'RCT',
          description: 'Root canal',
          tooth: Tooth(36),
          price: Money.rupees(6000),
          phase: 2,
          optionGroup: '36',
          optionKey: 'A',
          optionLabel: 'Save the tooth',
        ),
        PlanItem(
          id: 'crown',
          procedureCode: 'CRN',
          description: 'Zirconia crown',
          tooth: Tooth(36),
          price: Money.rupees(12000),
          phase: 3,
          optionGroup: '36',
          optionKey: 'A',
        ),
        PlanItem(
          id: 'ext',
          procedureCode: 'EXT',
          description: 'Extraction',
          tooth: Tooth(36),
          price: Money.rupees(1500),
          phase: 2,
          optionGroup: '36',
          optionKey: 'B',
          optionLabel: 'Replace with implant',
        ),
        PlanItem(
          id: 'imp',
          procedureCode: 'IMP',
          description: 'Implant with crown',
          tooth: Tooth(36),
          price: Money.rupees(35000),
          phase: 4,
          optionGroup: '36',
          optionKey: 'B',
        ),
        PlanItem(
          id: 'white',
          procedureCode: 'WHT',
          description: 'Whitening',
          price: Money.rupees(8000),
          phase: 4,
          tax: const TaxProfile.taxable(rateBps: 1800, code: '999722'),
        ),
      ],
    );

void main() {
  test('recommended option is selected by default', () {
    final plan = samplePlan();
    expect(plan.optionGroups, {'36': ['A', 'B']});
    expect(plan.selectedItems().map((i) => i.id), ['scale', 'fill', 'rct', 'crown', 'white']);
  });

  test('estimate with default option', () {
    final e = samplePlan().estimate();
    expect(e.subtotal, Money.rupees(1500 + 2000 + 6000 + 12000 + 8000));
    expect(e.tax.totalTax, Money.rupees(1440)); // 18% on whitening only
    expect(e.total, Money.rupees(29500 + 1440));
    expect(e.visits, 4);
  });

  test('choosing the alternative changes the items and total', () {
    final e = samplePlan().estimate(selection: {'36': 'B'});
    expect(e.items.map((i) => i.id), ['scale', 'fill', 'ext', 'imp', 'white']);
    expect(e.subtotal, Money.rupees(1500 + 2000 + 1500 + 35000 + 8000));
  });

  test('unknown option is rejected', () {
    expect(() => samplePlan().estimate(selection: {'36': 'Z'}), throwsArgumentError);
    expect(() => samplePlan().estimate(selection: {'99': 'A'}), throwsArgumentError);
  });

  test('plan discount is spread across items and reduces tax proportionally', () {
    final e = samplePlan(planDiscount: Money.rupees(2950)).estimate();
    // 10% of 29,500 → each item gets 10% off, so whitening taxable becomes 7,200.
    expect(e.tax.taxableValue, Money.rupees(29500 - 2950));
    expect(e.tax.totalTax, Money.rupees(1296));
    final discounts = e.tax.lines.map((l) => l.input.discount.paise).fold(0, (a, b) => a + b);
    expect(discounts, Money.rupees(2950).paise);
  });

  test('plan discount that does not divide evenly still sums exactly', () {
    final e = samplePlan(planDiscount: const Money(100001)).estimate();
    final discounts = e.tax.lines.map((l) => l.input.discount.paise).fold(0, (a, b) => a + b);
    expect(discounts, 100001);
  });

  test('plan discount larger than plan is rejected', () {
    expect(() => samplePlan(planDiscount: Money.rupees(999999)).estimate(), throwsArgumentError);
  });

  test('declined items drop out and phases are ordered', () {
    final plan = samplePlan();
    final declined = plan.copyWith(items: [
      for (final i in plan.items) i.id == 'white' ? i.copyWith(status: PlanItemStatus.declined) : i,
    ]);
    expect(declined.estimate().tax.totalTax, Money.none);
    expect(declined.byPhase().keys, [1, 2, 3]);
  });

  test('presenting creates a version; editing a presented plan reopens it as a draft', () {
    final v1 = samplePlan().present();
    expect((v1.version, v1.status), (1, PlanStatus.presented));
    expect(v1.present().version, 1, reason: 'presenting again without changes keeps the version');

    final edited = v1.edited(planDiscount: Money.rupees(500));
    expect((edited.version, edited.status), (1, PlanStatus.draft));
    expect(edited.present().version, 2);
  });

  test('accepted plans cannot be edited, and empty plans cannot be presented', () {
    final accepted = samplePlan().copyWith(status: PlanStatus.accepted);
    expect(() => accepted.edited(planDiscount: Money.rupees(1)), throwsStateError);
    expect(() => const TreatmentPlan(id: 'x', items: []).present(), throwsStateError);
  });

  test('editing rejects a plan discount larger than the plan', () {
    expect(() => samplePlan().edited(planDiscount: Money.rupees(999999)), throwsArgumentError);
  });

  test('declined alternatives no longer count as the recommended option', () {
    final plan = samplePlan();
    final choseB = plan.copyWith(items: [
      for (final i in plan.items) i.optionKey == 'A' ? i.copyWith(status: PlanItemStatus.declined) : i,
    ]);
    expect(choseB.optionGroups, {'36': ['B']});
    expect(choseB.selectedItems().map((i) => i.id), containsAll(['ext', 'imp']));
  });

  test('item edits: move visit, make and clear an alternative', () {
    final i = samplePlan().items.first;
    final alt = i.copyWith(phase: 3, optionGroup: 'scaling', optionKey: 'A', optionLabel: 'Basic');
    expect((alt.phase, alt.optionGroup, alt.optionKey, alt.optionLabel), (3, 'scaling', 'A', 'Basic'));
    final plain = alt.copyWith(clearOption: true);
    expect((plain.optionGroup, plain.optionKey, plain.optionLabel), (null, null, null));
    expect(i.copyWith(discount: Money.rupees(5000)).problem, isNotNull);
    expect(i.copyWith(phase: 0).problem, isNotNull);
    expect(i.problem, isNull);
  });

  test('plan round-trips through JSON (version snapshots)', () {
    final plan = samplePlan(planDiscount: Money.rupees(100)).present();
    final copy = TreatmentPlan.fromJson(plan.toJson());
    expect(copy.items.length, plan.items.length);
    expect(copy.items[1].displayName, plan.items[1].displayName);
    expect(copy.items.last.tax.rateBps, 1800);
    expect(copy.status, PlanStatus.presented);
    expect(copy.estimate().total, plan.estimate().total);
  });

  test('option labels fall back to the option key', () {
    final plan = samplePlan();
    expect(plan.optionLabel('36', 'A'), 'Save the tooth');
    expect(plan.optionLabel('36', 'Z'), 'Option Z');
  });

  test('display name includes tooth and surfaces', () {
    expect(samplePlan().items[1].displayName, 'Composite filling — 26 MO');
  });
}
