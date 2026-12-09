import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('geometry', () {
    const size = Size.square(40);

    test('center is occlusal', () {
      expect(surfaceAt(Tooth(36), const Offset(20, 20), size), ToothSurface.occlusal);
    });

    test('upper tooth: buccal on top, lingual at bottom', () {
      expect(surfaceAt(Tooth(16), const Offset(20, 2), size), ToothSurface.buccal);
      expect(surfaceAt(Tooth(16), const Offset(20, 38), size), ToothSurface.lingual);
    });

    test('lower tooth: lingual on top, buccal at bottom', () {
      expect(surfaceAt(Tooth(36), const Offset(20, 2), size), ToothSurface.lingual);
      expect(surfaceAt(Tooth(36), const Offset(20, 38), size), ToothSurface.buccal);
    });

    test('mesial faces the midline', () {
      // 16 is on the viewer's left half, so the midline is to its right.
      expect(surfaceAt(Tooth(16), const Offset(38, 20), size), ToothSurface.mesial);
      expect(surfaceAt(Tooth(16), const Offset(2, 20), size), ToothSurface.distal);
      // 26 is on the viewer's right half, so the midline is to its left.
      expect(surfaceAt(Tooth(26), const Offset(2, 20), size), ToothSurface.mesial);
      expect(surfaceAt(Tooth(46), const Offset(38, 20), size), ToothSurface.mesial);
    });

    test('every surface maps to a distinct side', () {
      for (final fdi in [11, 18, 21, 28, 31, 38, 41, 48, 55, 65, 75, 85]) {
        final t = Tooth(fdi);
        expect(ToothSurface.values.map((s) => sideOf(t, s)).toSet().length, 5, reason: '$fdi');
      }
    });
  });

  group('widget', () {
    Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
          MaterialApp(theme: DantaraTheme.light(), home: Scaffold(body: Center(child: child))),
        );

    testWidgets('adult chart shows 32 teeth, primary 20, mixed 52', (tester) async {
      await pump(tester, const Odontogram(findings: []));
      expect(find.byType(ToothCell), findsNWidgets(32));
      await pump(tester, const Odontogram(findings: [], dentition: Dentition.primary));
      expect(find.byType(ToothCell), findsNWidgets(20));
      await pump(tester, const Odontogram(findings: [], dentition: Dentition.mixed));
      expect(find.byType(ToothCell), findsNWidgets(52));
    });

    testWidgets('tapping the centre of 36 reports 36-O', (tester) async {
      Tooth? tappedTooth;
      ToothSurface? tappedSurface;
      await pump(
        tester,
        Odontogram(
          findings: const [],
          onTap: (t, s) {
            tappedTooth = t;
            tappedSurface = s;
          },
        ),
      );
      await tester.tap(find.byKey(const ValueKey('tooth-36')));
      expect(tappedTooth, Tooth(36));
      expect(tappedSurface, ToothSurface.occlusal);
    });

    testWidgets('findings appear in the semantics label and badges render', (tester) async {
      await pump(
        tester,
        Odontogram(findings: [
          ToothFinding(tooth: Tooth(36), condition: ToothCondition.caries, surfaces: {ToothSurface.occlusal}),
          ToothFinding(tooth: Tooth(46), condition: ToothCondition.rootCanal, status: FindingStatus.completed),
        ]),
      );
      expect(find.bySemanticsLabel(RegExp(r'Tooth 36, Lower left first molar: 36 O Caries')), findsOneWidget);
      expect(find.text('RCT'), findsOneWidget);
    });
  });
}
