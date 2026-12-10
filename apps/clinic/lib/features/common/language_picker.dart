import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';

/// Switches the staff app's language on this device. Each language is named in
/// its own letters, so it can be found from either side.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appLanguage,
    builder: (context, language, _) => SegmentedButton<AppLanguage>(
      key: const Key('app-language'),
      showSelectedIcon: false,
      segments: [for (final l in AppLanguage.values) ButtonSegment(value: l, label: Text(l.label))],
      selected: {language},
      onSelectionChanged: (s) => setAppLanguage(s.first),
    ),
  );
}
