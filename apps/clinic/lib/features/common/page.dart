import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';

/// The main thing to do on a screen.
class PageAction {
  const PageAction({required this.label, required this.icon, required this.onPressed, this.key});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final Key? key;
}

/// A top-level screen. The main action sits in the header on tablets and
/// desktops, and within thumb reach as a floating button on phones.
class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.primary,
    this.bottom,
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final PageAction? primary;
  final PreferredSizeWidget? bottom;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final compact = ScreenSize.of(context) == ScreenSize.compact;
    final p = primary;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            if (subtitle != null) Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          ...actions,
          if (p != null && !compact)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: FilledButton.icon(key: p.key, onPressed: p.onPressed, icon: Icon(p.icon), label: Text(p.label)),
            ),
          const SizedBox(width: 12),
        ],
        bottom: bottom,
      ),
      floatingActionButton: p == null || !compact
          ? null
          : FloatingActionButton.extended(
              key: p.key,
              heroTag: 'primary-$title',
              onPressed: p.onPressed,
              icon: Icon(p.icon),
              label: Text(p.label),
            ),
      body: body,
    );
  }
}
