import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:dantara_clinic/features/patients/patient_export.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'clinical_test.dart' show now, openAsha;
import 'preview_test.dart' show ClinicUnderTest, pump, tapKey;

Future<ClinicUnderTest> pumpAs(WidgetTester tester, String role) async {
  final app = await pump(tester, role: role);
  app.repo.role = role;
  return app;
}

Future<Patient> asha(ClinicUnderTest app) async => (await app.repo.searchPatients('Asha')).single;

Future<void> openMore(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('patient-more')));
  await tester.pumpAndSettle();
}

Future<void> record(WidgetTester tester, String kind, {String details = ''}) async {
  await openMore(tester);
  await tester.tap(find.byKey(const Key('patient-record-request')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('request-kind')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(kind).last);
  await tester.pumpAndSettle();
  if (details.isNotEmpty) await tester.enterText(find.byKey(const Key('request-details')), details);
  await tapKey(tester, 'request-save');
}

Future<void> openRegister(WidgetTester tester) async {
  await tester.tap(find.text('Settings').first);
  await tester.pumpAndSettle();
  await tapKey(tester, 'open-requests');
}

void main() {
  testWidgets('the front desk records a request and sees when it is due, but not the register', (tester) async {
    final app = await pumpAs(tester, 'front_desk');
    await openAsha(tester, 'Billing');
    await openMore(tester);
    expect(find.byKey(const Key('patient-export')), findsNothing, reason: 'export is for owners');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await record(tester, 'A copy of their records', details: 'Wants the X-rays for a second opinion');
    expect(find.text('Request recorded. To be answered by 11 Dec 2026.'), findsOneWidget);

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open-requests')), findsNothing);
    app.repo.role = 'owner';
    final saved = await app.repo.patientRequests();
    expect(saved.single.details, 'Wants the X-rays for a second opinion');
    expect(saved.single.kind, PatientRequestKind.copy);
  });

  testWidgets('the date received can be moved back, and the due date follows', (tester) async {
    await pumpAs(tester, 'owner');
    await openAsha(tester, 'Billing');
    await openMore(tester);
    await tester.tap(find.byKey(const Key('patient-record-request')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('request-kind')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A complaint').last);
    await tester.pumpAndSettle();
    expect(find.text('To be answered by 8 Mar 2027'), findsOneWidget, reason: '90 days');
    await tapKey(tester, 'request-date');
    await tester.tap(find.text('1'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Received on 1 Dec 2026'), findsOneWidget);
    expect(find.text('To be answered by 1 Mar 2027'), findsOneWidget);
  });

  testWidgets('an owner closes a request with what was done; overdue ones stand out', (tester) async {
    final app = await pumpAs(tester, 'owner');
    final patient = await asha(app);
    await app.repo.recordPatientRequest(
      patientId: patient.id,
      kind: PatientRequestKind.copy,
      receivedOn: now.subtract(const Duration(days: 5)),
    );
    await app.repo.recordPatientRequest(patientId: patient.id, kind: PatientRequestKind.deletion);
    await openRegister(tester);
    expect(find.text('Overdue since 6 Dec 2026'), findsOneWidget);
    expect(find.text('Due 8 Mar 2027'), findsOneWidget);

    final deletion = (await app.repo.patientRequests()).firstWhere((r) => r.kind == PatientRequestKind.deletion);
    await tapKey(tester, 'close-${deletion.id}');
    expect(find.textContaining('does not delete records yet'), findsOneWidget);
    await tapKey(tester, 'close-save');
    expect(find.text('Say what was done.'), findsOneWidget, reason: 'an outcome is required');
    await tester.tap(find.text('Refused'));
    await tester.enterText(find.byKey(const Key('close-outcome')), 'Records must be kept; explained to the patient');
    await tapKey(tester, 'close-save');
    expect(find.text('Records must be kept; explained to the patient'), findsOneWidget);
    expect(find.byKey(ValueKey('close-${deletion.id}')), findsNothing);
    expect((await app.repo.patientRequests()).firstWhere((r) => r.id == deletion.id).status,
        PatientRequestStatus.refused);
  });

  testWidgets('a manager sees the register; others are refused it', (tester) async {
    final app = await pumpAs(tester, 'manager');
    await openRegister(tester);
    expect(find.textContaining('No requests recorded'), findsOneWidget);
    app.repo.role = 'accountant';
    await expectLater(app.repo.patientRequests(), throwsStateError);
    await expectLater(app.repo.exportPatient((await asha(app)).id), throwsStateError);
  });

  testWidgets('an owner exports a patient as one ZIP, and the export is logged', (tester) async {
    final app = await pumpAs(tester, 'owner');
    await openAsha(tester, 'Billing');
    await openMore(tester);
    await tester.tap(find.byKey(const Key('patient-export')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Give it only to the patient'), findsOneWidget);
    await tapKey(tester, 'export-confirm');
    await tester.pumpAndSettle();
    final patient = await asha(app);
    expect(app.saved, [('${patient.code} Asha Rao 2026-12-08.zip', 'application/zip')]);
    final log = await app.repo.auditLog(tableName: 'patients');
    expect(log.first.summary, 'Patient exported');
  });

  test('the ZIP holds a summary, the documents, the files and all the data', () async {
    final app = ClinicUnderTest()..repo.role = 'owner';
    final patient = await asha(app);
    final zip = await buildPatientExport(
      repo: app.repo,
      patient: patient,
      clinic: await app.repo.clinicProfile(),
      today: now,
    );
    final files = ZipDecoder().decodeBytes(zip);
    final names = files.map((f) => f.name).toList();
    expect(names, containsAll(['summary.pdf', 'data.json', 'README.txt']));
    expect(names.where((n) => n.startsWith('files/')), isNotEmpty);
    expect(names.where((n) => n.startsWith('prescriptions/')), isNotEmpty);
    expect(names.toSet(), hasLength(names.length), reason: 'no name is used twice');
    expect(String.fromCharCodes(files.findFile('summary.pdf')!.content.take(5)), '%PDF-');
    final data = jsonDecode(utf8.decode(files.findFile('data.json')!.content)) as Map;
    expect((data['tables'] as Map)['patients'], hasLength(1));
    expect(utf8.decode(files.findFile('README.txt')!.content), contains('Asha Rao'));
  });

  test('when the database refuses, nothing is made', () async {
    final app = ClinicUnderTest()..repo.role = 'manager';
    final patient = await asha(app);
    await expectLater(
      buildPatientExport(repo: app.repo, patient: patient, clinic: await app.repo.clinicProfile(), today: now),
      throwsStateError,
    );
  });
}
