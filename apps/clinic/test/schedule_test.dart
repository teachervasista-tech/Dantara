import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 8, 10, 40); // Tuesday

Future<DemoRepository> pumpApp(WidgetTester tester, {Size size = const Size(1280, 1100)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = DemoRepository(today: now);
  await tester.pumpWidget(ProviderScope(
    overrides: [repositoryProvider.overrideWithValue(repo), clockProvider.overrideWithValue(() => now)],
    child: const DantaraApp(),
  ));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> openSchedule(WidgetTester tester) async {
  await tester.tap(find.text('Schedule').first);
  await tester.pumpAndSettle();
}

Finder inColumn(String chairId, String text) => find.descendant(
      of: find.byKey(ValueKey('col-$chairId')),
      matching: find.textContaining(text, findRichText: true),
    );

/// Grid geometry: 2 px per minute from 9:00.
double yFor(int hour, int minute) => ((hour * 60 + minute) - 9 * 60) * 2.0;

void main() {
  testWidgets('day grid shows each chair and today\'s bookings', (tester) async {
    await pumpApp(tester);
    await openSchedule(tester);
    expect(find.textContaining('Chair 1 ·'), findsOneWidget);
    expect(find.textContaining('Chair 3 ·'), findsOneWidget);
    expect(inColumn('c2', 'Fatima Sheikh'), findsOneWidget);
    expect(inColumn('c1', 'Rahul Mehta'), findsOneWidget);
  });

  testWidgets('tap an empty slot to book it', (tester) async {
    final repo = await pumpApp(tester);
    await openSchedule(tester);
    final col = tester.getRect(find.byKey(const ValueKey('col-c3')));
    await tester.tapAt(Offset(col.left + 20, col.top + yFor(11, 0) + 5));
    await tester.pumpAndSettle();

    expect(find.text('Book appointment'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('picker-search')), 'Priya');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Priya Nair'));
    await tester.pumpAndSettle();
    final slot = tester.widget<ChoiceChip>(find.byKey(const Key('slot-11:00')));
    expect(slot.selected, isTrue);
    await tester.tap(find.byKey(const Key('booking-save')));
    await tester.pumpAndSettle();

    expect(inColumn('c3', 'Priya Nair'), findsOneWidget);
    final booked = (await repo.appointmentsOn(now)).where((a) => a.chairId == 'c3').single;
    expect(booked.startsAt, DateTime(2026, 12, 8, 11));
  });

  testWidgets('long-press and drag moves an appointment to another chair and time', (tester) async {
    final repo = await pumpApp(tester);
    await openSchedule(tester);
    final fatima = (await repo.appointmentsOn(now)).firstWhere((a) => a.patientName == 'Fatima Sheikh');
    final block = find.byKey(ValueKey('appt-${fatima.id}'));
    final from = tester.getCenter(block);
    final c2 = tester.getRect(find.byKey(const ValueKey('col-c2')));
    final c3 = tester.getRect(find.byKey(const ValueKey('col-c3')));

    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(10, 10));
    await tester.pump();
    await gesture.moveTo(from + Offset(c3.left - c2.left, yFor(12, 0) - yFor(10, 45)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final moved = (await repo.appointmentsOn(now)).firstWhere((a) => a.id == fatima.id);
    expect(moved.chairId, 'c3');
    expect(moved.startsAt, DateTime(2026, 12, 8, 12, 0));
    expect(moved.duration, fatima.duration);
    expect(find.textContaining('Moved Fatima Sheikh'), findsOneWidget);
  });

  testWidgets('dragging onto a busy chair is refused', (tester) async {
    final repo = await pumpApp(tester);
    await openSchedule(tester);
    final priya = (await repo.appointmentsOn(now)).firstWhere((a) => a.patientName == 'Priya Nair'); // Chair 2, 12:30
    final from = tester.getCenter(find.byKey(ValueKey('appt-${priya.id}')));
    final c1 = tester.getRect(find.byKey(const ValueKey('col-c1')));
    final c2 = tester.getRect(find.byKey(const ValueKey('col-c2')));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.moveBy(const Offset(10, 10));
    await tester.pump();
    // Venkat holds Chair 1 from 11:30 to 12:15.
    await gesture.moveTo(from + Offset(c1.left - c2.left, yFor(11, 45) - yFor(12, 30)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.textContaining('booked for Venkat Iyer'), findsOneWidget);
    final same = (await repo.appointmentsOn(now)).firstWhere((a) => a.id == priya.id);
    expect(same.chairId, 'c2');
  });

  testWidgets('walk-in registers a new patient and checks them into the soonest free chair', (tester) async {
    final repo = await pumpApp(tester);
    await tester.tap(find.text('Walk-in'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('picker-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('quick-name')), 'Imran Khan');
    await tester.enterText(find.byKey(const Key('quick-phone')), '9123456780');
    await tester.tap(find.byKey(const Key('quick-consent')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('quick-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Chair 3 is free at 10:40'), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking-save')));
    await tester.pumpAndSettle();

    final walkIn = (await repo.appointmentsOn(now)).firstWhere((a) => a.patientName == 'Imran Khan');
    expect(walkIn.status, AppointmentStatus.arrived);
    expect(walkIn.source, AppointmentSource.walkIn);
    expect(find.widgetWithText(FilledButton, 'Seat'), findsNWidgets(2));
  });

  testWidgets('recall queue: book an overdue recall', (tester) async {
    final repo = await pumpApp(tester);
    await openSchedule(tester);
    await tester.tap(find.textContaining('Recalls'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Overdue (1)'), findsOneWidget);
    expect(find.textContaining('12 days overdue'), findsOneWidget);

    final venkat = (await repo.recalls()).firstWhere((r) => r.patientName == 'Venkat Iyer');
    await tester.tap(find.byKey(ValueKey('recall-book-${venkat.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Book recall'), findsOneWidget);
    expect(find.text('Venkat Iyer'), findsWidgets);
    await tester.tap(find.byType(ChoiceChip).first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('booking-save')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Overdue'), findsNothing);
    expect((await repo.recalls()).firstWhere((r) => r.id == venkat.id).status, RecallStatus.booked);
    final booked = (await repo.appointmentsOn(now)).where((a) => a.patientName == 'Venkat Iyer').toList();
    expect(booked.any((a) => a.procedureName == 'Scaling & polishing'), isTrue);
  });

  testWidgets('completing a visit from the grid opens a recall', (tester) async {
    final repo = await pumpApp(tester);
    await openSchedule(tester);
    final rahul = (await repo.appointmentsOn(now)).firstWhere((a) => a.patientName == 'Rahul Mehta');
    await tester.tap(find.byKey(ValueKey('appt-${rahul.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('move-completed')));
    await tester.pumpAndSettle();
    expect((await repo.recalls()).any((r) => r.patientName == 'Rahul Mehta' && r.dueDate == DateTime(2027, 6, 6)), isTrue);
  });

  testWidgets('a completed visit can send after-care instructions on WhatsApp', (tester) async {
    final repo = await pumpApp(tester);
    await openSchedule(tester);
    final rahul = (await repo.appointmentsOn(now)).firstWhere((a) => a.patientName == 'Rahul Mehta');
    await tester.tap(find.byKey(ValueKey('appt-${rahul.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('send-aftercare')), findsNothing, reason: 'only once the visit is completed');
    await tester.tap(find.byKey(const Key('move-completed')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey('appt-${rahul.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('send-aftercare')));
    await tester.pumpAndSettle();
    final msg = (await repo.messageLog(patientId: rahul.patientId)).first;
    expect(msg.kind, MessageKind.postOp);
    expect(repo.messageVars(msg.id), {'procedure': rahul.procedureName ?? 'visit'});
    expect(find.byKey(const Key('send-aftercare')), findsNothing, reason: 'the sheet closes');
    expect(find.textContaining('After-care link'), findsOneWidget);
  });

  testWidgets('week view opens a day', (tester) async {
    await pumpApp(tester);
    await openSchedule(tester);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Week of 7 Dec'), findsOneWidget);
    expect(find.text('Sun 13 Dec'), findsOneWidget);
    expect(find.text('Closed'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('week-day-9')));
    await tester.pumpAndSettle();
    expect(find.text('Wed, 9 Dec 2026'), findsOneWidget);
  });

  testWidgets('waitlist: add a patient', (tester) async {
    await pumpApp(tester);
    await openSchedule(tester);
    await tester.tap(find.textContaining('Waitlist'));
    await tester.pumpAndSettle();
    expect(find.text('Venkat Iyer'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('picker-search')), 'Asha');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Asha Rao'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Saturdays');
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Saturdays'), findsOneWidget);
    expect(find.textContaining('Waitlist (2)'), findsOneWidget);
  });

  testWidgets('catalogue: edit a price', (tester) async {
    final repo = await pumpApp(tester);
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Procedure catalogue'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('proc-SCL')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('proc-price')), '1800');
    await tester.tap(find.byKey(const Key('proc-save')));
    await tester.pumpAndSettle();
    expect(find.text('₹1,800'), findsOneWidget);
    expect((await repo.procedures()).firstWhere((p) => p.code == 'SCL').price, Money.rupees(1800));
  });

  testWidgets('catalogue: write after-care instructions for patients', (tester) async {
    final repo = await pumpApp(tester);
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Procedure catalogue'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('proc-EXT')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('proc-EXT')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Keep biting on the gauze'), findsOneWidget, reason: 'the current advice is shown');
    await tester.enterText(find.byKey(const Key('proc-aftercare')), '  Bite on the gauze.\n\nNo straws today.  ');
    await tester.ensureVisible(find.byKey(const Key('proc-save')));
    await tester.tap(find.byKey(const Key('proc-save')));
    await tester.pumpAndSettle();
    final ext = (await repo.procedures()).firstWhere((p) => p.code == 'EXT');
    expect(ext.aftercareSteps, ['Bite on the gauze.', 'No straws today.']);
  });

  testWidgets('schedule fits a phone screen', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    await openSchedule(tester);
    expect(find.textContaining('Chair 1 ·'), findsOneWidget);
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Recalls'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Overdue'), findsOneWidget);
  });
}
