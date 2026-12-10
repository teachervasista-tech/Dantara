import 'dart:typed_data';

import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/file_source.dart';
import '../../data/printing.dart';
import 'formatting.dart';
import 'pdf_view.dart';

/// Shows a document the app has made, so it can be checked before it is
/// printed or saved. [load] builds the PDF.
Future<void> previewDocument(
  BuildContext context, {
  required String name,
  required Future<Uint8List> Function() load,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => DocumentPreviewScreen(name: name, load: load),
  ),
);

class DocumentPreviewScreen extends ConsumerStatefulWidget {
  const DocumentPreviewScreen({super.key, required this.name, required this.load});
  final String name;
  final Future<Uint8List> Function() load;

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
      onPressed: bytes == null ? null : () => saveFile(context, ref, bytes, '${widget.name}.pdf', 'application/pdf'),
      icon: const Icon(Icons.download_outlined),
      label: const Text('Save'),
    );
    final print = FilledButton.icon(
      key: const Key('preview-print'),
      onPressed: bytes == null ? null : () => printFile(context, ref, bytes, widget.name),
      icon: const Icon(Icons.print_outlined),
      label: const Text('Print'),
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

/// Saves a copy and says how it went.
Future<void> saveFile(BuildContext context, WidgetRef ref, Uint8List bytes, String name, String mimeType) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (await ref.read(saveFileProvider)(bytes, name, mimeType)) {
      messenger.showSnackBar(SnackBar(content: Text('Saved ${safeFileName(name)}')));
    }
  } catch (e) {
    debugPrint('Saving failed: $e');
    messenger.showSnackBar(const SnackBar(content: Text('The file could not be saved. Try again.')));
  }
}

Future<void> printFile(BuildContext context, WidgetRef ref, Uint8List bytes, String name) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(printPdfProvider)(bytes, name);
  } catch (e) {
    debugPrint('Printing failed: $e');
    messenger.showSnackBar(
      const SnackBar(content: Text('The printer could not be opened. Save the file and print it from there.')),
    );
  }
}
