import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/widgets.dart' as pw;

/// Noto Sans for PDFs: covers the rupee sign, and falls back to Noto Sans
/// Devanagari for names written in Hindi or Marathi. Null if the fonts cannot
/// be loaded, in which case PDFs use the built-in font and "Rs.".
final pdfThemeProvider = FutureProvider<pw.ThemeData?>((ref) async {
  try {
    Future<pw.Font> load(String name) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));
    return pw.ThemeData.withFont(
      base: await load('NotoSans-Regular'),
      bold: await load('NotoSans-Bold'),
      fontFallback: [await load('NotoSansDevanagari-Regular')],
    );
  } catch (_) {
    return null;
  }
});

/// Money for a PDF: "₹12,000" with Noto fonts, "Rs. 12,000.00" with the built-in font.
String pdfInr(Money m, pw.ThemeData? theme) => theme == null ? 'Rs. ${formatInr(m, symbol: false)}' : formatInr(m);
