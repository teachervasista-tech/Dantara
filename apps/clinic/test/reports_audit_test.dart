import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/offline/offline_repository.dart';
import 'package:dantara_clinic/data/offline/offline_store.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/features/common/formatting.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'offline_test.dart' show FlakyRepository;
import 'plans_billing_test.dart' show now, pumpApp, tapVisible;

Finder statValue(String key, String value) => find.descendant(of: find.byKey(Key(key)), matching: find.text(value));

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).first);
  await tester.pumpAndSettle();
}

void main() {
  group('Reports', () {
    testWidgets('shows the month by default and switches period', (tester) async {
      final h = await pumpApp(tester);
      final month = ClinicReport.compute(await h.repo.reportInput(ReportPeriod.month(now)), today: now);
      final week = ClinicReport.compute(await h.repo.reportInput(ReportPeriod.week(now)), today: now);
      await openTab(tester, 'Reports');

      expect(statValue('stat-appointments', '${month.appointments.total}'), findsOneWidget);
      expect(find.byKey(const Key('revenue')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('period-week')));
      await tester.pumpAndSettle();
      expect(statValue('stat-appointments', '${week.appointments.total}'), findsOneWidget);
    });

    testWidgets('copies the report as CSV', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

      await pumpApp(tester);
      await openTab(tester, 'Reports');
      await tester.tap(find.byKey(const Key('copy-csv')));
      await tester.pumpAndSettle();
      expect(copied, startsWith('Metric,Value'));
      expect(copied, contains('No-show rate'));
      expect(find.textContaining('copied as CSV'), findsOneWidget);
    });

    testWidgets('a payment shows up in collected', (tester) async {
      final h = await pumpApp(tester);
      final before = ClinicReport.compute(await h.repo.reportInput(ReportPeriod.month(now)), today: now);
      final asha = (await h.repo.searchPatients('Asha')).single;
      await h.repo.recordPayment(patientId: asha.id, amount: Money.rupees(500), method: PaymentMethod.cash);
      await openTab(tester, 'Reports');
      final after = before.collected + Money.rupees(500);
      expect(statValue('stat-collected', inr(after)), findsOneWidget);
    });
  });

  group('Audit log', () {
    testWidgets('owners can open it, search it and filter by table', (tester) async {
      final h = await pumpApp(tester);
      final a = (await h.repo.appointmentsOn(now)).firstWhere((x) => x.status == AppointmentStatus.booked);
      await h.repo.setAppointmentStatus(a, AppointmentStatus.confirmed);
      final asha = (await h.repo.searchPatients('Asha')).single;
      await h.repo.recordPayment(patientId: asha.id, amount: Money.rupees(300), method: PaymentMethod.upi);

      await openTab(tester, 'Settings');
      await tapVisible(tester, find.byKey(const Key('open-audit')));
      expect(find.text('Audit log'), findsWidgets);
      expect(find.textContaining('booked → confirmed'), findsOneWidget);
      expect(find.text('Payment added'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('audit-search')), 'asha');
      await tester.pumpAndSettle();
      expect(find.text('Payment added'), findsOneWidget);
      expect(find.textContaining('booked → confirmed'), a.patientName.contains('Asha') ? findsOneWidget : findsNothing);

      await tester.enterText(find.byKey(const Key('audit-search')), '');
      await tester.tap(find.byKey(const Key('audit-table')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(auditTableLabels['appointments']!).last);
      await tester.pumpAndSettle();
      expect(find.textContaining('booked → confirmed'), findsOneWidget);
      expect(find.text('Payment added'), findsNothing);
    });

    testWidgets('is hidden from staff who are not owners', (tester) async {
      final h = await pumpApp(tester);
      h.repo.role = 'front_desk';
      await openTab(tester, 'Settings');
      // meProvider was read before the switch; a fresh Settings build reads it again.
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      container.invalidate(meProvider);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('open-audit')), findsNothing);
      await expectLater(h.repo.auditLog(), throwsStateError);
    });
  });

  group('Offline banner', () {
    testWidgets('sign-out warns about changes not yet sent', (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final server = FlakyRepository(DemoRepository(today: now));
      final repo = OfflineRepository(server, MemoryOfflineStore(), clock: () => now, retryEvery: null);
      var signedOut = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repo),
            clockProvider.overrideWithValue(() => now),
            signOutProvider.overrideWithValue(() async => signedOut++),
          ],
          child: const DantaraApp(),
        ),
      );
      await tester.pumpAndSettle();
      server.down = true;
      final a = (await repo.appointmentsOn(now)).firstWhere((x) => x.status == AppointmentStatus.booked);
      await repo.setAppointmentStatus(a, AppointmentStatus.arrived);

      // Sign-out is in the menu on the signed-in person's name, not in Settings.
      await openTab(tester, 'Settings');
      expect(find.byKey(const Key('sign-out')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('account-menu')));
      await tapVisible(tester, find.byKey(const Key('sign-out')));
      expect(find.textContaining('1 change made offline has not been sent'), findsOneWidget);
      await tester.tap(find.text('Stay signed in'));
      await tester.pumpAndSettle();
      expect(signedOut, 0);

      await tapVisible(tester, find.byKey(const Key('account-menu')));
      await tapVisible(tester, find.byKey(const Key('sign-out')));
      await tester.tap(find.byKey(const Key('confirm-sign-out')));
      await tester.pumpAndSettle();
      expect(signedOut, 1);
    });

    testWidgets('on a phone, sign-out is under More', (tester) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var signedOut = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(DemoRepository(today: now)),
            clockProvider.overrideWithValue(() => now),
            signOutProvider.overrideWithValue(() async => signedOut++),
          ],
          child: const DantaraApp(),
        ),
      );
      await tester.pumpAndSettle();
      await openTab(tester, 'More');
      await tapVisible(tester, find.byKey(const Key('sign-out')));
      await tester.tap(find.byKey(const Key('confirm-sign-out')));
      await tester.pumpAndSettle();
      expect(signedOut, 1);
    });

    testWidgets('shows queued changes and clears after syncing', (tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final server = FlakyRepository(DemoRepository(today: now));
      final repo = OfflineRepository(server, MemoryOfflineStore(), clock: () => now, retryEvery: null);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [repositoryProvider.overrideWithValue(repo), clockProvider.overrideWithValue(() => now)],
          child: const DantaraApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync-banner')), findsNothing);

      server.down = true;
      final a = (await repo.appointmentsOn(now)).firstWhere((x) => x.status == AppointmentStatus.booked);
      await repo.setAppointmentStatus(a, AppointmentStatus.arrived);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync-banner')), findsOneWidget);
      expect(find.textContaining('1 change will be sent'), findsOneWidget);

      server.down = false;
      await tester.tap(find.byKey(const Key('sync-now')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync-banner')), findsNothing);
      expect((await server.demo.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.arrived);
    });
  });
}
