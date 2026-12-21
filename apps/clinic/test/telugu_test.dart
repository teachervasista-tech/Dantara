import 'dart:io';

import 'package:dantara_clinic/data/consent_texts.dart';
import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/data/repository.dart';
import 'package:dantara_clinic/data/telugu_drafts.dart';
import 'package:dantara_clinic/features/patients/patient_language.dart';
import 'package:dantara_clinic/features/plans/plan_pdf.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final now = DateTime(2026, 12, 8, 10, 40);

Future<DemoRepository> pumpApp(WidgetTester tester, {Size size = const Size(1280, 1400)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = DemoRepository(today: now);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(repo), clockProvider.overrideWithValue(() => now)],
      child: const DantaraApp(),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> openSetting(WidgetTester tester, String name) async {
  await tap(tester, find.text('Settings').first);
  await tap(tester, find.text(name));
}

void main() {
  group('consent', () {
    test('drafts are not shown until approved', () {
      expect(ConsentTexts.approvedLanguages, isEmpty, reason: 'the clinic has not approved the Telugu wording yet');
      expect(registrationConsentVersions('te'), (data: 'v1', messages: 'v2'));
      expect(ConsentTexts.versionFor('treatment_plan', 'v1', 'te'), 'v1');
    });

    test('once approved, each has its own version', () {
      String version(String purpose, String base, String language) =>
          ConsentTexts.versionFor(purpose, base, language, approved: {'te', 'hi'});
      expect(version('data_processing', 'v1', 'te'), 'v1-te');
      expect(version('treatment_plan', 'v1', 'te'), 'v1-te');
      // "v1" means WhatsApp only, so the Telugu wording that names SMS must not be a v1.
      expect(version('whatsapp_messages', RegistrationConsent.currentMessagesVersion, 'te'), 'v2-te');
      expect(
        ConsentTexts.text('whatsapp_messages', 'v2-te'),
        allOf(contains('WhatsApp'), contains('SMS'), contains('STOP')),
      );
      expect(version('treatment_plan', 'v1', 'hi'), 'v1', reason: 'there is no Hindi wording');
      expect(version('treatment_plan', 'v1', 'en'), 'v1');
      expect(ConsentTexts.sha256Of('treatment_plan', 'v1-te'), isNot(ConsentTexts.sha256Of('treatment_plan', 'v1')));
    });
  });

  group('drafts', () {
    test('match the ones the migration gives every clinic', () {
      final sql = File('../../supabase/migrations/20270216000001_telugu.sql').readAsStringSync();
      for (final MapEntry(key: code, value: name) in teluguNames.entries) {
        expect(sql, matches(RegExp("when '$code' +then '${RegExp.escape(name)}'")));
      }
      for (final MapEntry(key: code, value: text) in teluguAftercare.entries) {
        expect(sql, contains("when '$code' then e'${text.replaceAll('\n', r'\n')}'"));
      }
      final messages = File('../../supabase/migrations/20270504000001_sms_wording.sql').readAsStringSync();
      for (final t in teluguTemplates) {
        expect(messages, contains("'${t.body}'"));
        expect(messages, contains("'${t.smsBody}'"));
      }
      for (final t in DemoRepository.defaultTemplates) {
        expect(messages, contains("'${t.smsBody}'"));
      }
    });

    test('messages keep the placeholders and template name of the English, and start switched off', () async {
      final all = await DemoRepository(today: now).messageTemplates();
      final english = {for (final t in all.where((t) => t.language == 'en')) t.kind: t};
      final telugu = all.where((t) => t.language == 'te');
      expect(telugu.map((t) => t.kind), MessageKind.values);
      for (final t in telugu) {
        final en = english[t.kind]!;
        expect(templateVariables(t.body).toSet(), templateVariables(en.body).toSet(), reason: t.kind.key);
        expect(t.waTemplateName, en.waTemplateName);
        expect(t.active, isFalse);
        expect(templateProblem(t), isNull);
        if (t.kind == MessageKind.appointmentConfirmation || t.kind == MessageKind.appointmentReminder) {
          for (final sms in [t.smsBody!, en.smsBody!]) {
            expect(templateVariables(sms), isNot(contains('link')), reason: 'sent without a patient website');
            expect(templateVariables(sms), contains('phone'));
          }
        }
      }
    });

    test('procedures start with unchecked drafts', () async {
      for (final p in await DemoRepository(today: now).procedures()) {
        final te = p.translations['te']!;
        expect(te.checked, isFalse, reason: p.code);
        if (p.aftercare.isNotEmpty) expect(te.aftercare, isNotEmpty, reason: p.code);
      }
    });
  });

  testWidgets('registration: choose Telugu, and a name in Telugu letters is warned about but not refused', (
    tester,
  ) async {
    final repo = await pumpApp(tester);
    await tap(tester, find.text('Patients').first);
    await tap(tester, find.text('Register'));
    expect(find.textContaining('This name prints on bills and prescriptions'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('name')), 'సీత దేవి');
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot print these'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('phone')), '98450 12345');
    await tap(tester, find.byKey(const Key('consent-data')));
    await tap(tester, find.byKey(const Key('patient-language')));
    await tester.tap(find.text('తెలుగు').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byKey(const Key('consent-data'))).value,
      isTrue,
      reason: 'the wording is still English, so the tick stands',
    );
    expect(find.text(ConsentTexts.text('data_processing', 'v1')), findsOneWidget);
    await tap(tester, find.byKey(const Key('register')));

    final patient = (await repo.searchPatients('సీత')).single;
    expect((patient.language, patient.smsConsent), ('te', true));
    expect(
      find.descendant(of: find.byKey(const Key('change-language')), matching: find.text('తెలుగు')),
      findsOneWidget,
    );
  });

  testWidgets('change the language on the patient\'s page', (tester) async {
    final repo = await pumpApp(tester);
    await tap(tester, find.text('Asha Rao'));
    await tap(tester, find.byKey(const Key('change-language')));
    await tester.tap(find.byKey(const ValueKey('language-te')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const Key('change-language')), matching: find.text('తెలుగు')),
      findsOneWidget,
    );
    final asha = (await repo.searchPatients('Asha')).single;
    expect(asha.language, 'te');
    expect(asha.alerts, isNotEmpty, reason: 'nothing else changes');
  });

  testWidgets('messages: Telugu can be switched on only with the English one', (tester) async {
    final repo = await pumpApp(tester);
    Future<bool> active(String language) async => (await repo.messageTemplates())
        .firstWhere((t) => t.kind == MessageKind.recall && t.language == language)
        .active;
    await openSetting(tester, 'WhatsApp and SMS messages');
    expect(find.byKey(const Key('template-language-note')), findsNothing);
    await tap(tester, find.text('తెలుగు'));
    expect(find.byKey(const Key('template-language-note')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('template-te-recall')));
    expect(await active('te'), isTrue);

    await tap(tester, find.text('English'));
    await tap(tester, find.byKey(const ValueKey('template-recall')));
    expect((await active('en'), await active('te')), (false, false));
    await tap(tester, find.text('తెలుగు'));
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('template-te-recall'))).onChanged, isNull);

    await tap(tester, find.byKey(const ValueKey('edit-template-te-receipt')));
    expect(find.text('${MessageKind.receipt.label} · తెలుగు'), findsOneWidget);
  });

  testWidgets('catalogue: Telugu is shown once checked, and needs checking again when the English changes', (
    tester,
  ) async {
    final repo = await pumpApp(tester);
    Future<ProcedureTranslation> telugu() async =>
        (await repo.procedures()).firstWhere((p) => p.code == 'EXT').translations['te']!;
    Future<void> open() => tap(tester, find.byKey(const ValueKey('proc-EXT')));

    await openSetting(tester, 'Procedure catalogue');
    await open();
    expect(find.textContaining('Draft: patients see English'), findsOneWidget);
    await tap(tester, find.text('Telugu for patients'));
    await tap(tester, find.byKey(const Key('proc-te-checked')));
    expect(find.text('Shown to patients who read Telugu'), findsOneWidget);
    await tester.tap(find.byKey(const Key('proc-save')));
    await tester.pumpAndSettle();
    final te = await telugu();
    expect((te.checked, te.name), (true, teluguNames['EXT']));

    await open();
    await tester.enterText(find.byKey(const Key('proc-aftercare')), 'Bite on the gauze.');
    await tester.pumpAndSettle();
    expect(find.textContaining('Draft: patients see English'), findsOneWidget);
    await tester.tap(find.byKey(const Key('proc-save')));
    await tester.pumpAndSettle();
    expect((await telugu()).checked, isFalse);
  });

  test('the plan PDF is the same whatever the patient\'s language', () async {
    final plan = TreatmentPlan(
      id: 'tp',
      items: [PlanItem(id: 'a', procedureCode: 'RCT', description: 'Root canal treatment', price: Money.rupees(6000))],
    ).present();
    final version = PlanVersion.of(plan, supply: SupplyType.intraState, at: now);
    Future<int> size(String language) async => (await buildPlanPdf(
      clinic: const ClinicProfile(clinicName: 'Test Clinic', branchName: 'Main'),
      patient: Patient(id: 'p', code: 'P1', fullName: 'Asha Rao', phone: '9876543210', language: language),
      version: version,
      today: now,
    )).length;
    expect(await size('te'), await size('en'));
  });

  testWidgets('new language controls fit a phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester, size: const Size(390, 844));
    await tap(tester, find.text('Patients').first);
    await tap(tester, find.text('Register'));
    await tester.ensureVisible(find.byKey(const Key('patient-language')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
