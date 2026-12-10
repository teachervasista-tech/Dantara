import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// How an image is being looked at. Only the view changes, never the file.
@immutable
class ImageLook {
  const ImageLook({this.brightness = 0, this.contrast = 0, this.invert = false, this.quarterTurns = 0});

  /// -1 (dark) to 1 (bright).
  final double brightness;

  /// -1 (flat) to 1 (strong).
  final double contrast;
  final bool invert;
  final int quarterTurns;

  static const original = ImageLook();

  ImageLook copyWith({double? brightness, double? contrast, bool? invert, int? quarterTurns}) => ImageLook(
    brightness: brightness ?? this.brightness,
    contrast: contrast ?? this.contrast,
    invert: invert ?? this.invert,
    quarterTurns: (quarterTurns ?? this.quarterTurns) % 4,
  );

  bool get plainColours => brightness == 0 && contrast == 0 && !invert;

  /// Colour matrix for [ColorFilter.matrix]: contrast turns around mid-grey,
  /// then brightness is added, then black and white swap.
  List<double> get matrix {
    var gain = contrast >= 0 ? 1 + 2 * contrast : 1 + 0.8 * contrast;
    var offset = 127.5 * (1 - gain) + 127.5 * brightness;
    if (invert) {
      gain = -gain;
      offset = 255 - offset;
    }
    return [gain, 0, 0, 0, offset, 0, gain, 0, 0, offset, 0, 0, gain, 0, offset, 0, 0, 0, 1, 0];
  }
}

/// Zoom and position of an image that fills its viewport at 100%.
class ZoomController extends TransformationController {
  static const maxScale = 8.0;

  /// Set by [ZoomableImage] when it is laid out.
  Size viewport = Size.zero;

  double get scale => value.getMaxScaleOnAxis();
  bool get zoomed => scale > 1.01;

  /// Zooms by [factor] around [focal] (the middle by default), never showing
  /// past the image's edges.
  void zoomBy(double factor, {Offset? focal}) {
    final from = scale;
    final to = (from * factor).clamp(1.0, maxScale);
    final at = focal ?? viewport.center(Offset.zero);
    final t = value.getTranslation();
    double shift(double now, double f, double extent) =>
        (f - (f - now) * to / from).clamp(extent * (1 - to), 0).toDouble();
    value = Matrix4.identity()
      ..translateByDouble(shift(t.x, at.dx, viewport.width), shift(t.y, at.dy, viewport.height), 0, 1)
      ..scaleByDouble(to, to, to, 1);
  }

  void reset() => value = Matrix4.identity();
}

/// An image with pinch, wheel and double-tap zoom, drawn with [look].
class ZoomableImage extends StatelessWidget {
  const ZoomableImage({
    super.key,
    required this.bytes,
    required this.look,
    required this.controller,
    required this.label,
    required this.undecodable,
  });
  final Uint8List bytes;
  final ImageLook look;
  final ZoomController controller;
  final String label;

  /// Shown when this device cannot read the format (HEIC on many).
  final WidgetBuilder undecodable;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      controller.viewport = box.biggest;
      Offset? tapped;
      Widget image = Image.memory(
        bytes,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        semanticLabel: label,
        errorBuilder: (context, _, _) => undecodable(context),
      );
      if (!look.plainColours) {
        image = ColorFiltered(colorFilter: ColorFilter.matrix(look.matrix), child: image);
      }
      return GestureDetector(
        onDoubleTapDown: (d) => tapped = d.localPosition,
        onDoubleTap: () => controller.zoomed ? controller.reset() : controller.zoomBy(2.5, focal: tapped),
        child: InteractiveViewer(
          transformationController: controller,
          maxScale: ZoomController.maxScale,
          child: SizedBox.fromSize(
            size: box.biggest,
            child: Center(
              child: RotatedBox(quarterTurns: look.quarterTurns, child: image),
            ),
          ),
        ),
      );
    },
  );
}

/// Zoom, brightness, contrast, invert, rotate and reset.
class ImageToolbar extends StatefulWidget {
  const ImageToolbar({
    super.key,
    required this.look,
    required this.onLook,
    required this.onZoom,
    required this.onReset,
    this.trailing,
  });
  final ImageLook look;
  final ValueChanged<ImageLook> onLook;
  final ValueChanged<double> onZoom;

  /// Back to the original look, at 100%.
  final VoidCallback onReset;
  final Widget? trailing;

  @override
  State<ImageToolbar> createState() => _ImageToolbarState();
}

class _ImageToolbarState extends State<ImageToolbar> {
  var _sliders = false;

  Widget _slider(String key, String label, double value, ImageLook Function(double) change) => Row(
    children: [
      SizedBox(width: 96, child: Text(label)),
      Expanded(
        child: Slider(
          key: Key(key),
          value: value,
          min: -1,
          semanticFormatterCallback: (v) => '$label ${(v * 100).round()}',
          onChanged: (v) => widget.onLook(change(v)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_sliders)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  _slider('tool-brightness', tr.brightness, look.brightness, (v) => look.copyWith(brightness: v)),
                  _slider('tool-contrast', tr.contrast, look.contrast, (v) => look.copyWith(contrast: v)),
                ],
              ),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              key: const Key('tool-zoom-out'),
              tooltip: tr.zoomOut,
              onPressed: () => widget.onZoom(1 / 1.5),
              icon: const Icon(Icons.zoom_out),
            ),
            IconButton(
              key: const Key('tool-zoom-in'),
              tooltip: tr.zoomIn,
              onPressed: () => widget.onZoom(1.5),
              icon: const Icon(Icons.zoom_in),
            ),
            IconButton(
              key: const Key('tool-adjust'),
              tooltip: tr.brightnessAndContrast,
              isSelected: _sliders,
              onPressed: () => setState(() => _sliders = !_sliders),
              icon: const Icon(Icons.tune),
            ),
            IconButton(
              key: const Key('tool-invert'),
              tooltip: tr.swapBlackAndWhite,
              isSelected: look.invert,
              onPressed: () => widget.onLook(look.copyWith(invert: !look.invert)),
              icon: const Icon(Icons.invert_colors),
            ),
            IconButton(
              key: const Key('tool-rotate'),
              tooltip: tr.rotate,
              onPressed: () => widget.onLook(look.copyWith(quarterTurns: look.quarterTurns + 1)),
              icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
            ),
            TextButton(key: const Key('tool-reset'), onPressed: widget.onReset, child: Text(tr.reset)),
            ?widget.trailing,
          ],
        ),
      ],
    );
  }
}
