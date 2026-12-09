/// PDFs the clinic and patients both download: invoices and prescriptions,
/// with the fonts they need. A separate library so apps that never print do
/// not compile the `pdf` package.
library;

export 'src/pdf/invoice_pdf.dart';
export 'src/pdf/pdf_fonts.dart';
export 'src/pdf/prescription_pdf.dart';
