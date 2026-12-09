import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../config.dart';
import 'sync_banner.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _Dest('Today', Icons.today_outlined, Icons.today),
  _Dest('Patients', Icons.people_outline, Icons.people),
  _Dest('Schedule', Icons.calendar_month_outlined, Icons.calendar_month),
  _Dest('Billing', Icons.receipt_long_outlined, Icons.receipt_long),
  _Dest('Reports', Icons.insights_outlined, Icons.insights),
  _Dest('Settings', Icons.settings_outlined, Icons.settings),
];

/// Bottom navigation on phones; navigation rail on tablets and the web console.
class AdaptiveShell extends StatelessWidget {
  const AdaptiveShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final size = ScreenSize.of(context);
    final banner = AppConfig.demoMode
        ? MaterialBanner(
            content: const Text('Demo mode: sample data only, nothing is saved.'),
            leading: const Icon(Icons.science_outlined),
            actions: const [SizedBox.shrink()],
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          )
        : null;
    final body = Column(
      children: [
        ?banner,
        const SyncBanner(),
        Expanded(child: shell),
      ],
    );

    if (size == ScreenSize.compact) {
      return Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _go,
          labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
          destinations: [
            for (final d in _destinations)
              NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _go,
            extended: size == ScreenSize.expanded,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Dantara',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ),
            destinations: [
              for (final d in _destinations)
                NavigationRailDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: Text(d.label)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// Screens scheduled for later build weeks.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.items, required this.week});
  final String title;
  final List<String> items;
  final String week;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Planned for $week', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        for (final i in items) ListTile(leading: const Icon(Icons.check_box_outline_blank), title: Text(i)),
      ],
    ),
  );
}
