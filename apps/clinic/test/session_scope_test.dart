import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/data/session_scope.dart';
import 'package:dantara_clinic/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'plans_billing_test.dart' show now, tapVisible;

// Signed in, the app runs inside SessionScope (AuthGate) rather than under the
// ProviderScope that demo mode and the other tests use. Every screen has to
// find the repository from there too.
void main() {
  testWidgets('every main screen loads inside a signed-in session', (tester) async {
    tester.view.physicalSize = const Size(1280, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var signedOut = false;

    await tester.pumpWidget(SessionScope(
      repository: DemoRepository(today: now),
      signOut: () async => signedOut = true,
      overrides: [clockProvider.overrideWithValue(() => now)],
      child: const DantaraApp(),
    ));
    await tester.pumpAndSettle();

    for (final screen in ['Today', 'Patients', 'Schedule', 'Billing', 'Reports', 'Settings']) {
      await tester.tap(find.text(screen).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Something went wrong'), findsNothing, reason: screen);
    }
    await tapVisible(tester, find.byKey(const Key('open-staff')));
    expect(find.textContaining('Something went wrong'), findsNothing, reason: 'Staff and roles');
    expect(find.text('Team (3)'), findsOneWidget);
    expect(signedOut, isFalse);
  });
}
