import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/file_source.dart';
import '../../data/printing.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../common/formatting.dart';

final _fileDate = DateFormat('d MMM y');

/// Guesses the attachment type from the file name.
AttachmentKind guessKind(String fileName) {
  final n = fileName.toLowerCase();
  if (n.contains('opg') || n.contains('pano')) return AttachmentKind.opg;
  if (n.contains('cbct')) return AttachmentKind.cbct;
  if (n.contains('iopa') || n.endsWith('.dcm') || n.contains('rvg')) return AttachmentKind.iopa;
  if (n.endsWith('.stl') || n.endsWith('.zip')) return AttachmentKind.scan;
  if (n.endsWith('.pdf')) return AttachmentKind.document;
  return AttachmentKind.photo;
}

/// Pick → describe (type, teeth, caption) → upload.
Future<void> uploadFlow(BuildContext context, WidgetRef ref, {required String patientId, String? encounterId}) async {
  var source = FileSourceKind.files;
  if (cameraAvailable) {
    final chosen = await showModalBottomSheet<FileSourceKind>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(ctx, FileSourceKind.camera),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: const Text('Choose file'),
              onTap: () => Navigator.pop(ctx, FileSourceKind.files),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    source = chosen;
  }
  final file = await ref.read(pickFileProvider)(source);
  if (file == null || !context.mounted) return;
  final problem = attachmentProblem(fileName: file.name, sizeBytes: file.bytes.length);
  if (problem != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
    return;
  }
  final details = await showDialog<({AttachmentKind kind, List<Tooth> teeth, String caption})>(
    context: context,
    builder: (_) => _UploadDialog(fileName: file.name),
  );
  if (details == null) return;
  await ref
      .read(repositoryProvider)
      .uploadAttachment(
        NewAttachment(
          patientId: patientId,
          fileName: file.name,
          bytes: file.bytes,
          kind: details.kind,
          teeth: details.teeth,
          caption: details.caption,
          encounterId: encounterId,
        ),
      );
  ref.invalidate(attachmentsProvider(patientId));
}

class _UploadDialog extends StatefulWidget {
  const _UploadDialog({required this.fileName});
  final String fileName;
  @override
  State<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends State<_UploadDialog> {
  late var _kind = guessKind(widget.fileName);
  final _teeth = TextEditingController();
  final _caption = TextEditingController();
  String? _teethError;

  @override
  void dispose() {
    _teeth.dispose();
    _caption.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.fileName, overflow: TextOverflow.ellipsis),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<AttachmentKind>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'Type'),
            items: [for (final k in AttachmentKind.values) DropdownMenuItem(value: k, child: Text(k.label))],
            onChanged: (k) => setState(() => _kind = k!),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('upload-teeth'),
            controller: _teeth,
            decoration: InputDecoration(labelText: 'Teeth (FDI, e.g. 36, 37)', errorText: _teethError),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('upload-caption'),
            controller: _caption,
            decoration: const InputDecoration(labelText: 'Caption'),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        key: const Key('upload-save'),
        onPressed: () {
          try {
            final teeth = parseTeeth(_teeth.text);
            Navigator.pop(context, (kind: _kind, teeth: teeth, caption: _caption.text.trim()));
          } on FormatException catch (e) {
            setState(() => _teethError = e.message);
          }
        },
        child: const Text('Upload'),
      ),
    ],
  );
}

