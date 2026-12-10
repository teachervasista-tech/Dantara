import 'dart:typed_data';

import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/pdf_pages.dart';
import 'package:flutter/painting.dart';

/// A PDF that draws a blank pixel for every page: tests have no PDF renderer.
class FakePdf implements PdfPages {
  FakePdf(int pages) : sizes = List.filled(pages, const Size(595, 842));

  @override
  final List<Size> sizes;

  @override
  Future<Uint8List> page(int index, {required int width}) async => DemoRepository.samplePng;

  @override
  void close() {}
}

Future<PdfPages> openFakePdf(Uint8List bytes) async => FakePdf(2);

Future<Uint8List?> fakeThumbnail(Uint8List bytes, String mimeType) async =>
    mimeType == 'application/dicom' ? null : DemoRepository.samplePng;
