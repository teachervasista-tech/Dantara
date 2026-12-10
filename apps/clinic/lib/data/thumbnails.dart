import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'pdf_pages.dart';

/// Makes the small PNG shown in lists from an image or a PDF's first page.
/// Null when the format cannot be drawn. Overridden in tests.
typedef MakeThumbnail = Future<Uint8List?> Function(Uint8List bytes, String mimeType);

const thumbnailWidth = 360;

final makeThumbnailProvider = Provider<MakeThumbnail>((ref) {
  final openPdf = ref.watch(openPdfProvider);
  return (bytes, mimeType) async {
    try {
      if (mimeType == 'application/pdf') {
        final pdf = await openPdf(bytes);
        try {
          return await pdf.page(0, width: thumbnailWidth);
        } finally {
          pdf.close();
        }
      }
      return mimeType.startsWith('image/') ? await _shrink(bytes) : null;
    } catch (e) {
      debugPrint('No thumbnail: $e');
      return null;
    }
  };
});

Future<Uint8List?> _shrink(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: thumbnailWidth, allowUpscaling: false);
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      return (await image.toByteData(format: ui.ImageByteFormat.png))?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
