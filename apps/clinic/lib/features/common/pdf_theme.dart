import 'package:dantara_ui/pdf.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/widgets.dart' as pw;

export 'package:dantara_ui/pdf.dart' show pdfInr;

/// The PDF fonts from dantara_ui, loaded once. Null if they cannot be loaded,
/// in which case PDFs use the built-in font and "Rs.".
final pdfThemeProvider = FutureProvider<pw.ThemeData?>((ref) => loadPdfTheme());
