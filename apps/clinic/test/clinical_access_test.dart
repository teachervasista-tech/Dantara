import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/l10n/l10n.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'plans_billing_test.dart' show now;
import 'ux_test.dart' show pump, tap, phone, desktop;

void main() {
  Future<DemoRepository> open(WidgetTester tester, String role, {String path = '', Size size = desktop}) async {
    final repo = DemoRepository(today: now)..role = role;
    await pump(tester, size, repo: repo);
    final id = (await repo.searchPatients('Asha')).first.id;
    GoRouter.of(tester.element(find.byType(Scaffold).last)).go('/patients/$id$path');
    await tester.pumpAndSettle();
    return repo;
  }

  Finder tab(String label) => find.widgetWithText(Tab, label);

  group('reading clinical records', () {
    for (final role in ['owner', 'dentist', 'assistant']) {
      testWidgets('$role sees every tab', (tester) async {
        await open(tester, role);
        for (final t in ['Chart', 'Visits', 'Treatment plan', 'Files', 'Billing']) {
          expect(tab(t), findsOneWidget, reason: t);
        }
      });
    }

    for (final role in ['manager', 'front_desk', 'accountant']) {
      testWidgets('$role sees plans and billing only', (tester) async {
        await open(tester, role);
        for (final t in ['Treatment plan', 'Billing']) {
          expect(tab(t), findsOneWidget, reason: t);
        }
        for (final t in ['Chart', 'Visits', 'Files']) {
          expect(tab(t), findsNothing, reason: t);
        }
      });
    }

    testWidgets('links open the right tab, or the first one the role has', (tester) async {
      await open(tester, 'front_desk', path: '?tab=billing');
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 1);
      final id = (await DemoRepository(today: now).searchPatients('Asha')).first.id;
      GoRouter.of(tester.element(find.byType(Scaffold).last)).go('/patients/$id?tab=files');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
    });

    testWidgets('a visit note address is refused', (tester) async {
      await open(tester, 'front_desk', path: '/visits/new');
      expect(find.textContaining('Your role cannot open visit notes'), findsOneWidget);
      expect(find.byKey(const Key('cc')), findsNothing);
    });
  });

  group('signing', () {
    ButtonStyleButton sign(WidgetTester tester) => tester.widget(find.byKey(const Key('sign')));

    testWidgets('an assistant drafts but cannot sign or prescribe', (tester) async {
      await open(tester, 'assistant', path: '/visits/new');
      expect(sign(tester).onPressed, isNull);
      expect(find.byKey(const Key('who-signs')), findsOneWidget);
      expect(find.byKey(const Key('write-rx')), findsNothing);
      await tester.enterText(find.byKey(const Key('cc')), 'Pain');
      await tap(tester, find.byKey(const Key('save-draft')));
      expect(find.text('Draft saved.'), findsOneWidget);
    });

    testWidgets('a dentist signs their own notes, not a colleague\'s', (tester) async {
      await open(tester, 'dentist', path: '/visits/new');
      expect(sign(tester).onPressed, isNotNull);
      await tap(tester, find.byType(DropdownButtonFormField<StaffMember>));
      await tap(tester, find.text('Dr. Arjun Shetty').last);
      expect(sign(tester).onPressed, isNull);
      expect(find.textContaining('Only Dr. Arjun Shetty can sign'), findsOneWidget);
    });

    test('the repository refuses too', () async {
      final repo = DemoRepository(today: now);
      final id = (await repo.searchPatients('Asha')).first.id;
      final note = Encounter(id: '', patientId: id, date: now, dentistId: 'd2', chiefComplaint: 'Pain');
      await expectLater(repo.signEncounter(note), throwsStateError);
      repo.role = 'assistant';
      await expectLater(repo.signEncounter(note.copyWith(dentistId: 'd1')), throwsStateError);
      repo.role = 'dentist';
      expect((await repo.signEncounter(note.copyWith(dentistId: 'd1'))).isSigned, isTrue);
    });
  });

  group('consent', () {
    testWidgets('messages can be stopped and agreed to again', (tester) async {
      final repo = await open(tester, 'front_desk', size: phone);
      final id = (await repo.searchPatients('Asha')).first.id;
      await tap(tester, find.byKey(const Key('consents')));
      await tap(tester, find.byKey(const ValueKey('withdraw-whatsapp_messages')));
      expect(find.textContaining('stop now'), findsOneWidget);
      await tap(tester, find.byKey(const Key('withdraw-confirm')));
      expect(find.textContaining('Withdrawn on'), findsOneWidget);
      expect((await repo.getPatient(id)).whatsappConsent, isFalse);
      expect((await repo.getPatient(id)).dataConsentWithdrawn, isFalse);

      await tap(tester, find.byKey(const ValueKey('record-whatsapp_messages')));
      expect(find.textContaining('I agree to receive appointment reminders'), findsOneWidget);
      await tap(tester, find.byKey(const Key('consent-agree')));
      expect((await repo.getPatient(id)).smsConsent, isTrue, reason: 'the current wording covers SMS');
      expect(find.text('Earlier records'), findsOneWidget, reason: 'the old record is kept');
      expect(await repo.consents(id), hasLength(3));
    });

    testWidgets('withdrawing the main consent stops messages and marks the record', (tester) async {
      final repo = await open(tester, 'owner');
      final id = (await repo.searchPatients('Asha')).first.id;
      await tap(tester, find.byKey(const Key('consents')));
      await tap(tester, find.byKey(const ValueKey('withdraw-data_processing')));
      await tap(tester, find.byKey(const Key('withdraw-confirm')));
      expect((await repo.getPatient(id)).whatsappConsent, isFalse);
      expect(find.byKey(const ValueKey('record-whatsapp_messages')), findsNothing, reason: 'the main consent comes first');
      await tap(tester, find.text('Close'));
      expect(find.byKey(const Key('consent-withdrawn')), findsOneWidget);
      expect(find.text('No consent to messages'), findsOneWidget);

      await tap(tester, find.byKey(const Key('consents')));
      await tap(tester, find.byKey(const ValueKey('record-data_processing')));
      await tap(tester, find.byKey(const Key('consent-agree')));
      await tap(tester, find.text('Close'));
      expect(find.byKey(const Key('consent-withdrawn')), findsNothing);
      expect((await repo.getPatient(id)).whatsappConsent, isFalse, reason: 'messages need asking again');
    });

    testWidgets('an accountant can see consent but not change it', (tester) async {
      await open(tester, 'accountant');
      await tap(tester, find.byKey(const Key('consents')));
      expect(find.textContaining('Agreed on'), findsNWidgets(2));
      expect(find.text('Withdraw consent'), findsNothing);
    });

    testWidgets('fits a phone with large text in Telugu', (tester) async {
      await setAppLanguage(AppLanguage.te);
      addTearDown(() => setAppLanguage(AppLanguage.en));
      final repo = DemoRepository(today: now);
      await pump(tester, phone, repo: repo, textScale: 1.3);
      final id = (await repo.searchPatients('Asha')).first.id;
      GoRouter.of(tester.element(find.byType(Scaffold).last)).go('/patients/$id');
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('consents')));
      await tap(tester, find.byKey(const ValueKey('withdraw-data_processing')));
      await tap(tester, find.byKey(const Key('withdraw-confirm')));
      expect(tester.takeException(), isNull);
    });
  });
}
