import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

import 'treatment_plan_test.dart' show samplePlan;

final at = DateTime(2026, 12, 8, 11);

void main() {
  test('accepting everything with the recommended option', () {
    final plan = samplePlan().present();
    final d = decidePlan(plan, at: at);
    expect(d.status, PlanStatus.accepted);
    expect(d.selection, {'36': 'A'});
    expect(d.acceptedItemIds, {'scale', 'fill', 'rct', 'crown', 'white'});
    expect(d.declinedItemIds, {'ext', 'imp'}, reason: 'the option not chosen is declined');
    expect(d.version, 1);
  });

  test('choosing the alternative is still a full acceptance', () {
    final d = decidePlan(samplePlan().present(), at: at, selection: {'36': 'B'});
    expect(d.status, PlanStatus.accepted);
    expect(d.declinedItemIds, {'rct', 'crown'});
  });

  test('declining an item makes it a partial acceptance', () {
    final d = decidePlan(samplePlan().present(), at: at, declined: {'white'});
    expect(d.status, PlanStatus.partiallyAccepted);
    expect(d.declinedItemIds, containsAll(['white', 'ext', 'imp']));
    expect(d.acceptedItemIds, isNot(contains('white')));
  });

  test('declining everything declines the plan', () {
    final d = decidePlan(samplePlan().present(), at: at, declineAll: true);
    expect(d.status, PlanStatus.declined);
    expect(d.acceptedItemIds, isEmpty);
    expect(d.isAcceptance, isFalse);
  });

  test('a draft plan cannot be decided, and unknown items cannot be declined', () {
    expect(() => decidePlan(samplePlan(), at: at), throwsStateError);
    expect(() => decidePlan(samplePlan().present(), at: at, declined: {'ext'}), throwsArgumentError,
        reason: 'ext is in the option that was not chosen');
  });

  test('completed treatment cannot be declined', () {
    final plan = samplePlan();
    final done = plan
        .copyWith(items: [for (final i in plan.items) i.id == 'scale' ? i.copyWith(status: PlanItemStatus.completed) : i])
        .present();
    expect(() => decidePlan(done, at: at, declined: {'scale'}), throwsArgumentError);
    expect(() => decidePlan(done, at: at, declineAll: true), throwsArgumentError);
  });

  test('applying a decision marks items and sets the status', () {
    final plan = samplePlan().present();
    final after = applyDecision(plan, decidePlan(plan, at: at, declined: {'white'}));
    expect(after.status, PlanStatus.partiallyAccepted);
    expect(after.isEditable, isFalse);
    final declined = after.items.where((i) => i.status == PlanItemStatus.declined).map((i) => i.id);
    expect(declined, unorderedEquals(['white', 'ext', 'imp']));
    // Only the accepted work remains in the estimate.
    expect(after.estimate().items.map((i) => i.id), ['scale', 'fill', 'rct', 'crown']);
  });

  test('a decision on an old version is refused', () {
    final v1 = samplePlan().present();
    final decision = decidePlan(v1, at: at);
    final v2 = v1.edited(planDiscount: Money.rupees(100)).present();
    expect(() => applyDecision(v2, decision), throwsStateError);
  });

  test('version snapshot round-trips and keeps the supply type', () {
    final plan = samplePlan().present();
    final v = PlanVersion.of(plan, supply: SupplyType.interState, at: at);
    final copy = PlanVersion.fromJson(v.toJson(), version: 1);
    expect(copy.supply, SupplyType.interState);
    expect(copy.recommendedTotal, v.recommendedTotal);
    expect(copy.plan.items.map((i) => i.id), plan.items.map((i) => i.id));
    expect(() => PlanVersion.of(samplePlan(), supply: SupplyType.intraState, at: at), throwsStateError);
  });
}
