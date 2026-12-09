import 'package:meta/meta.dart';

/// Tooth surfaces. For anterior teeth the occlusal surface is the incisal edge.
enum ToothSurface {
  mesial('M'),
  occlusal('O'),
  distal('D'),
  buccal('B'),
  lingual('L');

  const ToothSurface(this.code);
  final String code;

  static ToothSurface fromCode(String code) =>
      values.firstWhere((s) => s.code == code.toUpperCase(),
          orElse: () => code.toUpperCase() == 'I'
              ? ToothSurface.occlusal
              : throw ArgumentError('Unknown surface "$code"'));
}

enum Dentition { adult, primary, mixed }

enum Arch { upper, lower }

/// A tooth identified by its two-digit FDI (ISO 3950) number.
///
/// Permanent: quadrants 1–4, teeth 1–8 (11..48).
/// Primary:   quadrants 5–8, teeth 1–5 (51..85).
@immutable
class Tooth implements Comparable<Tooth> {
  factory Tooth(int fdi) {
    if (!isValidFdi(fdi)) throw ArgumentError.value(fdi, 'fdi', 'Not a valid FDI tooth number');
    return Tooth._(fdi);
  }
  const Tooth._(this.fdi);

  final int fdi;

  static bool isValidFdi(int fdi) {
    final q = fdi ~/ 10, t = fdi % 10;
    if (q >= 1 && q <= 4) return t >= 1 && t <= 8;
    if (q >= 5 && q <= 8) return t >= 1 && t <= 5;
    return false;
  }

  int get quadrant => fdi ~/ 10;
  int get position => fdi % 10;
  bool get isPrimary => quadrant >= 5;
  Arch get arch => (quadrant == 1 || quadrant == 2 || quadrant == 5 || quadrant == 6) ? Arch.upper : Arch.lower;

  /// True for teeth on the patient's right (quadrants 1, 4, 5, 8).
  bool get isPatientRight => const {1, 4, 5, 8}.contains(quadrant);

  /// Incisors and canines.
  bool get isAnterior => position <= 3;

  String get surfaceOcclusalLabel => isAnterior ? 'I' : 'O';

  String get name {
    final side = isPatientRight ? 'right' : 'left';
    final jaw = arch == Arch.upper ? 'Upper' : 'Lower';
    final kind = isPrimary ? _primaryNames[position - 1] : _permanentNames[position - 1];
    return '$jaw $side ${isPrimary ? 'primary ' : ''}$kind';
  }

  static const _permanentNames = [
    'central incisor', 'lateral incisor', 'canine', 'first premolar',
    'second premolar', 'first molar', 'second molar', 'third molar',
  ];
  static const _primaryNames = [
    'central incisor', 'lateral incisor', 'canine', 'first molar', 'second molar',
  ];

  /// Upper and lower rows for a dentition, in chart display order
  /// (viewer's left = patient's right).
  static ({List<Tooth> upper, List<Tooth> lower}) chartRows(Dentition d) {
    List<Tooth> q(int quadrant, int count, {required bool reverse}) {
      final list = [for (var i = 1; i <= count; i++) Tooth(quadrant * 10 + i)];
      return reverse ? list.reversed.toList() : list;
    }

    switch (d) {
      case Dentition.adult:
        return (
          upper: [...q(1, 8, reverse: true), ...q(2, 8, reverse: false)],
          lower: [...q(4, 8, reverse: true), ...q(3, 8, reverse: false)],
        );
      case Dentition.primary:
        return (
          upper: [...q(5, 5, reverse: true), ...q(6, 5, reverse: false)],
          lower: [...q(8, 5, reverse: true), ...q(7, 5, reverse: false)],
        );
      case Dentition.mixed:
        // Mixed charts show both sets; callers render primary rows inside permanent rows.
        return chartRows(Dentition.adult);
    }
  }

  @override
  int compareTo(Tooth other) => fdi.compareTo(other.fdi);
  @override
  bool operator ==(Object other) => other is Tooth && other.fdi == fdi;
  @override
  int get hashCode => fdi;
  @override
  String toString() => '$fdi';
}

/// Formats surfaces in conventional MODBL order, e.g. "MOD".
String formatSurfaces(Iterable<ToothSurface> surfaces, {Tooth? tooth}) {
  final sorted = surfaces.toSet().toList()..sort((a, b) => a.index.compareTo(b.index));
  return sorted
      .map((s) => s == ToothSurface.occlusal && tooth != null ? tooth.surfaceOcclusalLabel : s.code)
      .join();
}
