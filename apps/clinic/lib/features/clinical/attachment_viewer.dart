import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/document_preview.dart';
import '../common/formatting.dart';
import '../common/pdf_view.dart';
import '../patients/medical_alerts.dart';
import 'image_tools.dart';

DateFormat get fileDateFormat => DateFormat('d MMM y');

/// What the file is, for which teeth, and when: "IOPA X-ray · 36 · 8 Dec 2026".
String attachmentSummary(Attachment a) =>
    [trCore(a.kind.label), if (a.teeth.isNotEmpty) a.teeth.join(','), fileDateFormat.format(a.createdAt)].join(' · ');

bool isPdf(Attachment a) => a.mimeType == 'application/pdf';

String get _referenceOnly => tr.forReferenceUseYourImagingSoftware;

/// Opens [file]; next and previous move through [files], the list it was
/// opened from.
void openAttachment(BuildContext context, Attachment file, {List<Attachment>? files}) {
  final list = files ?? [file];
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => AttachmentViewer(files: list, initial: list.indexOf(file).clamp(0, list.length - 1)),
    ),
  );
}

/// Photos, X-rays and documents on a dark background, with the patient's name
/// and medical alerts always in view.
class AttachmentViewer extends ConsumerStatefulWidget {
  const AttachmentViewer({super.key, required this.files, this.initial = 0});
  final List<Attachment> files;
  final int initial;

  @override
  ConsumerState<AttachmentViewer> createState() => _AttachmentViewerState();
}

class _AttachmentViewerState extends ConsumerState<AttachmentViewer> {
  late final _pages = PageController(initialPage: widget.initial);
  late var _index = widget.initial;
  final _zooms = <int, ZoomController>{};
  var _look = ImageLook.original;
  var _zoomed = false;

  /// Images this device cannot decode, so the tools make no sense for them.
  final _undecodable = <String>{};

  /// Files already written to the audit log as opened in this viewer.
  final _logged = <String>{};

  void _logOpened(int index) {
    final a = widget.files[index];
    if (_logged.add(a.id)) logUse(ref, AuditAction.view, ('attachments', a.id));
  }

  @override
  void initState() {
    super.initState();
    _logOpened(widget.initial);
  }

  Attachment get _file => widget.files[_index];

  ZoomController _zoom(int index) => _zooms.putIfAbsent(index, () {
    final controller = ZoomController();
    controller.addListener(() {
      if (index == _index) _setZoomed(controller.zoomed);
    });
    return controller;
  });

