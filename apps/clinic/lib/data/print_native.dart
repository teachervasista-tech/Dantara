import 'dart:typed_data';

import 'package:printing/printing.dart';

Future<void> printPdf(Uint8List bytes, String name) => Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
