import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pdf_pages.dart';

/// A PDF on screen: pages one under another, with zoom and the page count.
/// Pages are drawn only when they scroll into view.
class PdfPagesView extends ConsumerStatefulWidget {
  const PdfPagesView({super.key, required this.bytes, this.onZoomed});
  final Uint8List bytes;

  /// Told when the page becomes wider than the window, and when it fits again.
  final ValueChanged<bool>? onZoomed;

  @override
  ConsumerState<PdfPagesView> createState() => _PdfPagesViewState();
}

class _PdfPagesViewState extends ConsumerState<PdfPagesView> {
  static const _gap = 16.0;
  static const _minZoom = 1.0;
  static const _maxZoom = 4.0;

  final _vertical = ScrollController();
  final _horizontal = ScrollController();
  final _fingers = <int, Offset>{};
  PdfPages? _doc;
  var _failed = false;
  var _zoom = 1.0;
  double? _pinchStart;
  var _zoomAtPinch = 1.0;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final doc = await ref.read(openPdfProvider)(widget.bytes);
      if (!mounted) return doc.close();
      setState(() => _doc = doc);
    } catch (e) {
      debugPrint('PDF preview failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _doc?.close();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _setZoom(double zoom) {
    final next = zoom.clamp(_minZoom, _maxZoom);
    if (next == _zoom) return;
    // Stay on the same part of the document.
    final at = _vertical.hasClients ? _vertical.offset / _zoom : 0.0;
    final wasZoomed = _zoom > 1;
    setState(() => _zoom = next);
    if (wasZoomed != next > 1) widget.onZoomed?.call(next > 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_vertical.hasClients) {
        _vertical.jumpTo((at * next).clamp(0, _vertical.position.maxScrollExtent));
      }
    });
  }

  double get _spread {
    final p = _fingers.values.toList();
    return (p[0] - p[1]).distance;
  }

  void _pinch(PointerMoveEvent e) {
    if (!_fingers.containsKey(e.pointer)) return;
    _fingers[e.pointer] = e.position;
    if (_fingers.length == 2 && _pinchStart != null) _setZoom(_zoomAtPinch * _spread / _pinchStart!);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const EmptyState(
        icon: Icons.picture_as_pdf_outlined,
        title: 'This PDF cannot be shown here',
        message: 'It may be damaged or locked with a password. You can still print it or save it.',
      );
    }
    final doc = _doc;
    if (doc == null) return const Center(child: CircularProgressIndicator());
    final scheme = Theme.of(context).colorScheme;
    final count = doc.sizes.length;

    return LayoutBuilder(
      builder: (context, box) {
        final pageWidth = math.min(box.maxWidth - 2 * _gap, 900.0) * _zoom;
        final heights = [for (final s in doc.sizes) s.height / s.width * pageWidth];
        final pixels = (pageWidth / _zoom * MediaQuery.devicePixelRatioOf(context) * 1.6).clamp(900, 2200).round();

        int current() {
          if (!_vertical.hasClients || !_vertical.position.hasViewportDimension) return 1;
          // The page under the middle of the window.
          var y = _vertical.offset + _vertical.position.viewportDimension / 2;
          for (var i = 0; i < count; i++) {
            y -= heights[i] + _gap;
            if (y < 0) return i + 1;
          }
          return count;
        }

        return Column(
          children: [
            Expanded(
              child: Listener(
                onPointerDown: (e) {
                  _fingers[e.pointer] = e.position;
                  if (_fingers.length == 2) {
                    _pinchStart = _spread;
                    _zoomAtPinch = _zoom;
                  }
                },
                onPointerMove: _pinch,
                onPointerUp: (e) => _fingers.remove(e.pointer),
                onPointerCancel: (e) => _fingers.remove(e.pointer),
                child: Scrollbar(
                  controller: _horizontal,
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: math.max(box.maxWidth, pageWidth + 2 * _gap),
                      child: ListView.builder(
                        controller: _vertical,
                        padding: const EdgeInsets.only(top: _gap),
                        itemCount: count,
                        itemBuilder: (_, i) => Center(
                          child: Container(
                            width: pageWidth,
                            height: heights[i],
                            margin: const EdgeInsets.only(bottom: _gap),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: scheme.outlineVariant),
                            ),
                            child: _Page(doc: doc, index: i, count: count, pixels: pixels),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Material(
              color: scheme.surface,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ListenableBuilder(
                    listenable: _vertical,
                    builder: (_, _) => Text(count == 1 ? '1 page' : 'Page ${current()} of $count'),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    key: const Key('pdf-zoom-out'),
                    tooltip: 'Zoom out',
                    onPressed: _zoom > _minZoom ? () => _setZoom(_zoom - .5) : null,
                    icon: const Icon(Icons.zoom_out),
                  ),
                  Text('${(_zoom * 100).round()}%'),
                  IconButton(
                    key: const Key('pdf-zoom-in'),
                    tooltip: 'Zoom in',
                    onPressed: _zoom < _maxZoom ? () => _setZoom(_zoom + .5) : null,
                    icon: const Icon(Icons.zoom_in),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Page extends StatefulWidget {
  const _Page({required this.doc, required this.index, required this.count, required this.pixels});
  final PdfPages doc;
  final int index;
  final int count;
  final int pixels;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final _png = widget.doc.page(widget.index, width: widget.pixels);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _png,
    builder: (context, snap) {
      if (snap.hasError) {
        return const Center(
          child: Text('This page could not be drawn.', style: TextStyle(color: Colors.black87)),
        );
      }
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      return Image.memory(
        snap.data!,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Page ${widget.index + 1} of ${widget.count}',
      );
    },
  );
}
