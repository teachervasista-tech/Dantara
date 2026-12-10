import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// A5 prescription on clinic letterhead, as Indian clinics hand to patients.
/// Pass [theme] (from [loadPdfTheme]) to print names in Indian scripts.
Future<Uint8List> buildPrescriptionPdf({
  required ClinicProfile clinic,
  required Patient patient,
  required Prescription prescription,
  required DateTime today,
  pw.ThemeData? theme,
}) {
  final doc = pw.Document(title: 'Prescription ${patient.fullName}', author: clinic.clinicName, theme: theme);
  final date = DateFormat('d MMM y', 'en_US').format(prescription.date);
  final age = patient.ageOn(today);
  final allergies = patient.alerts.where((a) => a.kind == 'allergy').map((a) => a.description).join(', ');

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(clinic.clinicName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.Text(
            [clinic.branchName, clinic.address].where((s) => s.isNotEmpty).join(' · '),
            style: const pw.TextStyle(fontSize: 8),
          ),
          if (clinic.phone.isNotEmpty) pw.Text('Phone ${clinic.phone}', style: const pw.TextStyle(fontSize: 8)),
          pw.Divider(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '${patient.fullName}  (${patient.code})'
                '${age == null ? '' : ' · $age y'}${patient.gender == null ? '' : ' · ${patient.gender!.name}'}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              ),
              pw.Text(date, style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
          if (allergies.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text('Allergies: $allergies', style: pw.TextStyle(fontSize: 9, color: PdfColors.red800)),
            ),
          pw.SizedBox(height: 14),
          pw.Text('Rx', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          for (final (i, item) in prescription.items.indexed)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('${i + 1}. ${item.drug}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.Text(
                    [item.dose, item.frequency, item.duration].where((s) => s.isNotEmpty).join(' — '),
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                  if (item.instructions.isNotEmpty)
                    pw.Text(item.instructions, style: pw.TextStyle(fontSize: 9, fontStyle: pw.FontStyle.italic)),
                ],
              ),
            ),
          if (prescription.notes.isNotEmpty) pw.Text(prescription.notes, style: const pw.TextStyle(fontSize: 9)),
          pw.Spacer(),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.SizedBox(height: 24),
                pw.Text(
                  prescription.prescriberName ?? '',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                ),
                if (prescription.prescriberRegistration != null)
                  pw.Text('Reg. No. ${prescription.prescriberRegistration}', style: const pw.TextStyle(fontSize: 8)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}
