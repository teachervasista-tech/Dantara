import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/file_source.dart';
import 'package:dantara_clinic/data/pdf_pages.dart';
import 'package:dantara_clinic/data/printing.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/data/repository.dart';
import 'package:dantara_clinic/data/thumbnails.dart';
import 'package:dantara_clinic/features/clinical/image_tools.dart';
import 'package:dantara_clinic/features/common/document_preview.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'clinical_test.dart' show now, openAsha, tapUpload;
import 'fakes.dart';

/// Uploads fail while [failing].
class UploadRepo extends DemoRepository {
  UploadRepo() : super(today: now);
  var failing = false;
  final thumbnails = <Uint8List?>[];
  var asRole = 'owner';

  @override
  Future<StaffMember> me() async =>
      StaffMember(id: 'me', name: 'Me', role: asRole);

  @override
  Future<Attachment> uploadAttachment(NewAttachment attachment) {
    if (failing) throw Exception('connection lost');
    thumbnails.add(attachment.thumbnail);
    return super.uploadAttachment(attachment);
  }
}

class ClinicUnderTest {
  ClinicUnderTest([UploadRepo? repo]) : repo = repo ?? UploadRepo();
  final UploadRepo repo;
  final toPick = <PickedFile>[];
  final printed = <String>[];
  final saved = <(String, String)>[];
}

Future<ClinicUnderTest> pump(
  WidgetTester tester, {
  Size size = const Size(1280, 1100),
  double textScale = 1,
  OpenPdf openPdf = openFakePdf,
  MakeThumbnail thumbnail = fakeThumbnail,
  String role = 'owner',
  UploadRepo? repo,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final app = ClinicUnderTest(repo)..repo.asRole = role;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(app.repo),
        clockProvider.overrideWithValue(() => now),
        printPdfProvider.overrideWithValue((_, name) async => app.printed.add(name)),
        pickFileProvider.overrideWithValue((_) async => app.toPick.removeAt(0)),
        saveFileProvider.overrideWithValue((_, name, mime) async {
          app.saved.add((name, mime));
          return true;
        }),
        openPdfProvider.overrideWithValue(openPdf),
        makeThumbnailProvider.overrideWithValue(thumbnail),
      ],
      child: const DantaraApp(),
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Future<void> openFile(WidgetTester tester, ClinicUnderTest app, String fileName) async {
  final asha = (await app.repo.searchPatients('Asha')).single;
  final file = (await app.repo.attachments(asha.id)).firstWhere((f) => f.fileName == fileName);
  await tester.ensureVisible(find.byKey(ValueKey('file-${file.id}')));
  await tester.tap(find.byKey(ValueKey('file-${file.id}')));
  await tester.pumpAndSettle();
}

String summary(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('viewer-summary'))).data!;
String details(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('viewer-details'))).data!;
List<InteractiveViewer> viewers(WidgetTester tester) =>
    tester.widgetList<InteractiveViewer>(find.byType(InteractiveViewer)).toList();