  void _setZoomed(bool zoomed) {
    if (zoomed != _zoomed && mounted) setState(() => _zoomed = zoomed);
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final z in _zooms.values) {
      z.dispose();
    }
    super.dispose();
  }

  void _go(int index) {
    if (index >= 0 && index < widget.files.length) _pages.jumpToPage(index);
  }

  void _onPage(int index) {
    final left = _index;
    _logOpened(index);
    setState(() {
      _index = index;
      _look = ImageLook.original;
      _zoomed = false;
    });
    _zooms[left]?.reset();
  }

  Widget _body(int index) {
    final a = widget.files[index];
    return asyncView(ref.watch(attachmentBytesProvider(a)), (data) {
      if (isPdf(a)) {
        return PdfPagesView(
          bytes: data,
          onZoomed: (z) {
            if (index == _index) _setZoomed(z);
          },
        );
      }
      if (!a.isImage) return _CannotShow(file: a, bytes: data);
      return ZoomableImage(
        bytes: data,
        look: index == _index ? _look : ImageLook.original,
        controller: _zoom(index),
        label: attachmentSummary(a),
        undecodable: (_) {
          if (!_undecodable.contains(a.id)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) setState(() => _undecodable.add(a.id));
            });
          }
          return _CannotShow(file: a, bytes: data);
        },
      );
    }, onRetry: () => ref.invalidate(attachmentBytesProvider(a)));
  }

  @override
  Widget build(BuildContext context) {
    final a = _file;
    final many = widget.files.length > 1;
    final patient = ref.watch(patientProvider(a.patientId)).value;
    final bytes = ref.watch(attachmentBytesProvider(a)).value;
    final showTools = a.isImage && !_undecodable.contains(a.id);

    return Theme(
      data: DantaraTheme.dark(),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(_index - 1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(_index + 1),
          const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop(),
        },
        child: Focus(
          autofocus: true,
          child: Builder(
            builder: (context) {
              final text = Theme.of(context).textTheme;
              final wide = ScreenSize.of(context) != ScreenSize.compact;
              return Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(
                  title: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(patient?.fullName ?? '', style: text.titleMedium, overflow: TextOverflow.ellipsis),
                      Text(
                        attachmentSummary(a),
                        key: const Key('viewer-summary'),
                        style: text.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  actions: [
                    if (isPdf(a))
                      IconButton(
                        key: const Key('viewer-print'),
                        tooltip: tr.print,
                        onPressed: bytes == null ? null : () => printFile(context, ref, bytes, a.fileName, loggedAs: ('attachments', a.id)),
                        icon: const Icon(Icons.print_outlined),
                      ),
                    IconButton(
                      key: const Key('viewer-download'),
                      tooltip: tr.download,
                      onPressed: bytes == null ? null : () => saveFile(context, ref, bytes, a.fileName, a.mimeType, loggedAs: ('attachments', a.id)),
                      icon: const Icon(Icons.download_outlined),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                body: SafeArea(
                  child: LayoutBuilder(
                    builder: (context, box) => Column(
                      children: [
                        if (patient != null && patient.alerts.isNotEmpty)
                          ConstrainedBox(
                            constraints: BoxConstraints(maxHeight: box.maxHeight / 4),
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                              child: MedicalAlerts(patient.alerts),
                            ),
                          ),
                        Expanded(
                          child: Stack(
                            children: [
                              PageView.builder(
                                controller: _pages,
                                // While zoomed in, a swipe moves the image.
                                physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                                onPageChanged: _onPage,
                                itemCount: widget.files.length,
                                itemBuilder: (_, i) => _body(i),
                              ),
                              if (many) ...[
                                _Arrow(
                                  buttonKey: const Key('viewer-previous'),
                                  alignment: Alignment.centerLeft,
                                  icon: Icons.chevron_left,
                                  tooltip: tr.previous,
                                  onPressed: _index > 0 ? () => _go(_index - 1) : null,
                                ),
                                _Arrow(
                                  buttonKey: const Key('viewer-next'),
                                  alignment: Alignment.centerRight,
                                  icon: Icons.chevron_right,
                                  tooltip: tr.next,
                                  onPressed: _index < widget.files.length - 1 ? () => _go(_index + 1) : null,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (showTools)
                          ImageToolbar(
                            look: _look,
                            onLook: (look) => setState(() => _look = look),
                            onZoom: (f) => _zoom(_index).zoomBy(f),
                            onReset: () {
                              _zoom(_index).reset();
                              setState(() => _look = ImageLook.original);
                            },
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          child: Column(
                            children: [
                              Text(
                                [
                                  if (many) tr.positionOf(_index + 1, widget.files.length),
                                  if (a.caption.isNotEmpty) a.caption,
                                  a.fileName,
                                  if (a.sizeBytes case final size?) fileSize(size),
                                ].join(' · '),
                                key: const Key('viewer-details'),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium,
                              ),
                              if (a.isImage) Text(_referenceOnly, textAlign: TextAlign.center, style: text.bodySmall),
                            ],
                          ),
                        ),
                        if (many && wide && box.maxHeight > 560)
                          _Filmstrip(files: widget.files, current: _index, onTap: _go),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// "820 KB" or "4.2 MB".
String fileSize(int bytes) =>
    bytes < 1024 * 1024 ? '${(bytes / 1024).ceil()} KB' : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.buttonKey,
    required this.alignment,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });
  final Key buttonKey;
  final Alignment alignment;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => onPressed == null
      ? const SizedBox.shrink()
      : Align(
          alignment: alignment,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: IconButton(
              key: buttonKey,
              tooltip: tooltip,
              style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
              onPressed: onPressed,
              icon: Icon(icon, size: 28),
            ),
          ),
        );
}

class _Filmstrip extends StatelessWidget {
  const _Filmstrip({required this.files, required this.current, required this.onTap});
  final List<Attachment> files;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 76,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      itemCount: files.length,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: i == current
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outlineVariant,
              width: i == current ? 3 : 1,
            ),
          ),
          child: InkWell(
            key: ValueKey('film-$i'),
            onTap: () => onTap(i),
            child: Semantics(
              button: true,
              selected: i == current,
              label: attachmentSummary(files[i]),
              child: SizedBox(width: 72, child: AttachmentThumbnail(files[i])),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The file's small picture, or an icon for what it is.
class AttachmentThumbnail extends ConsumerWidget {
  const AttachmentThumbnail(this.file, {super.key});
  final Attachment file;

  static IconData iconFor(Attachment a) => isPdf(a)
      ? Icons.picture_as_pdf_outlined
      : a.isImage
      ? Icons.image_outlined
      : Icons.view_in_ar_outlined;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = Center(child: Icon(iconFor(file), size: 36));
    return switch (ref.watch(attachmentThumbnailProvider(file))) {
      AsyncData(value: final bytes?) => Image.memory(
        bytes,
        fit: BoxFit.cover,
        alignment: isPdf(file) ? Alignment.topCenter : Alignment.center,
        cacheWidth: 480,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => icon,
      ),
      AsyncData() || AsyncError() => icon,
      _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
    };
  }
}

class _CannotShow extends ConsumerWidget {
  const _CannotShow({required this.file, required this.bytes});
  final Attachment file;
  final Uint8List bytes;

  @override
  Widget build(BuildContext context, WidgetRef ref) => EmptyState(
    icon: AttachmentThumbnail.iconFor(file),
    title: tr.thisFileCannotBeShownHere,
    message: file.isImage ? tr.thisDeviceCannotReadTheImage : tr.downloadItAndOpenItIn,
    action: FilledButton.icon(
      key: const Key('cannot-show-download'),
      onPressed: () => saveFile(context, ref, bytes, file.fileName, file.mimeType, loggedAs: ('attachments', file.id)),
      icon: const Icon(Icons.download_outlined),
      label: Text(tr.download),
    ),
  );
}

/// Before/after view: two images side by side (stacked on phones). Zoom,
/// position and adjustments apply to both until they are unlinked.
class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key, required this.left, required this.right});
  final Attachment left;
  final Attachment right;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  late final _ordered = [widget.left, widget.right]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final _before = ZoomController();
  final _after = ZoomController();
  var _look = ImageLook.original;
  var _linked = true;

  @override
  void initState() {
    super.initState();
    for (final a in _ordered) {
      logUse(ref, AuditAction.view, ('attachments', a.id));
    }
  }

  @override
  void dispose() {
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  void _toggleLink() {
    // Unlinking starts from what is on screen; linking follows the first image.
    _after.value = _before.value.clone();
    setState(() => _linked = !_linked);
  }

  Widget _pane(Attachment a, String label, ZoomController controller) => Expanded(
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            '$label · ${trCore(a.kind.label)} · ${fileDateFormat.format(a.createdAt)}',
            textAlign: TextAlign.center,
          ),
        ),
        Expanded(
          child: asyncView(
            ref.watch(attachmentBytesProvider(a)),
            (data) => ZoomableImage(
              bytes: data,
              look: _look,
              controller: controller,
              label: '$label, ${attachmentSummary(a)}',
              undecodable: (_) => _CannotShow(file: a, bytes: data),
            ),
            onRetry: () => ref.invalidate(attachmentBytesProvider(a)),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final before = _pane(_ordered[0], tr.before, _before);
    final after = _pane(_ordered[1], tr.after, _linked ? _before : _after);
    final name = ref.watch(patientProvider(widget.left.patientId)).value?.fullName;
    return Theme(
      data: DantaraTheme.dark(),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(title: Text([tr.compare, ?name].join(' · '))),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: MediaQuery.sizeOf(context).width >= 700
                      ? Row(children: [before, const VerticalDivider(width: 1), after])
                      : Column(children: [before, const Divider(height: 1), after]),
                ),
                ImageToolbar(
                  look: _look,
                  onLook: (look) => setState(() => _look = look),
                  onReset: () {
                    _before.reset();
                    _after.reset();
                    setState(() => _look = ImageLook.original);
                  },
                  onZoom: (f) {
                    _before.zoomBy(f);
                    if (!_linked) _after.zoomBy(f);
                  },
                  trailing: IconButton(
                    key: const Key('compare-link'),
                    tooltip: _linked ? tr.moveEachImageOnItsOwn : tr.moveBothImagesTogether,
                    isSelected: _linked,
                    onPressed: _toggleLink,
                    icon: Icon(_linked ? Icons.link : Icons.link_off),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(_referenceOnly, style: Theme.of(context).textTheme.bodySmall),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
