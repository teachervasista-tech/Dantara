import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  test('valid and invalid FDI numbers', () {
    for (final n in [11, 18, 21, 28, 31, 38, 41, 48, 51, 55, 61, 65, 71, 75, 81, 85]) {
      expect(Tooth.isValidFdi(n), isTrue, reason: '$n');
    }
    for (final n in [10, 19, 49, 56, 86, 91, 0, 100]) {
      expect(Tooth.isValidFdi(n), isFalse, reason: '$n');
    }
    expect(() => Tooth(19), throwsArgumentError);
  });

  test('tooth properties', () {
    final t = Tooth(36);
    expect(t.arch, Arch.lower);
    expect(t.isPatientRight, isFalse);
    expect(t.isPrimary, isFalse);
    expect(t.name, 'Lower left first molar');
    expect(Tooth(55).name, 'Upper right primary second molar');
    expect(Tooth(11).surfaceOcclusalLabel, 'I');
  });

  test('chart rows run from patient right to left', () {
    final adult = Tooth.chartRows(Dentition.adult);
    expect(adult.upper.map((t) => t.fdi).take(9), [18, 17, 16, 15, 14, 13, 12, 11, 21]);
    expect(adult.lower.last.fdi, 38);
    expect(adult.upper.length + adult.lower.length, 32);
    final primary = Tooth.chartRows(Dentition.primary);
    expect(primary.upper.length + primary.lower.length, 20);
    expect(primary.lower.first.fdi, 85);
  });

  test('surfaces format in MODBL order with incisal on anteriors', () {
    expect(formatSurfaces({ToothSurface.distal, ToothSurface.mesial, ToothSurface.occlusal}), 'MOD');
    expect(formatSurfaces({ToothSurface.occlusal, ToothSurface.mesial}, tooth: Tooth(11)), 'MI');
    expect(ToothSurface.fromCode('i'), ToothSurface.occlusal);
  });
}
