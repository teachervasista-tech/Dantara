import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:printing/printing.dart';

import 'pdf_pages.dart';

const _pointsPerInch = 72.0;
const _measureDpi = 12.0;

/// Android and Windows: the system's own PDF renderer, through `printing`.
Future<PdfPages> openPdf(Uint8List bytes) async {
  // The plugin reports no page count, so a tiny pass over the pages gives it.
  final sizes = <Size>[];
  await for (final page in _raster(bytes, null, _measureDpi)) {
    sizes.add(Size(page.width.toDouble(), page.height.toDouble()) * (_pointsPerInch / _measureDpi));
  }
  if (sizes.isEmpty) throw const FormatException('The PDF has no pages');
  return _NativePdf(bytes, sizes);
}

/// A plugin may end a good document with an empty error; that is not a failure.
Stream<PdfRaster> _raster(Uint8List bytes, List<int>? pages, double dpi) =>
    Printing.raster(bytes, pages: pages, dpi: dpi).handleError((_) {}, test: (e) => e == '');

class _NativePdf implements PdfPages {
  _NativePdf(this._bytes, this.sizes);
  final Uint8List _bytes;

  @override
  final List<Size> sizes;

  @override
  Future<Uint8List> page(int index, {required int width}) async {
    final dpi = width / sizes[index].width * _pointsPerInch;
    final raster = await _raster(_bytes, [index], dpi).first;
    final image = await raster.toImage();
    // The plugins leave the paper transparent.
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawColor(const Color(0xFFFFFFFF), BlendMode.src)
      ..drawImage(image, Offset.zero, Paint());
    final picture = recorder.endRecording();
    final page = await picture.toImage(image.width, image.height);
    try {
      final png = await page.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List();
    } finally {
      picture.dispose();
      image.dispose();
      page.dispose();
    }
  }

  @override
  void close() {}
}
