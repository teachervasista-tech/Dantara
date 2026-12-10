import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'print_native.dart' if (dart.library.js_interop) 'print_web.dart' as impl;

/// Opens the system print / save-as-PDF dialog. Overridden in tests.
typedef PrintPdf = Future<void> Function(Uint8List bytes, String name);

final printPdfProvider = Provider<PrintPdf>((ref) => impl.printPdf);
