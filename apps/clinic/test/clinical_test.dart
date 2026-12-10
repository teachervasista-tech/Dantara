import 'dart:typed_data';

import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/file_source.dart';
import 'package:dantara_clinic/data/pdf_pages.dart';
import 'package:dantara_clinic/data/printing.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/data/thumbnails.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

final now = DateTime(2026, 12, 8, 10, 40);

class Harness {
  final repo = DemoRepository(today: now);
  final printed = <(String, Uint8List)>[];
  final toPick = <PickedFile>[];
}

Future<Harness> pumpApp(WidgetTester tester, {Size size = const Size(1280, 1100)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final h = Harness();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      repositoryProvider.overrideWithValue(h.repo),
      clockProvider.overrideWithValue(() => now),
      printPdfProvider.overrideWithValue((bytes, name) async => h.printed.add((name, bytes))),
      openPdfProvider.overrideWithValue(openFakePdf),
      makeThumbnailProvider.overrideWithValue(fakeThumbnail),
      pickFileProvider.overrideWithValue((_) async => h.toPick.isEmpty ? null : h.toPick.removeAt(0)),
    ],
    child: const DantaraApp(),
  ));
  await tester.pumpAndSettle();
  return h;
}

Future<void> openAsha(WidgetTester tester, String tab) async {
  // Her visit is finished, so it is at the bottom of Today.
  await tester.scrollUntilVisible(find.text('Asha Rao'), 200, scrollable: find.descendant(of: find.byKey(const Key('today-list')), matching: find.byType(Scrollable)).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Asha Rao'));
  await tester.pumpAndSettle();
  // On a phone the tabs scroll sideways.
  await tester.ensureVisible(find.widgetWithText(Tab, tab));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(Tab, tab));
  await tester.pumpAndSettle();
}

Future<void> scrollTo(WidgetTester tester, Finder f) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final chart = find.descendant(of: find.byKey(const Key('chart-list')), matching: find.byType(Scrollable));
  if (chart.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(f, 200, scrollable: chart.first);
  } else {
    await tester.ensureVisible(f);
  }
  await tester.pumpAndSettle();
}

/// On Android the upload button first asks camera or file.
Future<void> tapUpload(WidgetTester tester) async {
  await tester.tap(find.text('Upload'));
  await tester.pumpAndSettle();
  if (find.text('Choose file').evaluate().isNotEmpty) {
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
  }
}

