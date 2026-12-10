import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_fonts.dart';

/// A4 tax invoice / bill of supply with the details GST rules ask for:
/// supplier GSTIN, number and date, place of supply, SAC per line, and the
/// tax split. Exempt lines cite the healthcare exemption.
Future<Uint8List> buildInvoicePdf({required ClinicProfile clinic, required Invoice invoice, pw.ThemeData? theme}) {
  final doc = pw.Document(title: '${invoice.number} ${invoice.patientName}', author: clinic.clinicName, theme: theme);
  String money(Money m) => pdfInr(m, theme);
  String plain(Money m) => formatInr(m, symbol: false);
  final title = invoiceDocumentTitle(gstRegistered: clinic.gstRegistered, hasTaxableLines: invoice.hasTaxableLines);
  final intra = invoice.supply == SupplyType.intraState;
  const small = pw.TextStyle(fontSize: 8);
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);

  pw.Widget row(String label, String value, {bool strong = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      children: [
        pw.Expanded(child: pw.Text(label, style: strong ? bold : null)),
        pw.Text(value, style: strong ? bold : null),
      ],
    ),
  );

  final taxHeaders = invoice.hasTaxableLines ? (intra ? ['CGST', 'SGST'] : ['IGST']) : <String>[];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      build: (context) => [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(clinic.clinicName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                  pw.Text([clinic.branchName, clinic.address].where((s) => s.isNotEmpty).join(' · '), style: small),
                  if (clinic.phone.isNotEmpty) pw.Text('Phone ${clinic.phone}', style: small),
                  if (clinic.gstRegistered)
                    pw.Text('GSTIN ${clinic.gstin}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(title, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text('No. ${invoice.number}', style: bold),
                pw.Text(
                  'Date ${DateFormat('d MMM y', 'en_US').format(invoice.date)}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ],
        ),
        pw.Divider(),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Billed to', style: small),
                  pw.Text(invoice.patientName, style: bold),
                  if (invoice.patientCode.isNotEmpty) pw.Text('Patient ${invoice.patientCode}', style: small),
                  if (invoice.customerGstin != null) pw.Text('GSTIN ${invoice.customerGstin}', style: small),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Place of supply', style: small),
                pw.Text(stateLabel(invoice.placeOfSupply), style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: [
            '#',
            'Description',
            'SAC/HSN',
            'Qty',
            'Rate',
            'Discount',
            'Taxable',
            'GST %',
            ...taxHeaders,
            'Amount',
          ],
          data: [
            for (final (n, l) in invoice.lines.indexed)
              [
                '${n + 1}',
                l.description,
                l.sacHsn,
                '${l.quantity}',
                plain(l.unitPrice),
                l.discount.isZero ? '' : plain(l.discount),
                plain(l.taxableValue),
                l.isTaxable ? '${l.rateBps / 100}%' : 'Exempt',
                if (invoice.hasTaxableLines) ...(intra ? [plain(l.cgst), plain(l.sgst)] : [plain(l.igst)]),
                plain(l.total),
              ],
          ],
          headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          columnWidths: {0: const pw.FixedColumnWidth(18), 1: const pw.FlexColumnWidth(4)},
          cellAlignments: {for (var c = 3; c < 10 + taxHeaders.length; c++) c: pw.Alignment.centerRight},
        ),
        pw.SizedBox(height: 10),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.SizedBox(
            width: 240,
            child: pw.Column(
              children: [
                if (!invoice.discount.isZero) row('Discount', '- ${money(invoice.discount)}'),
                if (invoice.hasTaxableLines) row('Taxable value', money(invoice.taxableValue - invoice.exemptValue)),
                if (!invoice.exemptValue.isZero && invoice.hasTaxableLines)
                  row('Exempt value', money(invoice.exemptValue)),
                if (!invoice.cgst.isZero) row('CGST', money(invoice.cgst)),
                if (!invoice.sgst.isZero) row('SGST', money(invoice.sgst)),
                if (!invoice.igst.isZero) row('IGST', money(invoice.igst)),
                pw.Divider(),
                row('Total', money(invoice.total), strong: true),
              ],
            ),
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Text(amountInWords(invoice.total), style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic)),
        pw.SizedBox(height: 14),
        if (clinic.gstRegistered && !invoice.exemptValue.isZero)
          pw.Text(
            'Healthcare services by a clinical establishment are exempt from GST '
            '(Notification 12/2017-Central Tax (Rate), entry 74).',
            style: small,
          ),
        pw.SizedBox(height: 30),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('For ${clinic.clinicName}', style: const pw.TextStyle(fontSize: 9)),
              pw.SizedBox(height: 28),
              pw.Text('Authorised signatory', style: small),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}
