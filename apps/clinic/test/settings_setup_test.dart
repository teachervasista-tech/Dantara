import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'plans_billing_test.dart' show now, pumpApp, tapVisible;

Future<void> openSettingsPage(WidgetTester tester, String key) async {
  await tester.tap(find.text('Settings').first);
  await tester.pumpAndSettle();
  await tapVisible(tester, find.byKey(Key(key)));
}

void main() {
  group('Clinic details', () {
    testWidgets('the owner corrects the address; bills then print it', (tester) async {
      final h = await pumpApp(tester);
      await openSettingsPage(tester, 'open-clinic');
      await tester.enterText(find.byKey(const Key('clinic-address')), '12 Example Road\nBengaluru 560001');
      await tester.enterText(find.byKey(const Key('clinic-phone')), '4000 0000');
      await tapVisible(tester, find.byKey(const Key('save-clinic')));
      expect(find.text('Enter one phone number, with the area code for a landline.'), findsOneWidget);
      expect((await h.repo.clinicProfile()).address, contains('100 Feet Road'), reason: 'nothing is saved yet');

      await tester.enterText(find.byKey(const Key('clinic-phone')), '080 4000 1234');
      await tapVisible(tester, find.byKey(const Key('save-clinic')));
      expect(find.text('Clinic details saved'), findsOneWidget);
      expect(find.byKey(const Key('clinic-error')), findsNothing);
      final saved = await h.repo.clinicProfile();
      expect((saved.address, saved.phone), ('12 Example Road, Bengaluru 560001', '080 4000 1234'));
      expect(saved.invoicePrefix, 'DEMO', reason: 'GST and numbering are not touched');
    });

    for (final (role, canSave, canRename) in [('manager', true, false), ('front_desk', false, false)]) {
      testWidgets('what a $role can change', (tester) async {
        await pumpApp(tester, me: StaffMember(id: 'x', name: 'X', role: role));
        await openSettingsPage(tester, 'open-clinic');
        bool? enabled(String key) => tester.widget<TextField>(find.byKey(Key(key))).enabled;
        expect(enabled('clinic-name'), canRename);
        expect(enabled('clinic-address'), canSave);
        expect(find.byKey(const Key('save-clinic')), canSave ? findsOneWidget : findsNothing);
      });
    }

    testWidgets('Settings asks for a missing address', (tester) async {
      await pumpApp(tester, clinic: const ClinicProfile(clinicName: 'New Clinic', branchName: 'Main'));
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Add the address and phone number'), findsOneWidget);
    });
  });

  group('Staff and roles', () {
    testWidgets('invite someone, then cancel the invitation', (tester) async {
      final h = await pumpApp(tester);
      await openSettingsPage(tester, 'open-staff');
      expect(find.text('Team (3)'), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('staff-d1')), matching: find.text('You')), findsOneWidget);

      await tester.tap(find.byKey(const Key('invite-staff')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('invite-email')), 'not-an-email');
      await tester.enterText(find.byKey(const Key('invite-name')), 'Dr. Anu Varghese');
      await tester.tap(find.byKey(const Key('send-invite')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter their email address'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('invite-email')), ' Anu@Example.in ');
      await tester.enterText(find.byKey(const Key('invite-reg')), 'KSDC-9');
      await tester.tap(find.byKey(const Key('send-invite')));
      await tester.pumpAndSettle();
      expect(find.text('Invitation ready'), findsOneWidget);
      expect(find.textContaining('sign in with anu@example.in'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('invite-anu@example.in')), findsOneWidget);
      final invite = (await h.repo.staffInvites()).single;
      expect(invite.role, 'dentist');
      expect(invite.registrationNumber, 'KSDC-9');
      expect(invite.expiresAt, now.add(const Duration(days: 14)));

      await tester.tap(find.byKey(const ValueKey('revoke-anu@example.in')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel invitation').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('invite-anu@example.in')), findsNothing);
      expect(await h.repo.staffInvites(), isEmpty);
    });

    testWidgets('switch someone off and back on; your own role is locked', (tester) async {
      final h = await pumpApp(tester);
      await openSettingsPage(tester, 'open-staff');

      await tester.tap(find.byKey(const ValueKey('staff-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('staff-active')));
      await tester.tap(find.byKey(const Key('save-staff')));
      await tester.pumpAndSettle();
      expect(find.text('Switched off'), findsOneWidget);
      expect(find.text('Team (2)'), findsOneWidget);
      expect((await h.repo.staff()).firstWhere((s) => s.id == 's1').active, isFalse);

      await tester.tap(find.byKey(const ValueKey('staff-s1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('staff-active')));
      await tester.tap(find.byKey(const Key('save-staff')));
      await tester.pumpAndSettle();
      expect(find.text('Switched off'), findsNothing);

      // Your own record: role and the on/off switch are locked.
      await tester.tap(find.byKey(const ValueKey('staff-d1')));
      await tester.pumpAndSettle();
      expect(find.text('Your details'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byKey(const Key('staff-active'))).onChanged, isNull);
      expect(find.textContaining('cannot change your own role'), findsOneWidget);
    });

    testWidgets('a manager invites the front desk, but not clinical staff', (tester) async {
      final h = await pumpApp(tester);
      h.repo.role = 'manager';
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first)).invalidate(meProvider);
      await openSettingsPage(tester, 'open-staff');
      await tester.tap(find.byKey(const Key('invite-staff')));
      await tester.pumpAndSettle();
      expect(find.text('Only an owner can give access to clinical records.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('invite-role')));
      await tester.pumpAndSettle();
      expect(find.text('Accountant'), findsOneWidget);
      expect(find.text('Dentist'), findsNothing);
      await tester.tap(find.text('Accountant').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('invite-email')), 'books@example.in');
      await tester.enterText(find.byKey(const Key('invite-name')), 'Ravi');
      await tester.tap(find.byKey(const Key('send-invite')));
      await tester.pumpAndSettle();
      expect((await h.repo.staffInvites()).single.role, 'accountant');
      await expectLater(h.repo.inviteStaff(email: 'x@y.in', name: 'X', role: 'dentist'), throwsA(isA<ArgumentError>()));
    });

    testWidgets('staff who are not managers can only look', (tester) async {
      final h = await pumpApp(tester);
      h.repo.role = 'front_desk';
      ProviderScope.containerOf(tester.element(find.byType(Scaffold).first)).invalidate(meProvider);
      await openSettingsPage(tester, 'open-staff');
      expect(find.byKey(const Key('invite-staff')), findsNothing);
      expect(find.text('Only an owner or a manager can change staff.'), findsOneWidget);
      await expectLater(
        h.repo.inviteStaff(email: 'x@y.in', name: 'X', role: 'assistant'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('Chairs and opening hours', () {
    testWidgets('add and retire chairs; booked chairs stay', (tester) async {
      final h = await pumpApp(tester);
      await openSettingsPage(tester, 'open-chairs');

      await tester.tap(find.byKey(const Key('add-chair')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('chair-name')), 'chair 2');
      await tester.tap(find.byKey(const Key('save-chair')));
      await tester.pumpAndSettle();
      expect(find.text('There is already a chair called chair 2.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('chair-name')), 'Surgery room');
      await tester.tap(find.byKey(const Key('save-chair')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('chair-Surgery room')), findsOneWidget);
      expect((await h.repo.chairs()).map((c) => c.name), contains('Surgery room'));

      await tester.tap(find.byKey(const ValueKey('chair-menu-Surgery room')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retire'));
      await tester.pumpAndSettle();
      expect(find.text('Retired: kept for past appointments'), findsOneWidget);
      expect((await h.repo.chairs()).map((c) => c.name), isNot(contains('Surgery room')));

      // A chair with bookings ahead can't be retired.
      final booked = (await h.repo.appointmentsBetween(now, now.add(const Duration(days: 60)))).firstWhere((a) =>
          !{AppointmentStatus.cancelled, AppointmentStatus.noShow, AppointmentStatus.completed}.contains(a.status));
      await tester.tap(find.byKey(ValueKey('chair-menu-${booked.chairName}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retire'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Move them to another chair first'), findsOneWidget);
      expect((await h.repo.chairs()).map((c) => c.name), contains(booked.chairName));
    });

    testWidgets('change open days and slot length', (tester) async {
      final h = await pumpApp(tester);
      await openSettingsPage(tester, 'open-chairs');
      FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('save-hours')));
      expect(save().onPressed, isNull, reason: 'nothing changed yet');

      await tapVisible(tester, find.byKey(const ValueKey('day-7'))); // open on Sundays
      await tapVisible(tester, find.text('30 min'));
      await tapVisible(tester, find.byKey(const ValueKey('remove-session-1'))); // one long morning session
      expect(save().onPressed, isNotNull);
      await tapVisible(tester, find.byKey(const Key('save-hours')));
      expect(find.text('Opening hours saved.'), findsOneWidget);
      expect(h.repo.hours, const ClinicHours(sessions: [(open: 540, close: 810)], slotMinutes: 30, closedWeekdays: {}));

      // Closing every day is refused before it reaches the server.
      for (var d = 1; d <= 7; d++) {
        await tapVisible(tester, find.byKey(ValueKey('day-$d')));
      }
      expect(find.textContaining('at least one day a week'), findsOneWidget);
      expect(save().onPressed, isNull);
    });
  });
}