/// Thumbnail with type, teeth and date.
class AttachmentTile extends ConsumerWidget {
  const AttachmentTile({super.key, required this.attachment, this.selected = false, this.onTap});
  final Attachment attachment;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attachment;
    final scheme = Theme.of(context).colorScheme;
    final thumb = a.isImage
        ? switch (ref.watch(attachmentBytesProvider(a))) {
            AsyncData(:final value) => Image.memory(value, fit: BoxFit.cover, gaplessPlayback: true),
            AsyncError() => const Icon(Icons.broken_image_outlined),
            _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
          }
        : Icon(a.kind == AttachmentKind.document ? Icons.picture_as_pdf_outlined : Icons.view_in_ar_outlined, size: 40);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 3 : 1),
      ),
      child: InkWell(
        key: ValueKey('file-${a.id}'),
        onTap:
            onTap ??
            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AttachmentViewer(attachment: a))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: scheme.surfaceContainerHighest,
                child: Center(child: thumb),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(6),
              child: Text(
                [a.kind.label, if (a.teeth.isNotEmpty) a.teeth.join(','), _fileDate.format(a.createdAt)].join(' · '),
                style: Theme.of(context).textTheme.labelSmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// All the patient's photos, X-rays, scans and documents.
class FilesTab extends ConsumerStatefulWidget {
  const FilesTab({super.key, required this.patientId});
  final String patientId;
  @override
  ConsumerState<FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends ConsumerState<FilesTab> {
  AttachmentKind? _kind;
  Tooth? _tooth;
  var _compare = false;
  final _selected = <Attachment>[];

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(attachmentsProvider(widget.patientId));
    return Scaffold(
      floatingActionButton: _compare
          ? FloatingActionButton.extended(
              heroTag: 'compare-go',
              onPressed: _selected.length == 2
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CompareScreen(left: _selected[0], right: _selected[1]),
                      ),
                    )
                  : null,
              icon: const Icon(Icons.compare),
              label: Text('Compare ${_selected.length}/2'),
            )
          : FloatingActionButton.extended(
              heroTag: 'upload',
              onPressed: () => uploadFlow(context, ref, patientId: widget.patientId),
              icon: const Icon(Icons.upload_file),
              label: const Text('Upload'),
            ),
      body: asyncView(files, (all) {
        final list = all
            .where((a) => _kind == null || a.kind == _kind)
            .where((a) => _tooth == null || a.teeth.contains(_tooth))
            .toList();
        final teeth = {for (final a in all) ...a.teeth}.toList()..sort();
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _kind == null,
                      onSelected: (_) => setState(() => _kind = null),
                    ),
                    for (final k in AttachmentKind.values)
                      if (all.any((a) => a.kind == k))
                        ChoiceChip(
                          label: Text(k.label),
                          selected: _kind == k,
                          onSelected: (_) => setState(() => _kind = k),
                        ),
                    if (teeth.isNotEmpty)
                      DropdownButton<Tooth?>(
                        value: _tooth,
                        hint: const Text('Any tooth'),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Any tooth')),
                          for (final t in teeth) DropdownMenuItem(value: t, child: Text('Tooth ${t.fdi}')),
                        ],
                        onChanged: (t) => setState(() => _tooth = t),
                      ),
                    FilterChip(
                      key: const Key('compare-mode'),
                      avatar: const Icon(Icons.compare, size: 16),
                      label: const Text('Compare'),
                      selected: _compare,
                      onSelected: (v) => setState(() {
                        _compare = v;
                        _selected.clear();
                      }),
                    ),
                  ],
                ),
              ),
            ),
            if (list.isEmpty)
              const SliverFillRemaining(child: Center(child: Text('No files yet.')))
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                sliver: SliverGrid.extent(
                  maxCrossAxisExtent: 180,
                  childAspectRatio: 0.85,
                  children: [
                    for (final a in list)
                      AttachmentTile(
                        attachment: a,
                        selected: _selected.contains(a),
                        onTap: _compare
                            ? () => setState(() {
                                if (_selected.contains(a)) {
                                  _selected.remove(a);
                                } else if (a.isImage) {
                                  if (_selected.length == 2) _selected.removeAt(0);
                                  _selected.add(a);
                                }
                              })
                            : null,
                      ),
                  ],
                ),
              ),
          ],
        );
      }),
    );
  }
}

class AttachmentViewer extends ConsumerWidget {
  const AttachmentViewer({super.key, required this.attachment});
  final Attachment attachment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attachment;
    final bytes = ref.watch(attachmentBytesProvider(a));
    final details = [
      if (a.teeth.isNotEmpty) 'Teeth ${a.teeth.join(', ')}',
      _fileDate.format(a.createdAt),
      if (a.sizeBytes != null) '${(a.sizeBytes! / 1024).ceil()} KB',
      a.fileName,
    ].join(' · ');
    return Scaffold(
      appBar: AppBar(title: Text(a.caption.isNotEmpty ? a.caption : a.kind.label)),
      body: Column(
        children: [
          Expanded(
            child: asyncView(
              bytes,
              (data) => a.isImage
                  ? InteractiveViewer(maxScale: 8, child: Center(child: Image.memory(data)))
                  : Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.insert_drive_file_outlined, size: 64),
                          const SizedBox(height: 12),
                          if (a.mimeType == 'application/pdf')
                            FilledButton.icon(
                              onPressed: () => ref.read(printPdfProvider)(data, a.fileName),
                              icon: const Icon(Icons.open_in_new),
                              label: const Text('Open / print'),
                            )
                          else
                            const Text('Open this file in your imaging software.'),
                        ],
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(details, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// Before/after view: two images side by side (stacked on phones), each zoomable.
class CompareScreen extends ConsumerWidget {
  const CompareScreen({super.key, required this.left, required this.right});
  final Attachment left;
  final Attachment right;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordered = [left, right]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    Widget pane(Attachment a, String label) => Expanded(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              '$label · ${a.kind.label} · ${_fileDate.format(a.createdAt)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Expanded(
            child: asyncView(
              ref.watch(attachmentBytesProvider(a)),
              (data) => InteractiveViewer(maxScale: 8, child: Center(child: Image.memory(data))),
            ),
          ),
        ],
      ),
    );
    final panes = [pane(ordered[0], 'Before'), const VerticalDivider(width: 1), pane(ordered[1], 'After')];
    return Scaffold(
      appBar: AppBar(title: const Text('Compare')),
      body: ScreenSizeLayout(
        wide: Row(children: panes),
        narrow: Column(children: [panes[0], const Divider(height: 1), panes[2]]),
      ),
    );
  }
}

class ScreenSizeLayout extends StatelessWidget {
  const ScreenSizeLayout({super.key, required this.wide, required this.narrow});
  final Widget wide;
  final Widget narrow;
  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).width >= 700 ? wide : narrow;
}
