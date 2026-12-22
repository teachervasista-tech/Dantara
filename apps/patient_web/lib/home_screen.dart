import 'package:flutter/material.dart';

import 'language_menu.dart';
import 'link_screen.dart' show AppearanceMenu;
import 'strings.dart';

/// The site's front page, for anyone who opens it without a link, such as a
/// new staff member following the link in their confirmation email: what the
/// site is for, and how patients get their links.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.lang});
  final Lang? lang;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late var _lang = widget.lang ?? Lang.en;
  S get s => S(_lang);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Dantara', style: text.titleMedium),
        actions: [
          AppearanceMenu(s: s),
          LanguageMenu(lang: _lang, onSelected: (l) => setState(() => _lang = l)),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            children: [
              Center(child: Image.asset('assets/logo.png', width: 88, height: 88, semanticLabel: 'Dantara')),
              const SizedBox(height: 20),
              Text(s.homeTitle, key: const Key('home-title'), textAlign: TextAlign.center, style: text.headlineSmall),
              const SizedBox(height: 12),
              Text(s.homeIntro, textAlign: TextAlign.center, style: text.bodyLarge),
              const SizedBox(height: 28),
              _Section(
                icon: Icons.chat_outlined,
                title: s.homeLinkTitle,
                child: Text(s.homeLinkText, style: text.bodyMedium),
              ),
              const SizedBox(height: 32),
              Text(s.homeFooter, textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.child});
  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            ]),
            const SizedBox(height: 8),
            child,
          ]),
        ),
      );
}
