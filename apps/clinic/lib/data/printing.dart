import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

/// Opens the system print / save-as-PDF dialog. Overridden in tests.
typedef PrintPdf = Future<void> Function(Uint8List bytes, String name);

final printPdfProvider = Provider<PrintPdf>(
  (ref) =>
      (bytes, name) => Printing.layoutPdf(onLayout: (_) async => bytes, name: name),
);