void main() {
  test('prescription PDF is a PDF', () async {
    final bytes = await buildPrescriptionPdf(
      clinic: const ClinicProfile(clinicName: 'Test Clinic', branchName: 'Main'),
      patient: const Patient(id: 'p', code: 'P0001', fullName: 'Asha Rao', phone: '9876543210', alerts: [
        MedicalAlert(kind: 'allergy', description: 'Penicillin'),
      ]),
      prescription: Prescription(id: 'r', patientId: 'p', date: now, items: [drugTemplates.first], prescriberName: 'Dr. K'),
      today: now,
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  testWidgets('signed visit is read-only and takes an addendum', (tester) async {
    await pumpApp(tester);
    await openAsha(tester, 'Visits');
    expect(find.text('Irreversible pulpitis'), findsOneWidget);
    expect(find.text('Signed'), findsOneWidget);
    await tester.tap(find.text('Irreversible pulpitis'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Signed by Dr. Kavya Rao'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('cc'))).enabled, isFalse);
    expect(find.byKey(const Key('sign')), findsNothing);

    await tester.tap(find.byKey(const Key('add-addendum')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('addendum-text')), 'Patient called: no pain');
    await tester.tap(find.byKey(const Key('addendum-save')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Patient called: no pain'));
    expect(find.text('Patient called: no pain'), findsOneWidget);
  });

  testWidgets('new visit: tick a planned filling, sign, and the chart and plan update', (tester) async {
    final h = await pumpApp(tester);
    final asha = (await h.repo.searchPatients('Asha')).single;
    await openAsha(tester, 'Visits');
    await tester.tap(find.text('New visit note'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('cc')), 'Food lodging upper left');
    await tester.tap(find.widgetWithText(ActionChip, 'Dental caries'));
    await tester.enterText(find.byKey(const Key('bp')), '150/95');
    await tester.pump();
    expect(find.textContaining('limit adrenaline'), findsOneWidget);

    final filling = (await h.repo.planItems(asha.id)).firstWhere((i) => i.procedureCode == 'CMP');
    await scrollTo(tester, find.byKey(ValueKey('done-${filling.id}')));
    await tester.tap(find.byKey(ValueKey('done-${filling.id}')));
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const Key('done'))).controller!.text, contains('Composite filling — 26 MO'));

    await tester.tap(find.byKey(const Key('sign')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-sign')));
    await tester.pumpAndSettle();
    expect(find.text('Visit note signed.'), findsOneWidget);

    final encounters = await h.repo.encounters(asha.id);
    expect(encounters.where((e) => e.isSigned), hasLength(2));
    expect(encounters.first.diagnosis, 'Dental caries');
    expect(encounters.first.bloodPressure, '150/95');
    expect((await h.repo.planItems(asha.id)).firstWhere((i) => i.id == filling.id).status, PlanItemStatus.completed);
    final findings = await h.repo.findings(asha.id);
    expect(
      findings.any((f) =>
          f.tooth.fdi == 26 && f.condition == ToothCondition.restoration && f.status == FindingStatus.completed),
      isTrue,
    );
  });

  testWidgets('signing needs a complaint or diagnosis', (tester) async {
    await pumpApp(tester);
    await openAsha(tester, 'Visits');
    await tester.tap(find.text('New visit note'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sign')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-sign')));
    await tester.pumpAndSettle();
    expect(find.textContaining('complaint or a diagnosis'), findsOneWidget);
  });

  testWidgets('prescription: allergy warning must be acknowledged, then it prints', (tester) async {
    final h = await pumpApp(tester);
    await openAsha(tester, 'Visits');
    await tester.tap(find.text('New visit note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cc')), 'Swelling');
    await scrollTo(tester, find.byKey(const Key('write-rx')));
    await tester.tap(find.byKey(const Key('write-rx')));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ActionChip, 'Amoxicillin 500 mg'));
    await tester.pump();
    expect(find.textContaining('allergic to "penicillin"'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const Key('rx-issue'))).onPressed, isNull);

    await tester.ensureVisible(find.byKey(const Key('rx-reviewed')));
    await tester.tap(find.byKey(const Key('rx-reviewed')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('rx-issue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rx-issue')));
    await tester.pumpAndSettle();

    final asha = (await h.repo.searchPatients('Asha')).single;
    final rx = (await h.repo.prescriptions(asha.id)).first;
    expect(rx.items.single.drug, 'Amoxicillin 500 mg');
    expect(rx.prescriberRegistration, 'A-12345');
    await scrollTo(tester, find.byKey(ValueKey('print-${rx.id}')));
    await tester.tap(find.byKey(ValueKey('print-${rx.id}')));
    await tester.pumpAndSettle();
    // Shown first, printed only when asked.
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(h.printed, isEmpty);
    await tester.tap(find.byKey(const Key('preview-print')));
    await tester.pumpAndSettle();
    expect(h.printed.single.$1, 'Prescription Asha Rao');
    expect(String.fromCharCodes(h.printed.single.$2.take(5)), '%PDF-');
  });

  testWidgets('files: upload an OPG tagged to teeth, then compare before/after', (tester) async {
    final h = await pumpApp(tester);
    h.toPick.add(PickedFile(name: 'opg-followup.png', bytes: DemoRepository.samplePng));
    await openAsha(tester, 'Files');
    expect(find.textContaining('IOPA X-ray · 36'), findsNWidgets(2));

    await tapUpload(tester);
    expect(find.text('OPG'), findsOneWidget); // type guessed from the file name
    await tester.enterText(find.byKey(const Key('upload-teeth')), '36, 19');
    await tester.tap(find.byKey(const Key('upload-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not FDI tooth numbers: 19'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('upload-teeth')), '36 37');
    await tester.enterText(find.byKey(const Key('upload-caption')), '6-month review');
    await tester.tap(find.byKey(const Key('upload-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('OPG · 36,37'), findsOneWidget);

    await tester.tap(find.byKey(const Key('compare-mode')));
    await tester.pumpAndSettle();
    final files = await h.repo.attachments((await h.repo.searchPatients('Asha')).single.id);
    for (final f in [
      files.firstWhere((f) => f.kind == AttachmentKind.opg),
      files.firstWhere((f) => f.kind == AttachmentKind.iopa),
    ]) {
      await tester.tap(find.byKey(ValueKey('file-${f.id}')));
      await tester.pump();
    }
    await tester.tap(find.textContaining('Compare 2/2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Before · IOPA X-ray'), findsOneWidget);
    expect(find.textContaining('After · OPG'), findsOneWidget);
  });

  testWidgets('files: unsupported type is refused', (tester) async {
    final h = await pumpApp(tester);
    h.toPick.add(PickedFile(name: 'setup.exe', bytes: Uint8List.fromList([1, 2, 3])));
    await openAsha(tester, 'Files');
    await tapUpload(tester);
    expect(find.textContaining('Use JPG, PNG'), findsOneWidget);
  });

  testWidgets('chart: a finding charted in error can be removed', (tester) async {
    final h = await pumpApp(tester);
    await openAsha(tester, 'Chart');
    final asha = (await h.repo.searchPatients('Asha')).single;
    final missing18 = (await h.repo.findings(asha.id)).firstWhere((f) => f.tooth.fdi == 18);
    await scrollTo(tester, find.byKey(ValueKey('supersede-${missing18.id}')));
    await tester.tap(find.byKey(ValueKey('supersede-${missing18.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-supersede')));
    await tester.pumpAndSettle();
    expect(find.text('18 Missing'), findsNothing);
    expect((await h.repo.findings(asha.id)).any((f) => f.tooth.fdi == 18), isFalse);
  });

  testWidgets('visit note fits a phone', (tester) async {
    await pumpApp(tester, size: const Size(390, 844));
    // Her visit is finished, so it is at the bottom of Today.
    await tester.scrollUntilVisible(find.text('Asha Rao'), 200, scrollable: find.descendant(of: find.byKey(const Key('today-list')), matching: find.byType(Scrollable)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Asha Rao'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Visits'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Irreversible pulpitis'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Signed by'), findsOneWidget);
  });
}
