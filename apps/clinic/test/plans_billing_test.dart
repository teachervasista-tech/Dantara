import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/pdf_pages.dart';
import 'package:dantara_clinic/data/printing.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:dantara_clinic/features/common/pdf_theme.dart';
import 'package:dantara_clinic/features/plans/plan_pdf.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

import 'fakes.dart';

final now = DateTime(2026, 12, 8, 10, 40);
final validGstin = '29ABCDE1234F1Z${gstinCheckChar('29ABCDE1234F1Z')}';
const sig = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><path d="M0 0L10 10"/></svg>';

class Harness {
  Harness() : repo = DemoRepository(today: now);
  final DemoRepository repo;
  final printed = <(String, Uint8List)>[];
}

Future<Harness> pumpApp(WidgetTester tester, {Size size = const Size(1280, 1600), StaffMember? me, ClinicProfile? clinic}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = Harness();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(h.repo),
      clockProvider.overrideWithValue(() => now),
      if (me != null) meProvider.overrideWith((ref) async => me),
      if (clinic != null) clinicProfileProvider.overrideWith((ref) async => clinic),
      printPdfProvider.overrideWithValue((bytes, name) async => h.printed.add((name, bytes))),
      openPdfProvider.overrideWithValue(openFakePdf),
      pdfThemeProvider.overrideWith((ref) async => null),
    ],
    child: const DantaraApp(),
  ));
  await tester.pumpAndSettle();
  return h;
}

