import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// Strokes drawn on a [SignaturePad], exported as SVG so the signature stays
/// sharp on the printed plan and is small to store.
class SignatureController extends ChangeNotifier {
  final List<List<Offset>> _strokes = [];
  Size _size = Size.zero;

  List<List<Offset>> get strokes => List.unmodifiable(_strokes);

  /// True until there is a stroke with some length (a tap is not a signature).
  bool get isEmpty => !_strokes.any((s) => s.length > 1);

  void _start(Offset p) {
    _strokes.add([p]);
    notifyListeners();
  }

  void _extend(Offset p) {
    if (_strokes.isEmpty) return;
    _strokes.last.add(p);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  String toSvg() {
    final w = _size.width.round(), h = _size.height.round();
    String f(double v) => v.toStringAsFixed(1);
    final paths = [
      for (final s in _strokes.where((s) => s.length > 1))
        'M${f(s.first.dx)} ${f(s.first.dy)}${s.skip(1).map((p) => 'L${f(p.dx)} ${f(p.dy)}').join()}',
    ];
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h" width="$w" height="$h">'
        '<path d="${paths.join(' ')}" fill="none" stroke="#000" stroke-width="2.5" '
        'stroke-linecap="round" stroke-linejoin="round"/></svg>';
  }
}

/// A box the patient signs with a finger or stylus.
class SignaturePad extends StatelessWidget {
  const SignaturePad({super.key, required this.controller, this.height = 180});
  final SignatureController controller;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        controller._size = Size(constraints.maxWidth, height);
        bool inside(Offset p) => p.dx >= 0 && p.dy >= 0 && p.dx <= constraints.maxWidth && p.dy <= height;
        return RawGestureDetector(
          // Claims the drag at once so the page does not scroll while signing.
          gestures: {
            _ImmediatePanRecognizer: GestureRecognizerFactoryWithHandlers<_ImmediatePanRecognizer>(
              _ImmediatePanRecognizer.new,
              (r) => r
                ..onStart = ((d) => controller._start(d.localPosition))
                ..onUpdate = ((d) {
                  if (inside(d.localPosition)) controller._extend(d.localPosition);
                }),
            ),
          },
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: scheme.outline),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ClipRect(
              child: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => CustomPaint(
                  painter: _SignaturePainter(controller.strokes),
                  child: controller.isEmpty
                      ? Center(
                          child: Text(tr.signHere, style: TextStyle(color: scheme.outline)),
                        )
                      : const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ImmediatePanRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _SignaturePainter extends CustomPainter {
  _SignaturePainter(this.strokes);
  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes.where((s) => s.length > 1)) {
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SignaturePainter old) => true;
}
