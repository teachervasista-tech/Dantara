import 'package:meta/meta.dart';

import '../billing/gst.dart';
import '../common/money.dart';
import '../teeth/fdi.dart';

enum PlanItemStatus { planned, scheduled, completed, declined }

enum PlanStatus { draft, presented, accepted, partiallyAccepted, declined, completed }

/// One procedure in a treatment plan, optionally tied to a tooth and surfaces.
///
/// Alternatives: items that share an [optionGroup] are alternatives to each other,
/// and items with the same [optionKey] inside a group form one option.
/// For example, group "36" with option "A" = RCT + crown and option "B" =
/// extraction + implant. The patient picks one option per group.
@immutable
class PlanItem {
  const PlanItem({
    required this.id,
    required this.procedureCode,
    required this.description,
    required this.price,
    this.tooth,
    this.surfaces = const {},
    this.phase = 1,
    this.optionGroup,
    this.optionKey,
    this.optionLabel,
    this.discount = Money.none,
    this.tax = const TaxProfile.exempt(),
    this.chairMinutes = 30,
    this.status = PlanItemStatus.planned,
  }) : assert((optionGroup == null) == (optionKey == null), 'optionGroup and optionKey go together');

  final String id;
  final String procedureCode;
  final String description;
  final Tooth? tooth;
  final Set<ToothSurface> surfaces;

  /// Visit/phase number for sequencing (e.g. 1 = scaling, 2 = fillings).
  final int phase;
  final String? optionGroup;
  final String? optionKey;
  final String? optionLabel;
  final Money price;
  final Money discount;
  final TaxProfile tax;
  final int chairMinutes;
  final PlanItemStatus status;

  bool get isAlternative => optionGroup != null;

  String get displayName {
    if (tooth == null) return description;
    final s = surfaces.isEmpty ? '' : ' ${formatSurfaces(surfaces, tooth: tooth)}';
    return '$description — ${tooth!.fdi}$s';
  }

  /// Pass [clearOption] to take the item out of its alternative group.
  PlanItem copyWith({
    PlanItemStatus? status,
    Money? discount,
    int? phase,
    String? optionGroup,
    String? optionKey,
    String? optionLabel,
    bool clearOption = false,
  }) {
    final group = clearOption ? null : (optionGroup ?? this.optionGroup);
    return PlanItem(
      id: id,
      procedureCode: procedureCode,
      description: description,
      price: price,
      tooth: tooth,
      surfaces: surfaces,
      phase: phase ?? this.phase,
      optionGroup: group,
      optionKey: group == null ? null : (optionKey ?? this.optionKey),
      optionLabel: group == null ? null : (optionLabel ?? this.optionLabel),
      discount: discount ?? this.discount,
      tax: tax,
      chairMinutes: chairMinutes,
      status: status ?? this.status,
    );
  }

  /// Checks an edit before it is saved; returns a message or null.
  String? get problem {
    if (phase < 1) return 'Visit number must be 1 or more';
    if (discount.isNegative) return 'Discount cannot be negative';
    if (discount > price) return 'Discount cannot be more than the price';
    if (isAlternative && (optionGroup!.trim().isEmpty || optionKey!.trim().isEmpty)) {
      return 'An alternative needs a group and an option';
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'procedure_code': procedureCode,
        'description': description,
        'tooth': tooth?.fdi,
        'surfaces': [for (final s in surfaces) s.code],
        'phase': phase,
        'option_group': optionGroup,
        'option_key': optionKey,
        'option_label': optionLabel,
        'price_paise': price.paise,
        'discount_paise': discount.paise,
        'tax_treatment': tax.treatment.name,
        'gst_rate_bps': tax.rateBps,
        'sac_hsn': tax.code,
        'chair_minutes': chairMinutes,
        'status': status.name,
      };

  factory PlanItem.fromJson(Map<String, Object?> j) => PlanItem(
        id: j['id']! as String,
        procedureCode: j['procedure_code']! as String,
        description: j['description']! as String,
        tooth: j['tooth'] == null ? null : Tooth(j['tooth']! as int),
        surfaces: {for (final s in (j['surfaces'] as List? ?? const []).cast<String>()) ToothSurface.fromCode(s)},
        phase: j['phase'] as int? ?? 1,
        optionGroup: j['option_group'] as String?,
        optionKey: j['option_key'] as String?,
        optionLabel: j['option_label'] as String?,
        price: Money(j['price_paise']! as int),
        discount: Money(j['discount_paise'] as int? ?? 0),
        tax: taxProfileFrom(
          treatment: j['tax_treatment'] as String? ?? 'exempt',
          rateBps: j['gst_rate_bps'] as int? ?? 0,
          code: j['sac_hsn'] as String? ?? '999312',
        ),
        chairMinutes: j['chair_minutes'] as int? ?? 30,
        status: PlanItemStatus.values.byName(j['status'] as String? ?? 'planned'),
      );
}

/// Builds a [TaxProfile] from stored columns.
TaxProfile taxProfileFrom({required String treatment, required int rateBps, required String code}) =>
    treatment == 'taxable' && rateBps > 0 ? TaxProfile.taxable(rateBps: rateBps, code: code) : TaxProfile.exempt(code: code);

@immutable
class PlanEstimate {
  const PlanEstimate({
    required this.items,
    required this.subtotal,
    required this.itemDiscounts,
    required this.planDiscount,
    required this.tax,
    required this.visits,
    required this.chairMinutes,
  });

