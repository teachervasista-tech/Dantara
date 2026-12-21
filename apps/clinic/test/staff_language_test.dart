import 'dart:convert';
import 'dart:io';

import 'package:dantara_clinic/features/auth/sign_in_screen.dart';
import 'package:dantara_clinic/features/billing/receipt_pdf.dart';
import 'package:dantara_clinic/features/plans/plan_pdf.dart';
import 'package:dantara_clinic/l10n/l10n.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'plans_billing_test.dart' show now;
import 'ux_test.dart' show pump, tap, phone, desktop;

final telugu = RegExp(r'[ఀ-౿]');

/// Real letters, so Telugu takes the width it has on a device.
Future<void> loadFonts() async {
  const dir = '../../packages/ui/assets/fonts/ui';
  for (final family in ['NotoSansUI', 'NotoSansTeluguUI']) {
    final loader = FontLoader('packages/dantara_ui/$family');
    for (final weight in ['Regular', 'SemiBold']) {
      loader.addFont(File('$dir/$family-$weight.ttf').readAsBytes().then((b) => b.buffer.asByteData()));
    }
    await loader.load();
  }
}

/// Button labels with a word broken across two lines.
List<String> splitLabels() {
  final buttons = find.byWidgetPredicate((w) => w is SegmentedButton || w is ButtonStyleButton || w is RawChip);
  return [
    for (final e in find.descendant(of: buttons, matching: find.byType(RichText)).evaluate())
      if (e.renderObject case final RenderParagraph p)
        for (final word in RegExp(r'\S+').allMatches(p.text.toPlainText()))
          if (p.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end)) case [
            final first,
            ...,
            final last,
          ] when last.top >= first.bottom)
            p.text.toPlainText(),
  ];
}

Future<void> useTelugu() async {
  await setAppLanguage(AppLanguage.te);
  addTearDown(() => setAppLanguage(AppLanguage.en));
}

