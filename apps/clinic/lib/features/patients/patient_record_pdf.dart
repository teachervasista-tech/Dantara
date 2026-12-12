import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// What is in the export, for whoever opens it.
String exportReadme(ClinicProfile clinic, Patient patient, DateTime today) => '''
Records of ${patient.fullName} (${patient.code}) held by ${clinic.clinicName}
Made on ${DateFormat('d MMMM y', 'en_US').format(today)}

summary.pdf     Details, medical alerts and visit notes
prescriptions/  Prescriptions, as printed by the clinic
bills/          Bills, as printed by the clinic
plans/          Treatment plans that were decided
files/          X-rays, photos, scans and documents, as uploaded
data.json       Every record the clinic holds about you, as stored. It can be
                opened in a text editor, or read by another clinic's software.

This file contains health information. Keep it safe.
''';

/// A readable summary of the record: details, alerts and every visit note,
/// with its addenda. A4, English, like the clinic's other documents.
Future<Uint8List> buildPatientSummaryPdf({
  required ClinicProfile clinic,
  required Patient patient,
  required List<Encounter> encounters,
  required DateTime today,
  pw.ThemeData? theme,
}) {
  final doc = pw.Document(title: 'Record of ${patient.fullName}', author: clinic.clinicName, theme: theme);
  final date = DateFormat('d MMM y', 'en_US');
  final small = const pw.TextStyle(fontSize: 9);
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  final age = patient.ageOn(today);
  pw.Widget field(String label, String value) => value.trim().isEmpty
      ? pw.SizedBox()
      : pw.Padding(
          padding: const pw.EdgeInsets.only(top: 3),
          child: pw.RichText(
            text: pw.TextSpan(
              children: [
                pw.TextSpan(text: '$label: ', style: bold),
                pw.TextSpan(text: value),
              ],
            ),
          ),
        );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      header: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(clinic.clinicName, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text([clinic.branchName, clinic.address].where((s) => s.isNotEmpty).join(' · '), style: small),
          pw.Divider(),
        ],
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          '${patient.fullName} · made ${date.format(today)} · page ${context.pageNumber} of ${context.pagesCount}',
          style: small,
        ),
      ),
      build: (context) => [
        pw.Text('Record of ${patient.fullName}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        field('Patient number', patient.code),
        field('Phone', '+91 ${patient.phone}'),
        if (patient.email != null) field('Email', patient.email!),
        if (patient.dateOfBirth != null) field('Date of birth', date.format(patient.dateOfBirth!)),
        if (age != null) field('Age', '$age years'),
        if (patient.gender != null) field('Gender', patient.gender!.name),
        if (patient.registeredOn != null) field('Registered', date.format(patient.registeredOn!)),
        pw.SizedBox(height: 12),
        pw.Text('Medical alerts', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        if (patient.alerts.isEmpty) pw.Text('None recorded.'),
        for (final a in patient.alerts)
          pw.Bullet(text: '${a.kind[0].toUpperCase()}${a.kind.substring(1)}: ${a.description} (${a.severity})'),
        pw.SizedBox(height: 12),
        pw.Text('Visit notes', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
        if (encounters.isEmpty) pw.Text('None recorded.'),
        for (final e in [...encounters]..sort((a, b) => a.date.compareTo(b.date)))
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.only(top: 6),
            decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: PdfColors.grey400))),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  [
                    date.format(e.date),
                    ?e.dentistName,
                    e.signedAt == null ? 'not signed' : 'signed ${date.format(e.signedAt!)}',
                  ].join(' · '),
                  style: bold,
                ),
                field('Complaint', e.chiefComplaint),
                field('Blood pressure', e.bloodPressure ?? ''),
                field('Diagnosis', e.diagnosis),
                field('Notes', e.notes),
                field('Treatment done', e.treatmentDone),
                field('Materials used', e.materialsUsed),
                field('Next visit', e.nextVisitPlan),
                for (final a in e.addenda)
                  field('Addendum ${date.format(a.at)}${a.authorName == null ? '' : ' (${a.authorName})'}', a.text),
              ],
            ),
          ),
      ],
    ),
  );
  return doc.save();
}
