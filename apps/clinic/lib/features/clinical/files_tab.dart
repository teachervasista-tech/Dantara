import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import 'attachment_viewer.dart';
import 'upload.dart';

final _month = DateFormat('MMMM y');

/// Thumbnail with caption, type, teeth and date.
class AttachmentTile extends StatelessWidget {
  const AttachmentTile({super.key, required this.attachment, this.siblings, this.selected = false, this.onTap});
  final Attachment attachment;

  /// The list this tile is in: next and previous in the viewer follow it.
  final List<Attachment>? siblings;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 3 : 1),
      ),
      child: InkWell(
        key: ValueKey('file-${a.id}'),
        onTap: onTap ?? () => openAttachment(context, a, files: siblings),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(color: scheme.surfaceContainerHighest, child: AttachmentThumbnail(a)),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (a.caption.isNotEmpty)
                    Text(a.caption, style: theme.textTheme.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    attachmentSummary(a),
                    style: theme.textTheme.labelSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// All the patient's photos, X-rays, scans and documents, newest month first.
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

  void _upload() => uploadFlow(context, ref, patientId: widget.patientId);

  void _select(Attachment a) => setState(() {
    if (_selected.contains(a)) {
      _selected.remove(a);
    } else if (a.isImage) {
      if (_selected.length == 2) _selected.removeAt(0);
      _selected.add(a);
    } else {
      showMessage(context, 'Only photos and X-ray images can be compared.');
    }
  });

  @override
  Widget build(BuildContext context) {
    final files = ref.watch(attachmentsProvider(widget.patientId));
    // The database refuses files from other roles, so they are not offered it.
    final canAdd = canAddFiles(ref.watch(meProvider).value?.role);
    final none = files.value?.isEmpty ?? true;
    return Scaffold(
      floatingActionButton: _compare
          ? FloatingActionButton.extended(
              heroTag: 'compare-go',
              onPressed: _selected.length == 2
                  ? () => Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CompareScreen(left: _selected[0], right: _selected[1]),
                      ),
                    )
                  : null,
              icon: const Icon(Icons.compare),
              label: Text('Compare ${_selected.length}/2'),
            )
          : canAdd && !none
          ? FloatingActionButton.extended(
              heroTag: 'upload',
              onPressed: _upload,
              icon: const Icon(Icons.upload_file),
              label: const Text('Upload'),
            )
          : null,
      body: asyncView(
        files,
        (all) => all.isEmpty
            ? EmptyState(
                icon: Icons.perm_media_outlined,
                title: 'No files yet',
                message: 'Photos, X-rays, scans and lab reports for this patient will be here.',
                action: canAdd
                    ? FilledButton.icon(
                        onPressed: _upload,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Upload'),
                      )
                    : null,
              )
            : _list(all),
        onRetry: () => ref.invalidate(attachmentsProvider(widget.patientId)),
      ),
    );
  }

  Widget _list(List<Attachment> all) {
    final list = all
        .where((a) => _kind == null || a.kind == _kind)
        .where((a) => _tooth == null || a.teeth.contains(_tooth))
        .toList();
    final teeth = {for (final a in all) ...a.teeth}.toList()..sort();
    final months = <String, List<Attachment>>{};
    for (final a in list) {
      (months[_month.format(a.createdAt)] ??= []).add(a);
    }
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
                      key: ValueKey('kind-${k.name}'),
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
                if (_compare || all.where((a) => a.isImage).length > 1)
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
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: 'No files match',
              message: 'Choose All or another tooth.',
            ),
          ),
        for (final MapEntry(key: month, value: files) in months.entries) ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(child: SectionHeader(month, count: files.length)),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverGrid.extent(
              maxCrossAxisExtent: 240,
              childAspectRatio: 0.9,
              children: [
                for (final a in files)
                  AttachmentTile(
                    attachment: a,
                    siblings: list,
                    selected: _selected.contains(a),
                    onTap: _compare ? () => _select(a) : null,
                  ),
              ],
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 96)),
      ],
    );
  }
}