class _NoAuth implements PasswordAuth {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());

  group('texts', () {
    Map<String, dynamic> arb(String language) =>
        (jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync()) as Map<String, dynamic>)
          ..removeWhere((k, _) => k.startsWith('@'));

    test('every English text has a Telugu one with the same placeholders', () {
      final en = arb('en'), te = arb('te');
      expect(te.keys.toSet(), en.keys.toSet());
      Set<String> placeholders(Object? text) => {
        for (final m in RegExp(r'\{([a-z]\w*)(?=\}|, plural)').allMatches('$text')) m.group(1)!,
      };
      for (final key in en.keys) {
        expect(placeholders(te[key]), placeholders(en[key]), reason: key);
        expect('${te[key]}'.trim(), isNotEmpty, reason: key);
      }
    });

    test('only units and codes are the same in both languages', () {
      final te = arb('te');
      expect(
        [
          for (final v in te.values)
            if (!telugu.hasMatch('$v')) v,
        ],
        unorderedEquals(['BP (mmHg)', 'SAC / HSN', '–']),
      );
    });

    test('no English sentence is written straight into a screen', () {
      const allowed = {'Dantara', 'Ctrl K', 'SMS', 'GST', 'CGST', 'SGST', 'IGST'};
      final found = <String>[];
      for (final f in Directory('lib/features').listSync(recursive: true).whereType<File>()) {
        if (f.path.endsWith('_pdf.dart')) continue; // Documents stay in English.
        final source = f.readAsStringSync();
        for (final m in RegExp(
          r"""(?:Text|label|labelText|hintText|helperText|tooltip|title|message)(?:\(|: )\s*'([^'$]*[A-Za-z]{2}[^'$]*)'""",
        ).allMatches(source)) {
          if (!allowed.contains(m.group(1))) found.add('${f.path}: ${m.group(1)}');
        }
      }
      expect(found, isEmpty, reason: 'add these to lib/l10n/app_en.arb and app_te.arb');
    });

    test('shared labels have Telugu', () {
      final labels = [
        ...staffRoleLabels.values,
        ...staffRoleDescriptions.values,
        for (final k in MessageKind.values) k.label,
        for (final c in ToothCondition.values) c.label,
        for (final k in AttachmentKind.values)
          if (k != AttachmentKind.opg && k != AttachmentKind.cbct) k.label,
        for (final gst in [true, false])
          for (final taxable in [true, false]) invoiceDocumentTitle(gstRegistered: gst, hasTaxableLines: taxable),
      ];
      for (final l in labels) {
        expect(coreTextsTe[l], matches(telugu), reason: l);
      }
    });

    test('rules and server messages are translated, and unknown ones are never hidden', () async {
      const messages = [
        'Enter an amount more than zero',
        'the plan has changed since it was shown; present it again',
        'Only ₹500 is due on DEMO/26-27/00001. Record the rest as an advance.',
        'Amoxicillin 500 mg: patient is allergic to "penicillin" (penicillin group).',
        'BP 170/105 is high: limit adrenaline in local anaesthetic and monitor.',
        'That chair is booked for Asha Rao at this time.',
        'The Payment link message is switched off in Settings',
        'This plan was already accepted in part; start a new plan for further treatment.',
        'Choose the treating dentist. Enter a chief complaint or a diagnosis.',
      ];
      for (final m in messages) {
        expect(trCore(m), m, reason: 'English stays as it is');
      }
      await useTelugu();
      for (final m in messages) {
        expect(trCore(m), matches(telugu), reason: m);
      }
      expect(trCore(messages[2]), allOf(contains('₹500'), contains('DEMO/26-27/00001')));
      expect(trCore(messages[6]), contains(coreTextsTe['Payment link']!));
      expect(trCore(messages.last), isNot(contains('Choose')));
      expect(trCore('Something new from the server'), 'Something new from the server');
    });

    test('every rule staff can break in core has Telugu', () async {
      await useTelugu();
      final files = [
        'billing/payments',
        'clinical/attachment',
        'clinical/encounter',
        'records/staff',
        'scheduling/slots',
      ];
      for (final f in files) {
        final source = File('../../packages/core/lib/src/$f.dart').readAsStringSync();
        for (final m in RegExp(r"(?:return |out\.add\(|StateError\(|\) )'([A-Z][^'$]* [^'$]*)'").allMatches(source)) {
          if (m.group(1) == 'Unknown weekday.') continue;
          expect(trCore(m.group(1)!), matches(telugu), reason: '$f: ${m.group(1)}');
        }
      }
    });
  });

  group('choosing the language', () {
    test('it is remembered on this device, and English is the default', () async {
      addTearDown(() => setAppLanguage(AppLanguage.en));
      await loadAppLanguage();
      expect(appLanguage.value, AppLanguage.en);
      await setAppLanguage(AppLanguage.te);
      appLanguage.value = AppLanguage.en; // As after closing the app.
      await loadAppLanguage();
      expect(appLanguage.value, AppLanguage.te);
      expect(tr.save, 'సేవ్');
    });

    testWidgets('in Settings: the whole app changes at once and stays on the page', (tester) async {
      addTearDown(() => setAppLanguage(AppLanguage.en));
      await pump(tester, desktop);
      await tap(tester, find.text('Settings').first);
      expect(find.text('Staff and roles'), findsOneWidget);

      await tap(tester, find.text('తెలుగు'));
      expect(find.text('Staff and roles'), findsNothing);
      expect(find.text('స్టాఫ్, రోల్స్'), findsOneWidget);
      expect(find.text('ఈరోజు'), findsWidgets, reason: 'the navigation changes too');

      await tap(tester, find.text('ఈరోజు').first);
      expect(find.text('Waiting'), findsNothing, reason: 'a screen opened before the change');
      expect(find.text('వేచి ఉన్నారు'), findsWidgets);
      expect(find.textContaining('మంగళవారం'), findsWidgets, reason: 'day names');

      await tap(tester, find.text('సెట్టింగ్స్').first);
      await tap(tester, find.text('English'));
      expect(find.text('Staff and roles'), findsOneWidget);
    });

    testWidgets('something half typed is kept', (tester) async {
      addTearDown(() => setAppLanguage(AppLanguage.en));
      await pump(tester, desktop);
      await tap(tester, find.text('Patients').first);
      await tap(tester, find.text('Register'));
      await tester.enterText(find.byKey(const Key('name')), 'Asha K');
      await setAppLanguage(AppLanguage.te);
      await tester.pumpAndSettle();
      expect(find.text('పేషెంట్‌ను రిజిస్టర్ చేయండి'), findsOneWidget);
      expect(find.text('Asha K'), findsOneWidget);
    });

    testWidgets('on the sign-in screen', (tester) async {
      addTearDown(() => setAppLanguage(AppLanguage.en));
      await tester.pumpWidget(
        LanguageScope(
          builder: (context, locale) => MaterialApp(
            locale: locale,
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: SignInScreen(auth: _NoAuth()),
          ),
        ),
      );
      expect(find.text('Work email'), findsOneWidget);
      await tap(tester, find.text('తెలుగు'));
      expect(find.text('వర్క్ ఈమెయిల్'), findsOneWidget);
    });
  });

  for (final (name, size, scale) in [('a phone with large text', phone, 1.3), ('a desktop', desktop, 1.0)]) {
    testWidgets('every screen fits $name in Telugu', (tester) async {
      await tester.runAsync(loadFonts);
      await useTelugu();
      final repo = await pump(tester, size, textScale: scale);
      final id = (await repo.searchPatients('Asha')).first.id;
      final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
      for (final path in [
        '/schedule',
        '/patients',
        '/patients/new',
        for (final tab in ['chart', 'visits', 'plan', 'files', 'billing']) '/patients/$id?tab=$tab',
        '/patients/$id/visits/new',
        '/patients/$id/invoice',
        '/billing',
        '/billing/new',
        '/billing/cash-up',
        '/reports',
        '/settings',
        for (final s in ['clinic', 'procedures', 'billing', 'messages', 'audit', 'staff', 'chairs', 'accounts', 'requests']) '/settings/$s',
      ]) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: path);
        expect(find.textContaining(telugu), findsWidgets, reason: path);
      }
    });
  }

  for (final language in AppLanguage.values) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('no word is split on the tooth buttons of a phone: ${language.name}, text x$scale', (tester) async {
        await tester.runAsync(loadFonts);
        await setAppLanguage(language);
        addTearDown(() => setAppLanguage(AppLanguage.en));
        final repo = await pump(tester, phone, textScale: scale);
        final id = (await repo.searchPatients('Asha')).first.id;
        GoRouter.of(tester.element(find.byType(Scaffold).last)).go('/patients/$id?tab=chart');
        await tester.pumpAndSettle();
        final tooth = find.byKey(const ValueKey('tooth-16'));
        await tester.ensureVisible(tooth);
        await tap(tester, tooth);
        expect(find.text(tr.planTreatment), findsOneWidget);
        expect(splitLabels(), isEmpty);
      });
    }
  }

  for (final language in AppLanguage.values) {
    for (final scale in [1.0, 1.3]) {
      for (final (screen, path, last) in [
        ('registration', '/patients/new', () => find.text(tr.otherLabel)),
        ('opening hours', '/settings/chairs', () => find.byKey(const Key('slot-minutes'))),
      ]) {
        testWidgets('no word is split on the $screen buttons of a phone: ${language.name}, text x$scale', (
          tester,
        ) async {
          await tester.runAsync(loadFonts);
          await setAppLanguage(language);
          addTearDown(() => setAppLanguage(AppLanguage.en));
          await pump(tester, phone, textScale: scale);
          GoRouter.of(tester.element(find.byType(Scaffold).last)).go(path);
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(last(), 200, scrollable: find.byType(Scrollable).last);
          expect(splitLabels(), isEmpty);
          for (final e in find.descendant(of: find.byType(ChoiceChip), matching: find.byType(RichText)).evaluate()) {
            final label = e.renderObject! as RenderParagraph;
            expect(label.size.height, lessThan(32 * scale), reason: '${label.text.toPlainText()} is on one line');
          }
        });
      }
    }
  }

  test('documents are the same in both languages', () async {
    const clinic = ClinicProfile(clinicName: 'Test Clinic', branchName: 'Main');
    const patient = Patient(id: 'p', code: 'P1', fullName: 'Asha Rao', phone: '9876543210');
    final plan = TreatmentPlan(
      id: 'tp',
      items: [PlanItem(id: 'a', procedureCode: 'RCT', description: 'Root canal treatment', price: Money.rupees(6000))],
    ).present();
    final version = PlanVersion.of(plan, supply: SupplyType.intraState, at: now);
    final invoice = draftInvoice(
      patientId: 'p',
      patientName: 'Asha Rao',
      date: now,
      branchStateCode: '29',
      billables: billablePlanItems(
        plan.copyWith(items: [plan.items.single.copyWith(status: PlanItemStatus.completed)]),
        ['a'],
      ),
    );
    Future<List<int>> sizes() async => [
      (await buildPlanPdf(clinic: clinic, patient: patient, version: version, today: now)).length,
      (await buildInvoicePdf(clinic: clinic, invoice: invoice)).length,
      (await buildReceiptPdf(
        clinic: clinic,
        payment: Payment(
          id: 'r',
          patientId: 'p',
          method: PaymentMethod.cash,
          amount: Money.rupees(500),
          receivedAt: now,
        ),
        patientName: 'Asha Rao',
      )).length,
      (await buildPrescriptionPdf(
        clinic: clinic,
        patient: patient,
        prescription: Prescription(id: 'rx', patientId: 'p', date: now, items: [drugTemplates.first]),
        today: now,
      )).length,
    ];
    final english = await sizes();
    await useTelugu();
    expect(await sizes(), english);
  });
}
