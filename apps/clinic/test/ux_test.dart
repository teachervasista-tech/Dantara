import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payments_messaging_test.dart' show billRootCanal;
import 'plans_billing_test.dart' show now;

const phone = Size(390, 844);
const desktop = Size(1280, 1100);

/// Asha with a long list of alerts, as an older patient may have.
class _ManyAlerts extends DemoRepository {
  _ManyAlerts() : super(today: now);

  static const alerts = [
    MedicalAlert(kind: 'allergy', description: 'Penicillin allergy (anaphylaxis in 2019)', severity: 'high'),
    MedicalAlert(kind: 'medication', description: 'Warfarin 5 mg daily, check INR', severity: 'high'),
    MedicalAlert(kind: 'condition', description: 'Prosthetic heart valve', severity: 'high'),
    MedicalAlert(kind: 'allergy', description: 'Latex allergy', severity: 'high'),
    MedicalAlert(kind: 'condition', description: 'Type 2 diabetes, controlled'),
    MedicalAlert(kind: 'condition', description: 'Hypertension'),
  ];

  @override
  Future<Patient> getPatient(String id) async {
    final p = await super.getPatient(id);
    return Patient(id: p.id, code: p.code, fullName: p.fullName, phone: p.phone, alerts: alerts);
  }
}

Future<DemoRepository> pump(WidgetTester tester, Size size, {DemoRepository? repo, double textScale = 1}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final r = repo ?? DemoRepository(today: now);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(r), clockProvider.overrideWithValue(() => now)],
      child: const DantaraApp(),
    ),
  );
  await tester.pumpAndSettle();
  return r;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phones show five labelled destinations; More has the rest', (tester) async {
    await pump(tester, phone);
    final bar = find.byType(NavigationBar);
    expect(find.descendant(of: bar, matching: find.byType(NavigationDestination)), findsNWidgets(5));
    for (final label in ['Today', 'Schedule', 'Patients', 'Billing', 'More']) {
      expect(find.descendant(of: bar, matching: find.text(label)), findsOneWidget);
    }
    await tap(tester, find.text('More'));
    await tap(tester, find.byKey(const ValueKey('more-Settings')));
    expect(find.text('Procedure catalogue'), findsOneWidget);
  });

  testWidgets('Ctrl+K finds a patient from any screen', (tester) async {
    await pump(tester, desktop);
    await tap(tester, find.text('Reports').first);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('picker-search')), 'Priya');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Priya Nair'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.widgetWithText(AppBar, 'Priya Nair'), findsOneWidget);
  });

  testWidgets('every medical alert is shown in full on a phone', (tester) async {
    await pump(tester, phone, repo: _ManyAlerts());
    await tap(tester, find.text('Patients'));
    await tap(tester, find.text('Asha Rao'));
    for (final a in _ManyAlerts.alerts) {
      expect(find.text(a.description).hitTestable(), findsOneWidget, reason: a.description);
    }
    expect(find.widgetWithText(Tab, 'Chart').hitTestable(), findsOneWidget);
  });

  testWidgets('a bill opens the patient\'s Billing tab, again after moving to another tab', (tester) async {
    final repo = await pump(tester, desktop);
    final inv = await billRootCanal(repo);
    for (var i = 0; i < 2; i++) {
      await tap(tester, find.text('Billing').first);
      await tap(tester, find.byKey(const ValueKey('billing-due')));
      await tap(tester, find.byKey(ValueKey('invoice-${inv.number}')));
      expect(find.byKey(const Key('record-payment')).hitTestable(), findsOneWidget);
      await tap(tester, find.widgetWithText(Tab, 'Chart'));
      expect(find.byKey(const Key('record-payment')).hitTestable(), findsNothing);
    }
    await tap(tester, find.text('Billing').first);
    await tap(tester, find.byKey(const ValueKey('billing-paid')));
    expect(find.text('No paid invoices yet'), findsOneWidget);
  });

  testWidgets('cancelling an appointment asks first', (tester) async {
    final repo = await pump(tester, desktop);
    final priya = (await repo.appointmentsOn(now)).firstWhere((a) => a.patientName == 'Priya Nair');
    Future<AppointmentStatus> status() async =>
        (await repo.appointmentsOn(now)).firstWhere((a) => a.id == priya.id).status;

    await tap(tester, find.text('Schedule').first);
    await tap(tester, find.byKey(ValueKey('appt-${priya.id}')));
    await tap(tester, find.byKey(const Key('move-cancelled')));
    await tap(tester, find.text('Keep appointment'));
    expect(await status(), priya.status);

    await tap(tester, find.byKey(const Key('move-cancelled')));
    await tap(tester, find.byKey(const Key('confirm-end-visit')));
    expect(await status(), AppointmentStatus.cancelled);
    expect(find.byKey(const Key('move-cancelled')), findsNothing, reason: 'the sheet closes');
  });

  testWidgets('a count on Today shows only those visits', (tester) async {
    await pump(tester, desktop);
    await tap(tester, find.byKey(const ValueKey('today-waiting')));
    expect(find.text('Fatima Sheikh'), findsOneWidget);
    expect(find.text('Priya Nair'), findsNothing);
    await tap(tester, find.text('Show all visits'));
    expect(find.text('Priya Nair'), findsOneWidget);
  });

  testWidgets('main screens fit a phone with large text', (tester) async {
    final repo = await pump(tester, phone, textScale: 1.3);
    await billRootCanal(repo);
    for (final screen in ['Schedule', 'Patients', 'Billing', 'Today']) {
      await tap(tester, find.descendant(of: find.byType(NavigationBar), matching: find.text(screen)));
      expect(tester.takeException(), isNull, reason: screen);
    }
    await tap(tester, find.text('More'));
    await tap(tester, find.byKey(const ValueKey('more-Reports')));
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('Patients'));
    await tap(tester, find.text('Asha Rao'));
    await tap(tester, find.widgetWithText(Tab, 'Billing'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the time column stays put when the chairs scroll sideways', (tester) async {
    await pump(tester, phone);
    await tap(tester, find.text('Schedule').first);
    final before = tester.getTopLeft(find.text('11 AM'));
    final header = tester.getTopLeft(find.textContaining('Chair 1 ·')).dx;
    await tester.dragFrom(const Offset(200, 600), const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('11 AM')), before);
    expect(tester.getTopLeft(find.textContaining('Chair 1 ·')).dx, lessThan(header), reason: 'names follow the grid');
  });
}