  final List<PlanItem> items;
  final Money subtotal;
  final Money itemDiscounts;
  final Money planDiscount;
  final InvoiceTotals tax;
  final int visits;
  final int chairMinutes;

  Money get total => tax.grandTotal;
}

@immutable
class TreatmentPlan {
  const TreatmentPlan({
    required this.id,
    required this.items,
    this.title = 'Treatment plan',
    this.planDiscount = Money.none,
    this.version = 0,
    this.status = PlanStatus.draft,
  });

  final String id;
  final String title;
  final List<PlanItem> items;

  /// Discount on the whole plan, spread across selected items in proportion to value.
  final Money planDiscount;

  /// The last version shown to the patient; 0 until the plan is first presented.
  final int version;
  final PlanStatus status;

  /// Items can be added, edited or removed only before the patient decides.
  bool get isEditable => status == PlanStatus.draft || status == PlanStatus.presented;

  /// True once the patient has accepted all or part of the plan.
  bool get isAccepted => status == PlanStatus.accepted || status == PlanStatus.partiallyAccepted;

  /// Option groups and their option keys in insertion order, ignoring declined
  /// items. The first key is the recommended (default) option.
  Map<String, List<String>> get optionGroups {
    final groups = <String, List<String>>{};
    for (final i in items.where((i) => i.isAlternative && i.status != PlanItemStatus.declined)) {
      final keys = groups.putIfAbsent(i.optionGroup!, () => []);
      if (!keys.contains(i.optionKey)) keys.add(i.optionKey!);
    }
    return groups;
  }

  /// The label of an option (taken from the first item in it that has one).
  String optionLabel(String group, String key) {
    for (final i in items) {
      if (i.optionGroup == group && i.optionKey == key && (i.optionLabel?.isNotEmpty ?? false)) return i.optionLabel!;
    }
    return 'Option $key';
  }

  /// Fills in the recommended option for any group not in [selection].
  Map<String, String> resolveSelection([Map<String, String> selection = const {}]) {
    final groups = optionGroups;
    for (final entry in selection.entries) {
      final keys = groups[entry.key];
      if (keys == null || !keys.contains(entry.value)) {
        throw ArgumentError('Unknown option ${entry.value} for group ${entry.key}');
      }
    }
    return {for (final g in groups.entries) g.key: selection[g.key] ?? g.value.first};
  }

  List<PlanItem> selectedItems([Map<String, String> selection = const {}]) {
    final resolved = resolveSelection(selection);
    return items
        .where((i) => i.status != PlanItemStatus.declined)
        .where((i) => !i.isAlternative || resolved[i.optionGroup] == i.optionKey)
        .toList();
  }

  /// Each selected item's total discount: its own discount plus its share of
  /// the plan discount, split in proportion to value in whole paise.
  Map<String, Money> effectiveDiscounts([Map<String, String> selection = const {}]) {
    final chosen = selectedItems(selection);
    final afterItemDiscounts = Money.sum(chosen.map((i) => i.price - i.discount));
    if (planDiscount > afterItemDiscounts) {
      throw ArgumentError('Plan discount is larger than the plan value');
    }
    final shares = _allocate(planDiscount, [for (final i in chosen) i.price - i.discount]);
    return {for (var k = 0; k < chosen.length; k++) chosen[k].id: chosen[k].discount + shares[k]};
  }

  PlanEstimate estimate({
    Map<String, String> selection = const {},
    SupplyType supply = SupplyType.intraState,
  }) {
    final chosen = selectedItems(selection);
    final discounts = effectiveDiscounts(selection);
    final lines = [
      for (final i in chosen)
        InvoiceLineInput(description: i.displayName, unitPrice: i.price, discount: discounts[i.id]!, tax: i.tax),
    ];
    return PlanEstimate(
      items: chosen,
      subtotal: Money.sum(chosen.map((i) => i.price)),
      itemDiscounts: Money.sum(chosen.map((i) => i.discount)),
      planDiscount: planDiscount,
      tax: computeInvoice(lines, supply),
      visits: chosen.map((i) => i.phase).toSet().length,
      chairMinutes: chosen.fold(0, (sum, i) => sum + i.chairMinutes),
    );
  }

