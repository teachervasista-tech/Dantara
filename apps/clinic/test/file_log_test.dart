import 'package:dantara_clinic/features/common/document_preview.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'clinical_test.dart' show openAsha;
import 'preview_test.dart' show ClinicUnderTest, UploadRepo, openFile, pump, tapKey;

/// The audit log, oldest first, as "summary · table · row".
Future<List<String>> uses(ClinicUnderTest app) async => [
  for (final e in (await app.repo.auditLog()).reversed)
    if (const {AuditAction.view, AuditAction.print, AuditAction.save, AuditAction.export}.contains(e.action) &&
        e.tableName != 'patients')
      '${e.summary} · ${e.rowId}',
];

Future<Attachment> ashaFile(ClinicUnderTest app, String name) async {
  final asha = (await app.repo.searchPatients('Asha')).single;
  return (await app.repo.attachments(asha.id)).firstWhere((f) => f.fileName == name);
}

/// Opens a document preview the way the billing and visit screens do.
Future<void> preview(WidgetTester tester, LoggedAs loggedAs) async {
  previewDocument(
    tester.element(find.byType(Scaffold).first),
    name: 'Test document',
    load: () async => Uint8List.fromList('%PDF-1.4'.codeUnits),
    loggedAs: loggedAs,
  );
  await tester.pumpAndSettle();
}

/// The audit log cannot be written to, as without a connection.
class NoLogRepo extends UploadRepo {
  @override
  Future<void> logFileUse(AuditAction action, String table, String rowId) async =>
      throw Exception('connection lost');
}

void main() {
  testWidgets('opening a file is recorded once, each file as it is shown', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await tester.tap(find.byKey(const ValueKey('kind-iopa')));
    await tester.pumpAndSettle();
    final postOp = await ashaFile(app, 'iopa-36-postop.jpg');
    final preOp = await ashaFile(app, 'iopa-36-preop.jpg');

    await openFile(tester, app, 'iopa-36-postop.jpg');
    expect(await uses(app), ['File opened · ${postOp.id}']);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tapKey(tester, 'viewer-previous');
    expect(await uses(app), ['File opened · ${postOp.id}', 'File opened · ${preOp.id}'],
        reason: 'going back to a file already open is not a new entry');
  });

  testWidgets('printing and saving a file are recorded, and name the patient', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await openFile(tester, app, 'sample-blood-report.pdf');
    await tapKey(tester, 'viewer-print');
    await tapKey(tester, 'viewer-download');
    final report = await ashaFile(app, 'sample-blood-report.pdf');
    expect(await uses(app), [
      'File opened · ${report.id}',
      'File printed · ${report.id}',
      'File saved as a copy · ${report.id}',
    ]);
    final entries = await app.repo.auditLog(tableName: 'attachments');
    expect(entries.map((e) => e.patientName).toSet(), {'Asha Rao'});
  });

  testWidgets('comparing two files records both', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await tapKey(tester, 'compare-mode');
    await openFile(tester, app, 'iopa-36-postop.jpg');
    await openFile(tester, app, 'iopa-36-preop.jpg');
    await tester.tap(find.text('Compare 2/2'));
    await tester.pumpAndSettle();
    expect(await uses(app), hasLength(2));
    expect((await uses(app)).every((u) => u.startsWith('File opened')), isTrue);
  });

  testWidgets('a document is recorded when printed or saved, not when only looked at', (tester) async {
    final app = await pump(tester);
    await preview(tester, ('invoices', 'inv-1'));
    expect(await uses(app), isEmpty);
    await tapKey(tester, 'preview-print');
    await tapKey(tester, 'preview-save');
    expect(await uses(app), ['Invoice printed · inv-1', 'Invoice saved as a copy · inv-1']);
    expect(app.printed, ['Test document']);
    expect(app.saved, [('Test document.pdf', 'application/pdf')]);
  });

  testWidgets('a receipt is recorded as a receipt', (tester) async {
    final app = await pump(tester);
    await preview(tester, ('payments', 'pay-1'));
    await tapKey(tester, 'preview-print');
    expect(await uses(app), ['Receipt printed · pay-1']);
  });

  testWidgets('a report copied out is recorded', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final app = await pump(tester);
    await tester.tap(find.text('Reports').first);
    await tester.pumpAndSettle();
    await tapKey(tester, 'copy-csv');
    expect(await uses(app), ['Report exported · b1']);
  });

  testWidgets('when the log cannot be written, the work still goes ahead', (tester) async {
    final app = await pump(tester, repo: NoLogRepo());
    await openAsha(tester, 'Files');
    await openFile(tester, app, 'sample-blood-report.pdf');
    expect(find.text('Page 1 of 2'), findsOneWidget);
    await tapKey(tester, 'viewer-print');
    await tapKey(tester, 'viewer-download');
    expect(app.printed, ['sample-blood-report.pdf']);
    expect(app.saved, hasLength(1));
    expect(find.text('Saved sample-blood-report.pdf'), findsOneWidget);
  });
}
