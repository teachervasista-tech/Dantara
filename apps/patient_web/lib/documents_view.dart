import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/pdf.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import 'link_screen.dart' show TreatmentNames;
import 'save_file.dart';
import 'strings.dart';

/// Loads the fonts PDFs are printed with (null: the built-in font).
typedef LoadPdfTheme = Future<pw.ThemeData?> Function();

/// The documents page: after-care for recent visits, then prescriptions and
/// bills the patient can download. PDFs are made here in the browser from the
/// same builders the clinic prints with, so they match what the clinic hands out.
class DocumentsView extends StatefulWidget {
  const DocumentsView({
    super.key,
    required this.s,
    required this.documents,
    required this.names,
    required this.now,
    required this.saveFile,
    required this.loadTheme,
  });

  final S s;
  final LinkDocuments documents;
  final TreatmentNames names;
  final DateTime now;
  final SaveFile saveFile;
  final LoadPdfTheme loadTheme;

  @override
  State<DocumentsView> createState() => _DocumentsViewState();
}

class _DocumentsViewState extends State<DocumentsView> {
  /// The document being made, so its button shows progress and others wait.
  String? _making;
  Future<pw.ThemeData?>? _theme;

  Future<void> _download(String key, String fileName, Future<Uint8List> Function(pw.ThemeData? theme) build) async {
    final messenger = ScaffoldMessenger.of(context);
    final s = widget.s;
    setState(() => _making = key);
    try {
      // Fonts are about 1.5 MB: fetched on the first download only.
      final theme = await (_theme ??= widget.loadTheme());
      final bytes = await build(theme);
      await widget.saveFile(safeFileName(fileName), bytes);
      messenger.showSnackBar(SnackBar(content: Text(s.downloaded)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(s.pdfFailed)));
    } finally {
      if (mounted) setState(() => _making = null);
    }
  }

  Widget _downloadButton(String key, String fileName, Future<Uint8List> Function(pw.ThemeData? theme) build) {
    final busy = _making == key;
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        key: ValueKey('download-$key'),
        onPressed: _making != null ? null : () => _download(key, fileName, build),
        icon: busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.download_outlined),
        label: Text(widget.s.download),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final d = widget.documents;
    final text = Theme.of(context).textTheme;
    Widget heading(String title) =>
        Padding(padding: const EdgeInsets.only(top: 20, bottom: 4), child: Text(title, style: text.titleMedium));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.yourDocuments, style: text.titleLarge),
      if (d.isEmpty)
        Card(
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(s.noDocuments, key: const Key('no-documents'), style: text.titleMedium),
          ),
        ),
      for (final (i, note) in d.aftercare.indexed)
        Card(
          key: ValueKey('aftercare-$i'),
          margin: const EdgeInsets.only(top: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.afterCare(widget.names.inline(note.procedure)), style: text.titleMedium),
              Text(s.date(note.date), style: text.bodySmall),
              const SizedBox(height: 8),
              if (s.inEnglish.isNotEmpty && note.translations[s.lang.name] == null) Text(s.inEnglish, style: text.bodySmall),
              for (final step in note.translations[s.lang.name] ?? note.steps)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 2, right: 8), child: Icon(Icons.check_circle_outline, size: 18)),
                    Expanded(child: Text(step)),
                  ]),
                ),
              const SizedBox(height: 12),
              Text(s.afterCareNote, style: text.bodySmall),
            ]),
          ),
        ),
      if (d.prescriptions.isNotEmpty) heading(s.prescriptions),
      for (final rx in d.prescriptions)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(s.date(rx.date), style: text.titleSmall),
              if (rx.prescriberName != null) Text(s.prescribedBy(rx.prescriberName!), style: text.bodySmall),
              const SizedBox(height: 6),
              for (final item in rx.items) Text('• ${item.summary}'),
              const SizedBox(height: 8),
              _downloadButton(
                'rx-${rx.id}',
                'Prescription-${_day(rx.date)}.pdf',
                (theme) => buildPrescriptionPdf(
                  clinic: d.clinic,
                  patient: d.patient,
                  prescription: rx,
                  today: widget.now,
                  theme: theme,
                ),
              ),
            ]),
          ),
        ),
      if (d.invoices.isNotEmpty) heading(s.bills),
      for (final bill in d.invoices)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text(bill.invoice.number, style: text.titleSmall)),
                Text(formatInr(bill.invoice.total, showPaise: bill.invoice.total.paise % 100 != 0)),
              ]),
              Text(s.date(bill.invoice.date), style: text.bodySmall),
              const SizedBox(height: 8),
              _downloadButton(
                'bill-${bill.invoice.id}',
                'Bill-${bill.invoice.number}.pdf',
                (theme) => buildInvoicePdf(clinic: bill.seller, invoice: bill.invoice, theme: theme),
              ),
            ]),
          ),
        ),
    ]);
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
