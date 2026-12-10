import 'dart:typed_data';

import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/file_source.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../data/thumbnails.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import 'attachment_viewer.dart';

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

/// Pick → check and describe (type, teeth, caption) → upload.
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
              title: Text(tr.takePhoto),
              onTap: () => Navigator.pop(ctx, FileSourceKind.camera),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: Text(tr.chooseFile),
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
  if (problem != null) return showMessage(context, trCore(problem));
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UploadDialog(file: file, patientId: patientId, encounterId: encounterId),
  );
}

/// Stays open until the file is saved, so a failed upload can be tried again
/// without picking the file or typing anything twice.
class _UploadDialog extends ConsumerStatefulWidget {
  const _UploadDialog({required this.file, required this.patientId, this.encounterId});
  final PickedFile file;
  final String patientId;
  final String? encounterId;

  @override
  ConsumerState<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends ConsumerState<_UploadDialog> {
  late final _mime = mimeFromFileName(widget.file.name);
  late final Future<Uint8List?> _thumbnail = ref
      .read(makeThumbnailProvider)(widget.file.bytes, _mime)
      .timeout(const Duration(seconds: 15), onTimeout: () => null);
  late var _kind = guessKind(widget.file.name);
  final _teeth = TextEditingController();
  final _caption = TextEditingController();
  String? _teethError;
  String? _error;
  var _uploading = false;
  var _picking = false;

  @override
  void dispose() {
    _teeth.dispose();
    _caption.dispose();
    super.dispose();
  }

  Set<int> get _picked => {for (final part in _teeth.text.split(RegExp(r'[\s,;]+'))) ?int.tryParse(part)};

  void _toggleTooth(int fdi) {
    final picked = _picked;
    if (!picked.remove(fdi)) picked.add(fdi);
    setState(() {
      _teeth.text = (picked.toList()..sort()).join(', ');
      _teethError = null;
    });
  }

  Future<void> _upload() async {
    final List<Tooth> teeth;
    try {
      teeth = parseTeeth(_teeth.text);
    } on FormatException catch (e) {
      return setState(() => _teethError = trCore(e.message));
    }
    setState(() {
      _uploading = true;
      _teethError = _error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .uploadAttachment(
            NewAttachment(
              patientId: widget.patientId,
              fileName: widget.file.name,
              bytes: widget.file.bytes,
              kind: _kind,
              teeth: teeth,
              caption: _caption.text.trim(),
              encounterId: widget.encounterId,
              thumbnail: await _thumbnail,
            ),
          );
      ref.invalidate(attachmentsProvider(widget.patientId));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = friendlyError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final patient = ref.watch(patientProvider(widget.patientId)).value;
    final danger = DantaraStatusColors.of(context)[StatusTone.danger];
    return PopScope(
      canPop: !_uploading,
      child: AlertDialog(
        insetPadding: const EdgeInsets.all(16),
        scrollable: true,
        title: Text(patient == null ? tr.addFile : tr.addFileFor(patient.fullName)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Preview(file: widget.file, mime: _mime, thumbnail: _thumbnail),
              const SizedBox(height: 8),
              Text(
                '${widget.file.name} · ${fileSize(widget.file.bytes.length)}',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<AttachmentKind>(
                initialValue: _kind,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr.type),
                items: [
                  for (final k in AttachmentKind.values) DropdownMenuItem(value: k, child: Text(trCore(k.label))),
                ],
                onChanged: _uploading ? null : (k) => setState(() => _kind = k!),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('upload-teeth'),
                controller: _teeth,
                enabled: !_uploading,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: tr.teethFdiLabel,
                  errorText: _teethError,
                  suffixIcon: IconButton(
                    key: const Key('upload-pick-teeth'),
                    tooltip: _picking ? tr.hideTeeth : tr.pickTeeth,
                    onPressed: () => setState(() => _picking = !_picking),
                    icon: Icon(_picking ? Icons.expand_less : Icons.grid_on_outlined),
                  ),
                ),
              ),
              if (_picking) _ToothGrid(picked: _picked, onTap: _uploading ? null : _toggleTooth),
              const SizedBox(height: 12),
              TextField(
                key: const Key('upload-caption'),
                controller: _caption,
                enabled: !_uploading,
                decoration: InputDecoration(labelText: tr.caption),
              ),
              if (_error != null)
                Container(
                  key: const Key('upload-error'),
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: danger.background, borderRadius: BorderRadius.circular(8)),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(tr.notUploaded(_error!), style: TextStyle(color: danger.foreground)),
                  ),
                ),
              if (_uploading) const Padding(padding: EdgeInsets.only(top: 16), child: LinearProgressIndicator()),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _uploading ? null : () => Navigator.pop(context), child: Text(tr.cancel)),
          FilledButton(
            key: const Key('upload-save'),
            onPressed: _uploading ? null : _upload,
            child: Text(
              _uploading
                  ? tr.uploading
                  : _error == null
                  ? tr.upload
                  : tr.tryAgain,
            ),
          ),
        ],
      ),
    );
  }
}

/// What was picked, so a wrong file is noticed before it is on the record.
class _Preview extends StatelessWidget {
  const _Preview({required this.file, required this.mime, required this.thumbnail});
  final PickedFile file;
  final String mime;
  final Future<Uint8List?> thumbnail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final none = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.insert_drive_file_outlined, size: 40),
        const SizedBox(height: 8),
        Text(tr.noPreviewForThisFormatCheck, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Container(
      key: const Key('upload-preview'),
      height: 180,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
      child: mime.startsWith('image/')
          ? Image.memory(
              file.bytes,
              fit: BoxFit.contain,
              cacheWidth: 840,
              semanticLabel: tr.thePickedImage,
              errorBuilder: (_, _, _) => none,
            )
          : FutureBuilder(
              future: thumbnail,
              builder: (context, snap) => switch (snap) {
                AsyncSnapshot(data: final png?) => Image.memory(
                  png,
                  fit: BoxFit.contain,
                  semanticLabel: tr.firstPageOfThePickedPdf,
                ),
                AsyncSnapshot(connectionState: ConnectionState.done) => none,
                _ => const Center(child: CircularProgressIndicator()),
              },
            ),
    );
  }
}

/// Adult teeth as the dentist sees them: the patient's right on the left.
class _ToothGrid extends StatelessWidget {
  const _ToothGrid({required this.picked, required this.onTap});
  final Set<int> picked;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tooth(int fdi) {
      final on = picked.contains(fdi);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            key: ValueKey('tooth-$fdi'),
            onTap: onTap == null ? null : () => onTap!(fdi),
            child: Container(
              height: 44,
              margin: const EdgeInsets.all(1),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? scheme.primary : scheme.surface,
                border: Border.all(color: on ? scheme.primary : scheme.outlineVariant),
                borderRadius: BorderRadius.circular(6),
              ),
              child: FittedBox(
                child: Text('$fdi', style: TextStyle(color: on ? scheme.onPrimary : scheme.onSurface)),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (label, right, left) in [(tr.upper, 1, 2), (tr.lower, 4, 3)])
          // A row of 16 is too small to tap on a phone, so each side has its own.
          for (final (side, quadrant, order) in [
            ('right', right, [8, 7, 6, 5, 4, 3, 2, 1]),
            ('left', left, [1, 2, 3, 4, 5, 6, 7, 8]),
          ]) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 2),
              child: Text('$label $side', style: Theme.of(context).textTheme.labelSmall),
            ),
            Row(children: [for (final n in order) tooth(quadrant * 10 + n)]),
          ],
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr.forMilkTeethTypeTheNumbers, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
