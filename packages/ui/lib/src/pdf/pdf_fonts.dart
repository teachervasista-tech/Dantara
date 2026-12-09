import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:pdf/widgets.dart' as pw;

/// Noto Sans for PDFs: covers the rupee sign, and falls back to Noto Sans
/// Devanagari for names written in Hindi or Marathi. Null if the fonts cannot
/// be loaded, in which case PDFs use the built-in font and "Rs.".
///
/// The fonts ship with this package (SIL Open Font License, see
/// assets/fonts/OFL.txt) and are about 1.5 MB, so load them only when a PDF
/// is made. On the web they are fetched on first use.
Future<pw.ThemeData?> loadPdfTheme({AssetBundle? bundle}) async {
  final assets = bundle ?? rootBundle;
  try {
    Future<pw.Font> load(String name) async =>
        pw.Font.ttf(await assets.load('packages/dantara_ui/assets/fonts/$name.ttf'));
    return pw.ThemeData.withFont(
      base: await load('NotoSans-Regular'),
      bold: await load('NotoSans-Bold'),
      fontFallback: [await load('NotoSansDevanagari-Regular')],
    );
  } catch (_) {
    return null;
  }
}

/// Money for a PDF: "₹12,000" with Noto fonts, "Rs. 12,000.00" with the built-in font.
String pdfInr(Money m, pw.ThemeData? theme) => theme == null ? 'Rs. ${formatInr(m, symbol: false)}' : formatInr(m);
