import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pdf_pages_native.dart' if (dart.library.js_interop) 'pdf_pages_web.dart' as impl;

/// An open PDF whose pages are drawn as pictures, one at a time.
abstract interface class PdfPages {
  /// Page sizes in PDF points, in order.
  List<Size> get sizes;

  /// Page [index] as a PNG [width] pixels wide, on white.
  Future<Uint8List> page(int index, {required int width});

  void close();
}

/// Opens a PDF for preview. Throws if the file is damaged or locked with a
/// password. Overridden in tests.
typedef OpenPdf = Future<PdfPages> Function(Uint8List bytes);

final openPdfProvider = Provider<OpenPdf>((ref) => impl.openPdf);
