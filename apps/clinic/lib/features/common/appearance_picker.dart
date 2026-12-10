import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// Switches this device between light and dark screens, or follows the device.
class AppearancePicker extends StatelessWidget {
  const AppearancePicker({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appThemeMode,
    builder: (context, mode, _) => SegmentedButton<ThemeMode>(
      key: const Key('app-appearance'),
      showSelectedIcon: false,
      segments: [
        ButtonSegment(value: ThemeMode.system, label: Text(tr.appearanceDevice)),
        ButtonSegment(value: ThemeMode.light, label: Text(tr.appearanceLight)),
        ButtonSegment(value: ThemeMode.dark, label: Text(tr.appearanceDark)),
      ],
      selected: {mode},
      onSelectionChanged: (s) => setThemeMode(s.first),
    ),
  );
}
