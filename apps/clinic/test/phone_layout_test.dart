import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('phone layout renders Today and a patient chart without overflow', (tester) async {
    final now = DateTime(2026, 12, 8, 10, 40);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(DemoRepository(today: now)),
        clockProvider.overrideWithValue(() => now),
      ],
      child: const DantaraApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Asha Rao'), findsOneWidget);

    await tester.tap(find.text('Asha Rao'));
    await tester.pumpAndSettle();
    expect(find.text('Chart'), findsOneWidget);
    await tester.tap(find.text('Treatment plan'));
    await tester.pumpAndSettle();
    expect(find.text('Estimated total'), findsOneWidget);
  });
}
