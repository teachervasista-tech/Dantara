import 'package:meta/meta.dart';

import '../billing/gst.dart';
import '../common/money.dart';
import 'treatment_plan.dart';

/// An immutable snapshot of a plan as it was shown to the patient. The patient
/// accepts a specific version, so later edits never change what they agreed to.
@immutable
class PlanVersion {
  const PlanVersion({
    required this.planId,
    required this.version,
    required this.plan,
    required this.supply,
    required this.createdAt,
  });

  /// Snapshots [plan] (which must already be presented) for storage.
  factory PlanVersion.of(TreatmentPlan plan, {required SupplyType supply, required DateTime at}) {
    if (plan.status != PlanStatus.presented || plan.version < 1) {
      throw StateError('Snapshot a plan after presenting it');
    }
    return PlanVersion(planId: plan.id, version: plan.version, plan: plan, supply: supply, createdAt: at);
  }

  final String planId;
  final int version;
  final TreatmentPlan plan;
  final SupplyType supply;
  final DateTime createdAt;

  /// Total with the recommended options, as stored alongside the snapshot.
  Money get recommendedTotal => plan.estimate(supply: supply).total;

  Map<String, Object?> toJson() => {
        'plan': plan.toJson(),
        'supply_type': supply == SupplyType.intraState ? 'intra_state' : 'inter_state',
        'presented_at': createdAt.toUtc().toIso8601String(),
      };

  factory PlanVersion.fromJson(Map<String, Object?> j, {required int version, DateTime? createdAt}) {
    final plan = TreatmentPlan.fromJson((j['plan']! as Map).cast<String, Object?>());
    return PlanVersion(
      planId: plan.id,
      version: version,
      plan: plan.copyWith(version: version, status: PlanStatus.presented),
      supply: j['supply_type'] == 'inter_state' ? SupplyType.interState : SupplyType.intraState,
      createdAt: createdAt ?? DateTime.parse(j['presented_at']! as String).toLocal(),
    );
  }
}

enum DecisionChannel { inClinic, patientLink }

/// What the patient decided about one presented version of a plan.
@immutable
class PlanDecision {
  const PlanDecision({
    required this.planId,
    required this.version,
    required this.selection,
    required this.acceptedItemIds,
    required this.declinedItemIds,
    required this.status,
    required this.at,
    this.signedName,
    this.signaturePath,
    this.channel = DecisionChannel.inClinic,
  });

  final String planId;
  final int version;

  /// The option chosen in each alternative group.
  final Map<String, String> selection;
  final Set<String> acceptedItemIds;

  /// Items the patient turned down, including the options they did not choose.
  final Set<String> declinedItemIds;

  /// [PlanStatus.accepted], [PlanStatus.partiallyAccepted] or [PlanStatus.declined].
  final PlanStatus status;
  final DateTime at;
  final String? signedName;
  final String? signaturePath;
  final DecisionChannel channel;

  bool get isAcceptance => acceptedItemIds.isNotEmpty;

  PlanDecision signed({required String name, String? signaturePath}) => PlanDecision(
        planId: planId,
        version: version,
        selection: selection,
        acceptedItemIds: acceptedItemIds,
        declinedItemIds: declinedItemIds,
        status: status,
        at: at,
        signedName: name,
        signaturePath: signaturePath,
        channel: channel,
      );
}

/// Works out the patient's decision on a presented [plan].
///
/// [selection] picks an option per alternative group (missing groups take the
/// recommended option). [declined] lists items in the chosen options that the
/// patient does not want now. Items already completed cannot be declined.
///
/// The plan is accepted when every chosen item is accepted, partially accepted
/// when some are declined, and declined when nothing is accepted.
PlanDecision decidePlan(
  TreatmentPlan plan, {
  required DateTime at,
  Map<String, String> selection = const {},
  Set<String> declined = const {},
  bool declineAll = false,
}) {
  if (plan.status != PlanStatus.presented) {
    throw StateError('Present the plan to the patient before recording a decision.');
  }
  final resolved = plan.resolveSelection(selection);
  final chosen = plan.selectedItems(resolved);
  final chosenIds = {for (final i in chosen) i.id};
  final unknown = declined.difference(chosenIds);
  if (unknown.isNotEmpty) throw ArgumentError('Declined items are not in the chosen options: $unknown');
  if (chosen.any((i) => i.status == PlanItemStatus.completed && (declineAll || declined.contains(i.id)))) {
    throw ArgumentError('Treatment already done cannot be declined');
  }

  final accepted = declineAll ? <String>{} : chosenIds.difference(declined);
  final open = plan.items.where((i) => i.status != PlanItemStatus.declined).map((i) => i.id).toSet();
  final status = accepted.isEmpty
      ? PlanStatus.declined
      : accepted.length < chosenIds.length
          ? PlanStatus.partiallyAccepted
          : PlanStatus.accepted;
  return PlanDecision(
    planId: plan.id,
    version: plan.version,
    selection: resolved,
    acceptedItemIds: accepted,
    declinedItemIds: open.difference(accepted),
    status: status,
    at: at,
  );
}

/// The plan after [decision]: declined items and unchosen options are marked
/// declined, and the plan takes the decision's status.
TreatmentPlan applyDecision(TreatmentPlan plan, PlanDecision decision) {
  if (plan.status != PlanStatus.presented || plan.version != decision.version) {
    throw StateError('The plan has changed since it was shown. Present it again before recording a decision.');
  }
  return plan.copyWith(
    status: decision.status,
    items: [
      for (final i in plan.items)
        decision.declinedItemIds.contains(i.id) ? i.copyWith(status: PlanItemStatus.declined) : i,
    ],
  );
}
