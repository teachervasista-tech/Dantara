import 'dart:async';
import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/printing.dart';
import '../../data/providers.dart';
import '../../l10n/strings_en.dart';
import '../common/document_preview.dart';
import '../common/formatting.dart';
import '../common/pdf_theme.dart';

/// A half-page (A5) receipt for money received.
Future<Uint8List> buildReceiptPdf({
  required ClinicProfile clinic,
  required Payment payment,
  required String patientName,
  String? patientCode,
  Invoice? invoice,
  Money? stillDue,
  pw.ThemeData? theme,
}) {
  final doc = pw.Document(title: 'Receipt $patientName', author: clinic.clinicName, theme: theme);
  const small = pw.TextStyle(fontSize: 8);
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  pw.Widget row(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Row(
      children: [
        pw.SizedBox(width: 110, child: pw.Text(label, style: small)),
        pw.Expanded(child: pw.Text(value)),
      ],
    ),
  );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(clinic.clinicName, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text([clinic.branchName, clinic.address].where((s) => s.isNotEmpty).join(' · '), style: small),
          if (clinic.phone.isNotEmpty) pw.Text('Phone ${clinic.phone}', style: small),
          if (clinic.gstRegistered) pw.Text('GSTIN ${clinic.gstin}', style: small),
          pw.Divider(),
          pw.Text('Payment receipt', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          row(
            'Received from',
            [patientName, if (patientCode != null && patientCode.isNotEmpty) '($patientCode)'].join(' '),
          ),
          row('Date', DateFormat('d MMM y, h:mm a', 'en_US').format(payment.receivedAt)),
          row('Towards', invoice == null ? 'Advance for treatment' : 'Invoice ${invoice.number}'),
          row(
            'Paid by',
            [
              methodLabel(payment.method, L10nEn()),
              if (payment.reference != null) 'ref ${payment.reference}',
            ].join(' · '),
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey600)),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Amount ${pdfInr(payment.amount, theme)}',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(amountInWords(payment.amount), style: small),
              ],
            ),
          ),
          if (!payment.refunded.isZero) row('Refunded', pdfInr(payment.refunded, theme)),
          if (stillDue != null) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              stillDue.isZero ? 'This invoice is fully paid.' : 'Still due on this invoice: ${pdfInr(stillDue, theme)}',
              style: bold,
            ),
          ],
          pw.Spacer(),
          pw.Text('This is a receipt for payment, not a tax invoice.', style: small),
        ],
      ),
    ),
  );
  return doc.save();
}

/// Prints the receipt straight away: staff ticked "Print receipt".
Future<void> printReceipt(WidgetRef ref, Payment payment) async {
  final (bytes, patientName) = await _receipt(ref, payment);
  unawaited(logUse(ref, AuditAction.print, ('payments', payment.id)));
  await ref.read(printPdfProvider)(bytes, 'Receipt $patientName');
}

/// Shows the receipt for [payment], ready to print or save.
Future<void> previewReceipt(BuildContext context, WidgetRef ref, Payment payment) async {
  final patient = await ref.read(patientProvider(payment.patientId).future);
  if (!context.mounted) return;
  await previewDocument(
    context,
    name: 'Receipt ${patient.fullName}',
    loggedAs: ('payments', payment.id),
    load: () async => (await _receipt(ref, payment)).$1,
  );
}

Future<(Uint8List, String)> _receipt(WidgetRef ref, Payment payment) async {
  final patient = await ref.read(repositoryProvider).getPatient(payment.patientId);
  final balances = await ref.read(balancesProvider(payment.patientId).future);
  final balance = payment.invoiceId == null
      ? null
      : balances.where((b) => b.invoice.id == payment.invoiceId).firstOrNull;
  final bytes = await buildReceiptPdf(
    clinic: await ref.read(clinicProfileProvider.future),
    payment: payment,
    patientName: patient.fullName,
    patientCode: patient.code,
    invoice: balance?.invoice,
    stillDue: balance?.outstanding,
    theme: await ref.read(pdfThemeProvider.future),
  );
  return (bytes, patient.fullName);
}