  /// Items grouped by phase, in phase order, for presenting a sequenced plan.
  Map<int, List<PlanItem>> byPhase([Map<String, String> selection = const {}]) => _groupByPhase(selectedItems(selection));

  /// Every item that is not declined, alternatives included, grouped by phase.
  Map<int, List<PlanItem>> allByPhase() => _groupByPhase(items.where((i) => i.status != PlanItemStatus.declined));

  static Map<int, List<PlanItem>> _groupByPhase(Iterable<PlanItem> items) {
    final result = <int, List<PlanItem>>{};
    for (final i in items) {
      result.putIfAbsent(i.phase, () => []).add(i);
    }
    return Map.fromEntries(result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  }

  TreatmentPlan copyWith({
    List<PlanItem>? items,
    Money? planDiscount,
    PlanStatus? status,
    String? title,
    int? version,
  }) =>
      TreatmentPlan(
        id: id,
        title: title ?? this.title,
        items: items ?? this.items,
        planDiscount: planDiscount ?? this.planDiscount,
        version: version ?? this.version,
        status: status ?? this.status,
      );

  /// The plan after a change by the clinic. A presented plan goes back to
  /// draft, so the patient is shown a new version before deciding.
  TreatmentPlan edited({List<PlanItem>? items, Money? planDiscount, String? title}) {
    if (!isEditable) {
      throw StateError('This plan was already ${_statusWord(status)}; start a new plan for further treatment.');
    }
    final next = copyWith(items: items, planDiscount: planDiscount, title: title, status: PlanStatus.draft);
    next.effectiveDiscounts(); // rejects a plan discount larger than the plan
    return next;
  }

  /// The plan once shown to the patient. Presenting a draft creates a new
  /// version; presenting an unchanged plan again keeps its version.
  TreatmentPlan present() {
    if (!isEditable) throw StateError('Only a draft plan can be presented.');
    if (selectedItems().isEmpty) throw StateError('Add at least one procedure before presenting the plan.');
    if (status == PlanStatus.presented) return this;
    return copyWith(version: version + 1, status: PlanStatus.presented);
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'version': version,
        'status': _snake(status.name),
        'plan_discount_paise': planDiscount.paise,
        'items': [for (final i in items) i.toJson()],
      };

  factory TreatmentPlan.fromJson(Map<String, Object?> j) => TreatmentPlan(
        id: j['id']! as String,
        title: j['title'] as String? ?? 'Treatment plan',
        version: j['version'] as int? ?? 0,
        status: planStatusFromDb(j['status'] as String? ?? 'draft'),
        planDiscount: Money(j['plan_discount_paise'] as int? ?? 0),
        items: [for (final i in (j['items'] as List? ?? const [])) PlanItem.fromJson((i as Map).cast<String, Object?>())],
      );
}

String _snake(String camel) => camel.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');

/// The database spelling of a plan status, e.g. `partially_accepted`.
String planStatusToDb(PlanStatus s) => _snake(s.name);
PlanStatus planStatusFromDb(String s) => PlanStatus.values.firstWhere((v) => _snake(v.name) == s);

String _statusWord(PlanStatus s) => switch (s) {
      PlanStatus.accepted => 'accepted',
      PlanStatus.partiallyAccepted => 'accepted in part',
      PlanStatus.declined => 'declined',
      PlanStatus.completed => 'completed',
      _ => s.name,
    };

/// Splits [total] across [weights] proportionally, in whole paise, with the
/// rounding remainder going to the largest weights first so shares sum exactly.
List<Money> _allocate(Money total, List<Money> weights) {
  if (weights.isEmpty || total.isZero) return [for (final _ in weights) Money.none];
  final weightSum = weights.fold<int>(0, (s, w) => s + w.paise);
  if (weightSum == 0) return [for (final _ in weights) Money.none];
  final shares = [for (final w in weights) total.paise * w.paise ~/ weightSum];
  var remainder = total.paise - shares.fold<int>(0, (s, x) => s + x);
  final order = List.generate(weights.length, (i) => i)
    ..sort((a, b) => weights[b].paise.compareTo(weights[a].paise));
  for (var k = 0; remainder > 0; k = (k + 1) % order.length) {
    shares[order[k]]++;
    remainder--;
  }
  return shares.map(Money.new).toList();
}
