import 'package:meta/meta.dart';

import 'fdi.dart';

/// Conditions/procedures charted on a tooth.
enum ToothCondition {
  caries('Caries', surfaceLevel: true),
  restoration('Filling', surfaceLevel: true),
  missing('Missing'),
  crown('Crown'),
  rootCanal('Root canal treated'),
  implant('Implant'),
  bridgePontic('Bridge pontic'),
  fracture('Fracture'),
  mobility('Mobility'),
  periodontalPocket('Periodontal pocket'),
  impacted('Impacted'),
  extractionIndicated('Extraction indicated');

  const ToothCondition(this.label, {this.surfaceLevel = false});
  final String label;
  final bool surfaceLevel;
}

/// Lifecycle of a charted item: what was found, what is planned, what was done.
enum FindingStatus { existing, planned, completed }

@immutable
class ToothFinding {
  const ToothFinding({
    this.id,
    required this.tooth,
    required this.condition,
    this.surfaces = const {},
    this.status = FindingStatus.existing,
    this.note,
  });

  /// Null until saved.
  final String? id;
  final Tooth tooth;
  final ToothCondition condition;
  final Set<ToothSurface> surfaces;
  final FindingStatus status;
  final String? note;

  String get label {
    final s = surfaces.isEmpty ? '' : ' ${formatSurfaces(surfaces, tooth: tooth)}';
    return '${tooth.fdi}$s ${condition.label}';
  }

  ToothFinding copyWith({FindingStatus? status, Set<ToothSurface>? surfaces, String? note}) =>
      ToothFinding(
        id: id,
        tooth: tooth,
        condition: condition,
        surfaces: surfaces ?? this.surfaces,
        status: status ?? this.status,
        note: note ?? this.note,
      );
}
