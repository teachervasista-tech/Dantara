import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/features/patients/register_patient_screen.dart';
import 'package:dantara_clinic/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final fixedNow = DateTime(2026, 12, 8, 10, 40);

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(DemoRepository(today: fixedNow)),
      clockProvider.overrideWithValue(() => fixedNow),
    ],
    child: const DantaraApp(),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('Indian mobile normalisation', () {
    expect(normalizeIndianMobile('+91 98765 43210'), '9876543210');
    expect(normalizeIndianMobile('09876543210'), '9876543210');
    expect(normalizeIndianMobile('5876543210'), isNull);
    expect(normalizeIndianMobile('98765'), isNull);
  });

  testWidgets('Today shows the day and seats a waiting patient', (tester) async {
    await pumpApp(tester);
    expect(find.text('Fatima Sheikh'), findsOneWidget);
    expect(find.text('In chair'), findsWidgets);
    // Fatima has arrived, so her primary action is "Seat".
    final inChairBefore = find.widgetWithText(Chip, 'In chair').evaluate().length;
    await tester.tap(find.widgetWithText(FilledButton, 'Seat'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(Chip, 'In chair').evaluate().length, inChairBefore + 1);
    expect(find.widgetWithText(FilledButton, 'Seat'), findsNothing);
  });

  testWidgets('registration requires data-processing consent', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Patients').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name')), 'Meera Krishnan');
    await tester.enterText(find.byKey(const Key('phone')), '98450 12345');
    await tester.enterText(find.byKey(const Key('age')), '52');
    await tester.ensureVisible(find.byKey(const Key('register')));
    await tester.tap(find.byKey(const Key('register')));
    await tester.pumpAndSettle();
    expect(find.textContaining('must consent'), findsOneWidget);

    await tester.tap(find.byKey(const Key('consent-data')));
    await tester.tap(find.byKey(const Key('register')));
    await tester.pumpAndSettle();
    // Lands on the new patient's record.
    expect(find.text('Meera Krishnan'), findsOneWidget);
    expect(find.textContaining('P0006'), findsOneWidget);
    // Agreed to messages with the wording that includes SMS.
    expect(find.textContaining('WhatsApp + SMS ✓'), findsOneWidget);
  });

  testWidgets('charting planned caries adds it to the treatment plan estimate', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Asha Rao'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Penicillin'), findsOneWidget);
    expect(find.textContaining('WhatsApp ✓'), findsOneWidget, reason: 'registered with the WhatsApp-only wording');

    await tester.tap(find.byKey(const ValueKey('tooth-16')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Upper right first molar'), findsOneWidget);
    await tester.tap(find.text('Plan treatment'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('save-finding')));
    await tester.tap(find.byKey(const Key('save-finding')));
    await tester.pumpAndSettle();
    expect(find.text('16 O Caries'), findsOneWidget);

    await tester.tap(find.text('Treatment plan'));
    await tester.pumpAndSettle();
    expect(find.text('Composite filling — 16 O'), findsOneWidget);
    // Seeded crown 12,000 + filling 2,000 + new filling 2,000; all exempt from GST.
    expect(find.text('₹16,000'), findsNWidgets(2));
    expect(find.text('CGST'), findsNothing);
  });
}