Future<void> openAshaTab(WidgetTester tester, String tab) async {
  // Her visit is finished, so it is at the bottom of Today.
  await tester.scrollUntilVisible(find.text('Asha Rao'), 200, scrollable: find.descendant(of: find.byKey(const Key('today-list')), matching: find.byType(Scrollable)).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Asha Rao'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, tab));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<String> ashaId(DemoRepository repo) async => (await repo.searchPatients('Asha')).single.id;

Future<TreatmentPlan> ashaDraft(DemoRepository repo) async =>
    (await repo.plans(await ashaId(repo))).firstWhere((p) => p.isEditable);

void main() {
  group('demo repository mirrors the database rules', () {
    test('presenting creates versions; edits reopen a presented plan', () async {
      final repo = DemoRepository(today: now);
      var plan = await ashaDraft(repo);
      final v1 = await repo.presentPlan(plan, supply: SupplyType.intraState);
      expect(v1.version, 1);
      expect((await repo.presentPlan(plan, supply: SupplyType.intraState)).version, 1);

      await repo.setPlanDiscount(plan.id, Money.rupees(1000));
      plan = await ashaDraft(repo);
      expect((plan.status, plan.version), (PlanStatus.draft, 1));
      final v2 = await repo.presentPlan(plan, supply: SupplyType.intraState);
      expect(v2.version, 2);
      expect((await repo.planVersion(plan.id, 1)).plan.planDiscount, Money.none, reason: 'old versions never change');
    });

    test('accepting needs a signature; accepted plans are locked', () async {
      final repo = DemoRepository(today: now);
      final pid = await ashaId(repo);
      final plan = await ashaDraft(repo);
      final v = await repo.presentPlan(plan, supply: SupplyType.intraState);
      final decision = decidePlan(v.plan, at: now).signed(name: 'Asha Rao');
      expect(() => repo.recordPlanDecision(pid, decision), throwsArgumentError);

      final after = await repo.recordPlanDecision(pid, decision, signatureSvg: sig);
      expect(after.status, PlanStatus.accepted);
      expect(await repo.signatureSvg((await repo.planDecision(plan.id))!), sig);
      expect(() => repo.setPlanDiscount(plan.id, Money.rupees(1)), throwsStateError);
      expect(() => repo.updatePlanItem(plan.id, after.items.first.copyWith(phase: 3)), throwsStateError);

      // New chart work starts a new plan.
      await repo.addPlanItem(pid, PlanItem(id: 'x', procedureCode: 'SCL', description: 'Scaling', price: Money.rupees(1500)));
      expect((await repo.plans(pid)).where((p) => p.isEditable).single.items.single.id, 'x');
    });

    test('a decision on an old version is refused', () async {
      final repo = DemoRepository(today: now);
      final pid = await ashaId(repo);
      final plan = await ashaDraft(repo);
      final v1 = await repo.presentPlan(plan, supply: SupplyType.intraState);
      await repo.updatePlanItem(plan.id, plan.items.first.copyWith(phase: 2));
      expect(
        () => repo.recordPlanDecision(pid, decidePlan(v1.plan, at: now).signed(name: 'Asha'), signatureSvg: sig),
        throwsStateError,
      );
    });

    test('completed treatment is billed once, with numbers in sequence', () async {
      final repo = DemoRepository(today: now);
      final pid = await ashaId(repo);
      final rct = (await repo.plans(pid)).firstWhere((p) => p.status == PlanStatus.completed);
      Invoice draft() => draftInvoice(
            patientId: pid,
            patientName: 'Asha Rao',
            date: now,
            branchStateCode: '29',
            billables: billablePlanItems(rct, [rct.items.single.id]),
          );
      final first = await repo.issueInvoice(draft());
      expect(first.number, 'DEMO/26-27/00001');
      expect(first.total, Money.rupees(6000));
      expect(await repo.billedPlanItemIds(pid), {rct.items.single.id});
      expect(() => repo.issueInvoice(draft()), throwsArgumentError);

      final consult = await repo.issueInvoice(draftInvoice(
        patientId: pid,
        patientName: 'Asha Rao',
        date: now,
        branchStateCode: '29',
        billables: [BillableLine(InvoiceLineInput(description: 'Consultation', unitPrice: Money.rupees(500), tax: const TaxProfile.exempt()))],
      ));
      expect(consult.number, 'DEMO/26-27/00002');
    });

    test('planned treatment cannot be billed', () async {
      final repo = DemoRepository(today: now);
      final pid = await ashaId(repo);
      final plan = await ashaDraft(repo);
      final cheat = draftInvoice(
        patientId: pid,
        patientName: 'Asha Rao',
        date: now,
        branchStateCode: '29',
        billables: [
          BillableLine(
            InvoiceLineInput(description: 'Crown', unitPrice: Money.rupees(12000), tax: const TaxProfile.exempt()),
            planItemId: plan.items.first.id,
          ),
        ],
      );
      expect(() => repo.issueInvoice(cheat), throwsArgumentError);
    });

    test('billing settings are validated', () async {
      final repo = DemoRepository(today: now);
      expect(() => repo.saveBillingSettings(gstin: '29ABCDE1234F1Z0', stateCode: '29', invoicePrefix: 'KRM'), throwsArgumentError);
      expect(() => repo.saveBillingSettings(gstin: validGstin, stateCode: '33', invoicePrefix: 'KRM'), throwsArgumentError);
      expect(() => repo.saveBillingSettings(stateCode: '29', invoicePrefix: 'TOOLONG'), throwsArgumentError);
      final saved = await repo.saveBillingSettings(gstin: validGstin.toLowerCase(), stateCode: '29', invoicePrefix: 'krm');
      expect((saved.gstin, saved.invoicePrefix, saved.gstRegistered), (validGstin, 'KRM', true));
    });
  });

  group('PDFs', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const clinic = ClinicProfile(clinicName: 'Test Clinic', branchName: 'Main', gstin: '29ABCDE1234F1Z5');
    const patient = Patient(id: 'p', code: 'P0001', fullName: 'आशा राव', phone: '9876543210');

    // The fonts come from dantara_ui; null would mean they are missing from the bundle.
    Future<pw.ThemeData> theme() async => (await loadPdfTheme())!;

    final plan = TreatmentPlan(id: 'tp', items: [
      PlanItem(id: 'a', procedureCode: 'RCT', description: 'Root canal', tooth: Tooth(36), price: Money.rupees(6000), optionGroup: '36', optionKey: 'A', optionLabel: 'Save the tooth'),
      PlanItem(id: 'b', procedureCode: 'IMP', description: 'Implant', tooth: Tooth(36), price: Money.rupees(30000), optionGroup: '36', optionKey: 'B'),
      PlanItem(id: 'c', procedureCode: 'WHT', description: 'Whitening', price: Money.rupees(10000), tax: const TaxProfile.taxable(rateBps: 1800, code: '999722')),
    ]).present();
    final version = PlanVersion.of(plan, supply: SupplyType.intraState, at: now);

    for (final withFonts in [false, true]) {
      test('plan estimate and signed plan (${withFonts ? 'Noto' : 'built-in'} font)', () async {
        final t = withFonts ? await theme() : null;
        final estimate = await buildPlanPdf(clinic: clinic, patient: patient, version: version, today: now, theme: t);
        expect(String.fromCharCodes(estimate.take(5)), '%PDF-');
        final decision = decidePlan(plan, at: now, selection: {'36': 'B'}, declined: {'c'}).signed(name: 'Asha', signaturePath: 'x');
        final signed = await buildPlanPdf(
          clinic: clinic,
          patient: patient,
          version: version,
          today: now,
          decision: decision,
          signatureSvg: sig,
          theme: t,
        );
        expect(String.fromCharCodes(signed.take(5)), '%PDF-');
      });

      test('tax invoice (${withFonts ? 'Noto' : 'built-in'} font)', () async {
        final accepted = applyDecision(plan, decidePlan(plan, at: now));
        final done = accepted.copyWith(items: [for (final i in accepted.items) i.copyWith(status: PlanItemStatus.completed)]);
        final invoice = draftInvoice(
          patientId: 'p',
          patientName: patient.fullName,
          date: now,
          branchStateCode: '29',
          billables: billablePlanItems(done, ['a', 'c']),
        ).issuedAs(id: 'i', number: 'KRM/26-27/00001');
        final bytes = await buildInvoicePdf(clinic: clinic, invoice: invoice, theme: withFonts ? await theme() : null);
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      });
    }

    test('PDF money falls back to "Rs." without fonts', () {
      expect(pdfInr(Money.rupees(1200), null), 'Rs. 1,200.00');
    });
  });

  testWidgets('plan builder: move a treatment to visit 2 and discount it', (tester) async {
    await pumpApp(tester);
    await openAshaTab(tester, 'Treatment plan');
    expect(find.text('Draft'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget, reason: 'the RCT plan done earlier');
    expect(find.text('₹14,000'), findsNWidgets(2), reason: 'subtotal and estimated total of the draft');

    await tester.tap(find.text('Composite filling — 26 MO'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('phase-up')));
    await tester.enterText(find.byKey(const Key('item-discount')), '500');
    await tester.tap(find.byKey(const Key('save-item')));
    await tester.pumpAndSettle();

    expect(find.text('Visit 2'), findsOneWidget);
    expect(find.text('₹13,500'), findsOneWidget, reason: 'estimated total after the discount');

    await tester.tap(find.byKey(const Key('edit-Plan discount')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('amount')), '1000');
    await tester.tap(find.byKey(const Key('amount-ok')));
    await tester.pumpAndSettle();
    expect(find.text('₹12,500'), findsOneWidget);
  });

  testWidgets('alternatives: patient chooses the implant and signs', (tester) async {
    final h = await pumpApp(tester);
    await openAshaTab(tester, 'Treatment plan');

    // Crown on 36 becomes option A.
    await tester.tap(find.text('Zirconia crown — 36'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('alternative')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('option-label')), 'Crown');
    await tapVisible(tester, find.byKey(const Key('save-item')));

    // Add an implant as option B in the same set.
    await tapVisible(tester, find.byKey(const Key('add-procedure')));
    await tester.enterText(find.byKey(const Key('procedure-search')), 'implant');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Implant (fixture + abutment)'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Implant (fixture + abutment)'));
    await tester.tap(find.byKey(const Key('alternative')));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.widgetWithText(ActionChip, 'Tooth 36'));
    await tapVisible(tester, find.text('Option B'));
    await tester.enterText(find.byKey(const Key('option-label')), 'Implant');
    await tapVisible(tester, find.byKey(const Key('save-item')));
    expect(find.textContaining('Totals use the first option'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('present-plan')));
    expect(find.text('Choose one: Tooth 36'), findsOneWidget);
    expect(find.text('Crown · recommended'), findsOneWidget);
    // Crown 12,000 + filling 2,000.
    expect(find.descendant(of: find.byKey(const Key('present-total')), matching: find.text('₹14,000')), findsOneWidget);

    await tapVisible(tester, find.text('Implant'));
    expect(find.descendant(of: find.byKey(const Key('present-total')), matching: find.text('₹32,000')), findsOneWidget);

    // Cannot accept before signing.
    await tester.ensureVisible(find.byKey(const Key('accept-plan')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(const Key('accept-plan'))).onPressed, isNull);
    await tester.drag(find.byKey(const Key('signature')), const Offset(160, 30));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const Key('accept-plan')));

    expect(find.text('Plan accepted and signed.'), findsOneWidget);
    expect(find.text('Accepted · v1'), findsOneWidget);
    final plan = (await h.repo.plans(await ashaId(h.repo))).first;
    expect(plan.items.firstWhere((i) => i.procedureCode == 'ZRC').status, PlanItemStatus.declined);
    final decision = await h.repo.planDecision(plan.id);
    expect(decision!.selection, {'Tooth 36': 'B'});
    expect(await h.repo.signatureSvg(decision), startsWith('<svg'));

    await tapVisible(tester, find.byKey(const Key('print-plan')).first);
    await tester.tap(find.byKey(const Key('preview-print')));
    await tester.pumpAndSettle();
    expect(h.printed.single.$1, 'Treatment plan Asha Rao');
  });

  testWidgets('unticking a treatment is a partial acceptance; declining closes the plan', (tester) async {
    final h = await pumpApp(tester);
    await openAshaTab(tester, 'Treatment plan');
    await tapVisible(tester, find.byKey(const Key('present-plan')));

    final filling = (await ashaDraft(h.repo)).items.firstWhere((i) => i.procedureCode == 'CMP');
    await tapVisible(tester, find.byKey(ValueKey('accept-${filling.id}')));
    expect(find.text('Accept selected and sign'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('present-total')), matching: find.text('₹12,000')), findsOneWidget);

    await tester.tap(find.byKey(const Key('decline-plan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-decline')));
    await tester.pumpAndSettle();
    expect(find.text('Declined · v1'), findsOneWidget);
    expect(find.text('Start a new plan'), findsOneWidget);
  });

  testWidgets('bill the completed root canal and print the bill', (tester) async {
    final h = await pumpApp(tester);
    await openAshaTab(tester, 'Billing');
    expect(find.text('1 done, not yet billed'), findsOneWidget);

    await tester.tap(find.byKey(const Key('patient-new-invoice')));
    await tester.pumpAndSettle();
    expect(find.text('Root canal treatment — 36'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('invoice-total')), matching: find.text('₹6,000')), findsOneWidget);
    expect(find.text('Bill'), findsOneWidget, reason: 'the demo clinic is not GST-registered');

    await tapVisible(tester, find.byKey(const Key('issue-invoice')));
    await tester.tap(find.byKey(const Key('confirm-issue')));
    await tester.pumpAndSettle();
    expect(find.text('DEMO/26-27/00001 issued'), findsOneWidget);
    await tester.tap(find.byKey(const Key('issued-print')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('preview-print')));
    await tester.pumpAndSettle();
    expect(h.printed.single.$1, 'DEMO/26-27/00001 Asha Rao');
    expect(String.fromCharCodes(h.printed.single.$2.take(5)), '%PDF-');
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.text('No completed treatment waiting to be billed.'), findsOneWidget);
    expect(find.text('DEMO/26-27/00001'), findsOneWidget);
  });

  testWidgets('taxable items need the clinic GSTIN', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Billing').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('No invoices yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('new-invoice')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('picker-search')), 'Priya');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Priya Nair'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-line')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('procedure-search')), 'whitening');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teeth whitening (cosmetic)'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invoice-problem')), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('issue-invoice'))).onPressed, isNull);

    // Register the clinic for GST.
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invoice series and GSTIN'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('gstin')), '29ABCDE1234F1Z0');
    await tester.tap(find.byKey(const Key('save-billing')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('billing-error')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('gstin')), validGstin);
    await tester.tap(find.byKey(const Key('save-billing')));
    await tester.pumpAndSettle();
    expect(find.text('Billing settings saved'), findsOneWidget);

    await tester.tap(find.text('Billing').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invoice-problem')), findsNothing);
    expect(find.text('Tax Invoice'), findsOneWidget);
    expect(find.text('CGST'), findsOneWidget);
    // 10,000 + 9% CGST + 9% SGST.
    expect(find.descendant(of: find.byKey(const Key('invoice-total')), matching: find.text('₹11,800')), findsOneWidget);
  });

  testWidgets('plan, presentation and invoice fit a phone screen', (tester) async {
    await pumpApp(tester, size: const Size(400, 860));
    await openAshaTab(tester, 'Treatment plan');
    expect(find.text('Draft'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('present-plan')));
    await tester.scrollUntilVisible(
      find.byKey(const Key('accept-plan')),
      300,
      scrollable: find.descendant(of: find.byKey(const Key('present-list')), matching: find.byType(Scrollable)).first,
    );
    expect(find.byKey(const Key('signature')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(TabBar), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Billing'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('patient-new-invoice')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('issue-invoice')), findsOneWidget);
  });
}
