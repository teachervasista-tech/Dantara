import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'tooth_geometry.dart';

typedef ToothTapCallback = void Function(Tooth tooth, ToothSurface surface);

Color findingColor(ToothFinding f) => switch (f.status) {
      FindingStatus.planned => DantaraColors.planned,
      FindingStatus.completed => DantaraColors.completed,
      FindingStatus.existing => switch (f.condition) {
          ToothCondition.caries || ToothCondition.fracture => DantaraColors.caries,
          ToothCondition.missing || ToothCondition.extractionIndicated => DantaraColors.missing,
          _ => DantaraColors.restoration,
        },
    };

/// Short badge for whole-tooth conditions.
String? badgeFor(ToothCondition c) => switch (c) {
      ToothCondition.crown => 'CRN',
      ToothCondition.rootCanal => 'RCT',
      ToothCondition.implant => 'IMP',
      ToothCondition.bridgePontic => 'PON',
      ToothCondition.mobility => 'MOB',
      ToothCondition.periodontalPocket => 'PD',
      ToothCondition.impacted => 'IMPC',
      ToothCondition.extractionIndicated => 'EXT',
      _ => null,
    };

/// FDI odontogram for adult, primary or mixed dentition.
///
/// Tapping a surface calls [onTap] with the tooth and the surface under the finger.
class Odontogram extends StatelessWidget {
  const Odontogram({
    super.key,
    required this.findings,
    this.dentition = Dentition.adult,
    this.selected = const {},
    this.onTap,
    this.toothSize = 40,
  });

  final List<ToothFinding> findings;
  final Dentition dentition;
  final Set<Tooth> selected;
  final ToothTapCallback? onTap;
  final double toothSize;

  @override
  Widget build(BuildContext context) {
    final byTooth = <Tooth, List<ToothFinding>>{};
    for (final f in findings) {
      byTooth.putIfAbsent(f.tooth, () => []).add(f);
    }

    Widget row(List<Tooth> teeth, {required bool labelAbove}) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < teeth.length; i++) ...[
              if (i == teeth.length ~/ 2) _Midline(height: toothSize + 20),
              ToothCell(
                tooth: teeth[i],
                findings: byTooth[teeth[i]] ?? const [],
                selected: selected.contains(teeth[i]),
                labelAbove: labelAbove,
                size: toothSize,
                onTap: onTap,
              ),
            ],
          ],
        );

    final adult = Tooth.chartRows(Dentition.adult);
    final primary = Tooth.chartRows(Dentition.primary);
    final rows = switch (dentition) {
      Dentition.adult => [row(adult.upper, labelAbove: true), const _ArchGap(), row(adult.lower, labelAbove: false)],
      Dentition.primary => [row(primary.upper, labelAbove: true), const _ArchGap(), row(primary.lower, labelAbove: false)],
      Dentition.mixed => [
          row(adult.upper, labelAbove: true),
          row(primary.upper, labelAbove: true),
          const _ArchGap(),
          row(primary.lower, labelAbove: false),
          row(adult.lower, labelAbove: false),
        ],
    };

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }
}

class _Midline extends StatelessWidget {
  const _Midline({required this.height});
  final double height;
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: Theme.of(context).colorScheme.outlineVariant,
      );
}

class _ArchGap extends StatelessWidget {
  const _ArchGap();
  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        width: 200,
        margin: const EdgeInsets.symmetric(vertical: 8),
        color: Theme.of(context).colorScheme.outlineVariant,
      );
}

class ToothCell extends StatelessWidget {
  const ToothCell({
    super.key,
    required this.tooth,
    required this.findings,
    this.selected = false,
    this.labelAbove = true,
    this.size = 40,
    this.onTap,
  });

  final Tooth tooth;
  final List<ToothFinding> findings;
  final bool selected;
  final bool labelAbove;
  final double size;
  final ToothTapCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final whole = findings.where((f) => !f.condition.surfaceLevel).toList();
    final badge = whole.map((f) => badgeFor(f.condition)).nonNulls.firstOrNull;
    final label = Text('${tooth.fdi}',
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          color: selected ? theme.colorScheme.primary : null,
        ));
    final badgeText = SizedBox(
      height: 12,
      child: badge == null
          ? null
          : Text(badge,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9,
                color: findingColor(whole.firstWhere((f) => badgeFor(f.condition) == badge)),
                fontWeight: FontWeight.w700,
              )),
    );

    final square = GestureDetector(
      key: ValueKey('tooth-${tooth.fdi}'),
      onTapUp: onTap == null ? null : (d) => onTap!(tooth, surfaceAt(tooth, d.localPosition, Size.square(size))),
      child: CustomPaint(
        size: Size.square(size),
        painter: _ToothPainter(tooth: tooth, findings: findings, selected: selected, outline: theme.colorScheme.primary),
      ),
    );

    final summary = findings.isEmpty ? 'healthy' : findings.map((f) => f.label).join(', ');
    return Semantics(
      label: 'Tooth ${tooth.fdi}, ${tooth.name}: $summary',
      button: onTap != null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: labelAbove ? [label, square, badgeText] : [badgeText, square, label],
        ),
      ),
    );
  }
}

class _ToothPainter extends CustomPainter {
  _ToothPainter({required this.tooth, required this.findings, required this.selected, required this.outline});

  final Tooth tooth;
  final List<ToothFinding> findings;
  final bool selected;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = DantaraColors.toothStroke;
    final missing = findings.any((f) => f.condition == ToothCondition.missing && f.status != FindingStatus.planned);

    for (final side in Side.values) {
      final path = sidePath(side, size);
      final surface = surfaceForSide(tooth, side);
      // Later findings paint over earlier ones (completed over planned over existing).
      final hit = findings
          .where((f) => f.condition.surfaceLevel && f.surfaces.contains(surface))
          .toList()
        ..sort((a, b) => a.status.index.compareTo(b.status.index));
      final fill = Paint()
        ..color = hit.isEmpty ? DantaraColors.toothFill : findingColor(hit.last).withValues(alpha: 0.85);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }

    for (final f in findings.where((f) => !f.condition.surfaceLevel)) {
      final c = findingColor(f);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = c;
      switch (f.condition) {
        case ToothCondition.missing:
        case ToothCondition.extractionIndicated:
          canvas.drawLine(Offset.zero, Offset(size.width, size.height), p);
          canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), p);
        case ToothCondition.crown:
          canvas.drawRect(Offset.zero & size, p..strokeWidth = 3);
        case ToothCondition.implant:
          canvas.drawCircle(size.center(Offset.zero), size.width * 0.42, p);
        case ToothCondition.rootCanal:
          final x = size.width / 2;
          canvas.drawLine(Offset(x, size.height * 0.1), Offset(x, size.height * 0.9), p);
        default:
          break;
      }
    }

    if (missing) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: 0.4));
    }
    if (selected) {
      canvas.drawRect(
        (Offset.zero & size).inflate(2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = outline,
      );
    }
  }

  @override
  bool shouldRepaint(_ToothPainter old) =>
      old.findings != findings || old.selected != selected || old.tooth != tooth || old.outline != outline;
}
