import 'dart:async';
import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/file_source.dart';
import '../../data/printing.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../l10n/l10n.dart';
import 'formatting.dart';
import 'pdf_view.dart';

/// The record a file or document comes from, for the audit log: a table and
/// a row id, such as `('invoices', invoice.id)`.
typedef LoggedAs = (String table, String id);

/// Writes to the audit log that a file or document was used. It never stops
/// the work: when it cannot be written, for example without a connection,
/// it is skipped.
Future<void> logUse(WidgetRef ref, AuditAction action, LoggedAs? what) =>
    _logWith(ref.read(repositoryProvider), action, what);

Future<void> _logWith(ClinicRepository repo, AuditAction action, LoggedAs? what) async {
  if (what == null || what.$2.isEmpty) return;
  try {
    await repo.logFileUse(action, what.$1, what.$2).timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('Could not record ${action.name} of ${what.$1}: $e');
  }
}

/// Shows a document the app has made, so it can be checked before it is
/// printed or saved. [load] builds the PDF; printing and saving it are
/// recorded against [loggedAs].
Future<void> previewDocument(
  BuildContext context, {
  required String name,
  required Future<Uint8List> Function() load,
  LoggedAs? loggedAs,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => DocumentPreviewScreen(name: name, load: load, loggedAs: loggedAs),
  ),
);

class DocumentPreviewScreen extends ConsumerStatefulWidget {
  const DocumentPreviewScreen({super.key, required this.name, required this.load, this.loggedAs});
  final String name;
  final Future<Uint8List> Function() load;
  final LoggedAs? loggedAs;

  @override
  ConsumerState<DocumentPreviewScreen> createState() => _DocumentPreviewScreenState();
}

class _DocumentPreviewScreenState extends ConsumerState<DocumentPreviewScreen> {
  AsyncValue<Uint8List> _pdf = const AsyncLoading();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pdf = await AsyncValue.guard(widget.load);
    if (mounted) setState(() => _pdf = pdf);
  }

  void _retry() {
    setState(() => _pdf = const AsyncLoading());
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _pdf.value;
    final compact = ScreenSize.of(context) == ScreenSize.compact;
    final save = OutlinedButton.icon(
      key: const Key('preview-save'),
      onPressed: bytes == null
          ? null
          : () => saveFile(context, ref, bytes, '${widget.name}.pdf', 'application/pdf', loggedAs: widget.loggedAs),
      icon: const Icon(Icons.download_outlined),
      label: Text(tr.save),
    );
    final print = FilledButton.icon(
      key: const Key('preview-print'),
      onPressed: bytes == null ? null : () => printFile(context, ref, bytes, widget.name, loggedAs: widget.loggedAs),
      icon: const Icon(Icons.print_outlined),
      label: Text(tr.print),
    );
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(widget.name),
        actions: compact ? null : [save, const SizedBox(width: 8), print, const SizedBox(width: 16)],
      ),
      body: asyncView(_pdf, (data) => PdfPagesView(bytes: data), onRetry: _retry),
      bottomNavigationBar: compact
          ? Material(
              color: Theme.of(context).colorScheme.surface,
              child: SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(child: save),
                    const SizedBox(width: 12),
                    Expanded(child: print),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

/// Saves a copy and says how it went. A copy saved is recorded against [loggedAs].
Future<void> saveFile(
  BuildContext context,
  WidgetRef ref,
  Uint8List bytes,
  String name,
  String mimeType, {
  LoggedAs? loggedAs,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  // Read now: the screen may be gone by the time the copy is saved.
  final repo = ref.read(repositoryProvider);
  try {
    if (await ref.read(saveFileProvider)(bytes, name, mimeType)) {
      unawaited(_logWith(repo, AuditAction.save, loggedAs));
      messenger.showSnackBar(SnackBar(content: Text(tr.saved(safeFileName(name)))));
    }
  } catch (e) {
    debugPrint('Saving failed: $e');
    messenger.showSnackBar(SnackBar(content: Text(tr.theFileCouldNotBeSaved)));
  }
}

/// Opens the print window. Opening it is recorded against [loggedAs]: whether
/// the page then reached a printer is not known to the app.
Future<void> printFile(BuildContext context, WidgetRef ref, Uint8List bytes, String name, {LoggedAs? loggedAs}) async {
  final messenger = ScaffoldMessenger.of(context);
  unawaited(logUse(ref, AuditAction.print, loggedAs));
  try {
    await ref.read(printPdfProvider)(bytes, name);
  } catch (e) {
    debugPrint('Printing failed: $e');
    messenger.showSnackBar(SnackBar(content: Text(tr.thePrinterCouldNotBeOpened)));
  }
}