void main() {
  group('image look', () {
    double shade(ImageLook look, double v) => look.matrix[0] * v + look.matrix[4];

    test('the original changes nothing', () {
      for (final v in [0.0, 100.0, 255.0]) {
        expect(shade(ImageLook.original, v), v);
      }
    });
    test('invert swaps black and white', () {
      expect(shade(const ImageLook(invert: true), 0), 255);
      expect(shade(const ImageLook(invert: true), 255), 0);
    });
    test('contrast spreads tones around mid-grey and brightness lifts them', () {
      const strong = ImageLook(contrast: 1);
      expect(shade(strong, 127.5), 127.5);
      expect(shade(strong, 150), greaterThan(150));
      expect(shade(strong, 100), lessThan(100));
      expect(shade(const ImageLook(brightness: .5), 100), greaterThan(100));
    });
    test('four turns are none', () => expect(const ImageLook(quarterTurns: 3).copyWith(quarterTurns: 4).quarterTurns, 0));
  });

  test('zooming never moves past the edges of the image', () {
    final z = ZoomController()..viewport = const Size(400, 300);
    addTearDown(z.dispose);
    z.zoomBy(4, focal: Offset.zero);
    expect(z.value.getTranslation().x, 0);
    z.zoomBy(100);
    expect(z.scale, closeTo(ZoomController.maxScale, .001));
    z.zoomBy(.0001);
    expect(z.zoomed, isFalse);
    expect(z.value.getTranslation().x, closeTo(0, .001));
  });

  test('file names are safe to save', () {
    expect(safeFileName('DEMO/26-27/00001 Asha Rao.pdf'), 'DEMO-26-27-00001 Asha Rao.pdf');
  });

  testWidgets('upload shows the file and the patient; a failed one can be tried again', (tester) async {
    final app = await pump(tester);
    app.toPick.add(PickedFile(name: 'opg.png', bytes: DemoRepository.samplePng));
    app.repo.failing = true;
    await openAsha(tester, 'Files');
    await tapUpload(tester);
    expect(find.text('Add file for Asha Rao'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('upload-preview')), matching: find.byType(Image)), findsOneWidget);

    await tapKey(tester, 'upload-pick-teeth');
    await tapKey(tester, 'upload-caption');
    await tester.ensureVisible(find.byKey(const ValueKey('tooth-36')));
    await tester.tap(find.byKey(const ValueKey('tooth-36')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('upload-caption')), 'Review');
    await tapKey(tester, 'upload-save');
    expect(find.byKey(const Key('upload-error')), findsOneWidget);
    expect(find.textContaining('connection lost'), findsNothing, reason: 'technical text stays off the screen');
    expect(find.text('Review'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    app.repo.failing = false;
    await tapKey(tester, 'upload-save');
    expect(find.byKey(const Key('upload-preview')), findsNothing);
    expect(find.textContaining('OPG · 36 ·'), findsOneWidget);
    expect(app.repo.thumbnails.single, isNotNull);
  });

  testWidgets('a file without a thumbnail still uploads, and offers a download', (tester) async {
    final app = await pump(tester, thumbnail: (_, _) async => null);
    app.toPick.add(PickedFile(name: 'rvg-36.dcm', bytes: Uint8List.fromList([1, 2, 3])));
    await openAsha(tester, 'Files');
    await tapUpload(tester);
    expect(find.textContaining('No preview for this format'), findsOneWidget);
    await tapKey(tester, 'upload-save');
    expect(app.repo.thumbnails.single, isNull);

    await openFile(tester, app, 'rvg-36.dcm');
    expect(find.text('This file cannot be shown here'), findsOneWidget);
    expect(find.byKey(const Key('tool-invert')), findsNothing);
    await tapKey(tester, 'cannot-show-download');
    expect(app.saved.single, ('rvg-36.dcm', 'application/dicom'));
  });

  testWidgets('roles the database refuses are not offered files', (tester) async {
    await pump(tester, role: 'front_desk');
    await openAsha(tester, 'Billing');
    expect(find.widgetWithText(Tab, 'Files'), findsNothing);
  });

  testWidgets('next and previous follow the filter, and alerts stay in view', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await tester.tap(find.byKey(const ValueKey('kind-iopa')));
    await tester.pumpAndSettle();
    await openFile(tester, app, 'iopa-36-postop.jpg');
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsWidgets);
    expect(details(tester), startsWith('1 of 2'));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(details(tester), contains('iopa-36-preop.jpg'));
    expect(find.byKey(const Key('viewer-next')), findsNothing);
    await tapKey(tester, 'viewer-previous');
    expect(details(tester), contains('iopa-36-postop.jpg'));
  });

  testWidgets('invert keeps the zoom; reset undoes everything', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await openFile(tester, app, 'iopa-36-postop.jpg');
    final zoom = viewers(tester).single.transformationController! as ZoomController;
    await tapKey(tester, 'tool-zoom-in');
    expect(zoom.scale, closeTo(1.5, .001));
    expect(find.byType(ColorFiltered), findsNothing);
    await tapKey(tester, 'tool-invert');
    expect(find.byType(ColorFiltered), findsOneWidget);
    await tapKey(tester, 'tool-invert');
    expect(zoom.scale, closeTo(1.5, .001));
    await tapKey(tester, 'tool-rotate');
    expect(tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns, 1);
    await tapKey(tester, 'tool-reset');
    expect(zoom.zoomed, isFalse);
    expect(tester.widget<RotatedBox>(find.byType(RotatedBox)).quarterTurns, 0);
  });

  testWidgets('a lab report opens in the app and can be printed or saved', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await openFile(tester, app, 'sample-blood-report.pdf');
    expect(summary(tester), startsWith('Document'));
    expect(find.text('Page 1 of 2'), findsOneWidget);
    await tapKey(tester, 'pdf-zoom-in');
    expect(find.text('150%'), findsOneWidget);
    await tapKey(tester, 'viewer-print');
    await tapKey(tester, 'viewer-download');
    expect(app.printed, ['sample-blood-report.pdf']);
    expect(app.saved, [('sample-blood-report.pdf', 'application/pdf')]);
  });

  testWidgets('a PDF that cannot be drawn can still be printed', (tester) async {
    final app = await pump(tester, openPdf: (_) async => throw const FormatException('locked'));
    await openAsha(tester, 'Files');
    await openFile(tester, app, 'sample-blood-report.pdf');
    expect(find.text('This PDF cannot be shown here'), findsOneWidget);
    await tapKey(tester, 'viewer-print');
    expect(app.printed, hasLength(1));
  });

  testWidgets('compare moves both images together until unlinked', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Files');
    await tapKey(tester, 'compare-mode');
    await openFile(tester, app, 'iopa-36-postop.jpg');
    await openFile(tester, app, 'iopa-36-preop.jpg');
    await tester.tap(find.text('Compare 2/2'));
    await tester.pumpAndSettle();
    TransformationController at(int i) => viewers(tester)[i].transformationController!;
    await tapKey(tester, 'tool-zoom-in');
    expect(at(0), same(at(1)));
    await tapKey(tester, 'compare-link');
    expect(at(0), isNot(same(at(1))));
    expect(at(1).value, at(0).value, reason: 'nothing jumps when unlinked');
    await tapKey(tester, 'tool-invert');
    expect(find.byType(ColorFiltered), findsNWidgets(2));
  });

  testWidgets('tapping a tooth on the chart shows its X-rays', (tester) async {
    final app = await pump(tester);
    await openAsha(tester, 'Chart');
    final rect = tester.getRect(find.byKey(const Key('tooth-36')));
    await tester.tapAt(rect.center);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tooth-files')), findsOneWidget);
    await openFile(tester, app, 'iopa-36-preop.jpg');
    expect(summary(tester), startsWith('IOPA X-ray · 36'));
    expect(details(tester), startsWith('2 of 2'));
  });

  testWidgets('viewer, upload form and preview fit a phone with large text', (tester) async {
    final app = await pump(tester, size: const Size(390, 844), textScale: 1.3);
    await openAsha(tester, 'Files');
    app.toPick.add(PickedFile(name: 'report.pdf', bytes: Uint8List.fromList([1])));
    await tapUpload(tester);
    await tapKey(tester, 'upload-pick-teeth');
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await openFile(tester, app, 'iopa-36-postop.jpg');
    await tapKey(tester, 'tool-adjust');
    expect(find.byKey(const Key('tool-contrast')), findsOneWidget);
    expect(tester.takeException(), isNull);

    final context = tester.element(find.byKey(const Key('tool-adjust')));
    previewDocument(context, name: 'Receipt Asha Rao', load: () async => Uint8List(1));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('preview-print')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
