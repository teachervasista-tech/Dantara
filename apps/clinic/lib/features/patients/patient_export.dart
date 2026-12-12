import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/file_source.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../l10n/l10n.dart';
import '../common/pdf_theme.dart';
import '../plans/plan_pdf.dart';
import 'patient_record_pdf.dart';

/// Asks, then makes and saves one ZIP with everything held about [patient]
/// (owners only; the database refuses anyone else and logs the export).
Future<void> exportPatientData(BuildContext context, WidgetRef ref, Patient patient) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr.exportPatientDataTitle(patient.fullName)),
      content: SizedBox(width: 440, child: Text(tr.exportPatientDataBody)),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(tr.cancel)),
        FilledButton(
          key: const Key('export-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(tr.export),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  final repo = ref.read(repositoryProvider);
  final save = ref.read(saveFileProvider);
  final clinic = await ref.read(clinicProfileProvider.future);
  final theme = await ref.read(pdfThemeProvider.future);
  final today = ref.read(clockProvider)();
  if (!context.mounted) return;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      key: const Key('export-progress'),
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 20),
          Expanded(child: Text(tr.preparingExport)),
        ],
      ),
    ),
  );
  Uint8List? zip;
  String? error;
  try {
    zip = await buildPatientExport(repo: repo, patient: patient, clinic: clinic, today: today, theme: theme);
  } on StateError catch (e) {
    error = trCore(e.message);
  } catch (e) {
    debugPrint('Export failed: $e');
    error = tr.exportFailed;
  }
  navigator.pop();
  if (zip == null) {
    messenger.showSnackBar(SnackBar(content: Text(error ?? tr.exportFailed)));
    return;
  }
  final name = '${patient.code} ${patient.fullName} ${isoDate(today)}.zip';
  try {
    if (await save(zip, name, 'application/zip')) {
      messenger.showSnackBar(SnackBar(content: Text(tr.saved(safeFileName(name)))));
    }
  } catch (e) {
    debugPrint('Saving the export failed: $e');
    messenger.showSnackBar(SnackBar(content: Text(tr.theFileCouldNotBeSaved)));
  }
}

/// The export, as a ZIP:
///
/// * `README.txt`: what is in it
/// * `summary.pdf`: details, alerts and visit notes, readable by anyone
/// * `prescriptions/`, `bills/`, `plans/`: the documents as the clinic prints them
/// * `files/`: X-rays, photos, scans and documents as uploaded
/// * `data.json`: every record held, as the database stores it
///
/// Asks the database for the data first: when it refuses, nothing is made.
Future<Uint8List> buildPatientExport({
  required ClinicRepository repo,
  required Patient patient,
  required ClinicProfile clinic,
  required DateTime today,
  pw.ThemeData? theme,
}) async {
  final data = await repo.exportPatient(patient.id);
  final archive = Archive();
  final used = <String>{};
  void add(String folder, String name, List<int> bytes) {
    var path = folder.isEmpty ? safeFileName(name) : '$folder/${safeFileName(name)}';
    final dot = path.lastIndexOf('.');
    for (var n = 2; used.contains(path); n++) {
      path = '${path.substring(0, dot)} ($n)${path.substring(dot)}';
    }
    used.add(path);
    archive.add(ArchiveFile.bytes(path, bytes));
  }

  final day = DateFormat('yyyy-MM-dd');
  final encounters = await repo.encounters(patient.id);
  add('', 'summary.pdf', await buildPatientSummaryPdf(
    clinic: clinic,
    patient: patient,
    encounters: encounters,
    today: today,
    theme: theme,
  ));
  for (final rx in await repo.prescriptions(patient.id)) {
    add('prescriptions', '${day.format(rx.date)} prescription.pdf', await buildPrescriptionPdf(
      clinic: clinic,
      patient: patient,
      prescription: rx,
      today: today,
      theme: theme,
    ));
  }
  for (final invoice in await repo.invoices(patientId: patient.id)) {
    add('bills', '${invoice.number}.pdf', await buildInvoicePdf(clinic: clinic, invoice: invoice, theme: theme));
  }
  // Plans still being worked on are in data.json; printing one would record
  // a new version, which an export must not do.
  for (final plan in await repo.plans(patient.id)) {
    if (plan.isEditable) continue;
    final decision = await repo.planDecision(plan.id);
    add('plans', '${plan.title} v${decision?.version ?? plan.version}.pdf', await buildPlanPdf(
      clinic: clinic,
      patient: patient,
      version: await repo.planVersion(plan.id, decision?.version ?? plan.version),
      today: today,
      decision: decision,
      signatureSvg: decision == null ? null : await repo.signatureSvg(decision),
      theme: theme,
    ));
  }
  for (final file in await repo.attachments(patient.id)) {
    add('files', '${day.format(file.createdAt)} ${file.fileName}', await repo.attachmentBytes(file));
  }
  add('', 'data.json', utf8.encode(const JsonEncoder.withIndent('  ').convert(data)));
  add('', 'README.txt', utf8.encode(exportReadme(clinic, patient, today)));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
