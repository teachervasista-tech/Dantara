import 'package:flutter/material.dart';

import 'strings.dart';

/// The language picker in the top bar: each language named in its own script.
class LanguageMenu extends StatelessWidget {
  const LanguageMenu({super.key, required this.lang, required this.onSelected});
  final Lang lang;
  final ValueChanged<Lang> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<Lang>(
        key: const Key('lang'),
        tooltip: S(lang).language,
        initialValue: lang,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final l in Lang.values) PopupMenuItem(key: ValueKey('lang-${l.name}'), value: l, child: Text(l.label)),
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.translate, size: 20),
              const SizedBox(width: 6),
              Text(lang.label, style: Theme.of(context).textTheme.labelLarge),
              const Icon(Icons.arrow_drop_down),
            ]),
          ),
        ),
      );
}
