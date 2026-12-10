import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// Medical alerts in full: never shortened, never behind a tap. High-severity
/// ones come first, in red.
class MedicalAlerts extends StatelessWidget {
  const MedicalAlerts(this.alerts, {super.key});
  final List<MedicalAlert> alerts;

  @override
  Widget build(BuildContext context) {
    final high = alerts.where((a) => a.severity == 'high').toList();
    final other = alerts.where((a) => a.severity != 'high').toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (high.isNotEmpty) _AlertStrip(alerts: high, tone: StatusTone.danger),
        if (other.isNotEmpty) _AlertStrip(alerts: other, tone: StatusTone.waiting),
      ],
    );
  }
}

class _AlertStrip extends StatelessWidget {
  const _AlertStrip({required this.alerts, required this.tone});
  final List<MedicalAlert> alerts;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final c = DantaraStatusColors.of(context)[tone];
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: c.foreground, semanticLabel: tr.medicalAlert),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                for (final a in alerts)
                  Text(a.description, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: c.foreground)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
