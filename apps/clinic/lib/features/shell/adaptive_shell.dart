import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config.dart';
import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../auth/sign_out.dart';
import '../patients/patient_picker.dart';
import '../patients/patient_screen.dart';
import 'sync_banner.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// In the order of a visit: arrive, see the dentist, pay. Same order as the
/// branches in the router.
List<_Dest> get _destinations => [
  _Dest(tr.today, Icons.today_outlined, Icons.today),
  _Dest(tr.schedule, Icons.calendar_month_outlined, Icons.calendar_month),
  _Dest(tr.patients, Icons.people_outline, Icons.people),
  _Dest(tr.billing, Icons.receipt_long_outlined, Icons.receipt_long),
  _Dest(tr.reports, Icons.insights_outlined, Icons.insights),
  _Dest(tr.settings, Icons.settings_outlined, Icons.settings),
];

/// How many destinations a phone shows before "More".
const _phoneTabs = 4;

/// Search for a patient from anywhere and open their record.
Future<void> showFindPatient(BuildContext context) async {
  final patient = await showDialog<Patient>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr.findPatient),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(child: PatientPicker(onSelected: (p) => Navigator.pop(ctx, p))),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr.close))],
    ),
  );
  if (patient != null && context.mounted) openPatient(context, patient.id);
}

/// Bottom navigation on phones; navigation rail on tablets and the web console.
class AdaptiveShell extends ConsumerStatefulWidget {
  const AdaptiveShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AdaptiveShell> createState() => _AdaptiveShellState();
}

/// What "More" returns for sign-out, after the destinations' indexes.
const _signOutChoice = -1;

class _AdaptiveShellState extends ConsumerState<AdaptiveShell> {
  StatefulNavigationShell get shell => widget.shell;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  /// Ctrl+K (or ⌘K) finds a patient, unless a dialog or sheet is already open.
  bool _onKey(KeyEvent e) {
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyK) return false;
    if (!keys.isControlPressed && !keys.isMetaPressed) return false;
    if (Navigator.of(context, rootNavigator: true).canPop()) return true;
    showFindPatient(context);
    return true;
  }

  void _go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  Future<void> _more() async {
    final signOut = ref.read(signOutProvider);
    final me = ref.read(meProvider).value;
    final i = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = _phoneTabs; i < _destinations.length; i++)
              ListTile(
                key: ValueKey('more-${_destinations[i].label}'),
                leading: Icon(_destinations[i].icon),
                title: Text(_destinations[i].label),
                selected: shell.currentIndex == i,
                onTap: () => Navigator.pop(ctx, i),
              ),
            if (signOut != null) ...[
              const Divider(),
              ListTile(
                key: const Key('sign-out'),
                leading: const Icon(Icons.logout),
                title: Text(tr.signOut),
                subtitle: me == null ? null : Text('${me.name}, ${trRole(me.role)}'),
                onTap: () => Navigator.pop(ctx, _signOutChoice),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (i == null || !mounted) return;
    if (i == _signOutChoice) {
      _signOut(context, ref, signOut!);
    } else {
      _go(i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = ScreenSize.of(context);
    final body = Column(
      children: [
        if (AppConfig.demoMode) const _DemoNotice(),
        const SyncBanner(),
        Expanded(child: shell),
      ],
    );

    if (size == ScreenSize.compact) {
      return Scaffold(
        body: body,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
          ),
          child: NavigationBar(
            height: 68,
            selectedIndex: shell.currentIndex < _phoneTabs ? shell.currentIndex : _phoneTabs,
            onDestinationSelected: (i) => i == _phoneTabs ? _more() : _go(i),
            destinations: [
              for (final d in _destinations.take(_phoneTabs))
                NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
              NavigationDestination(icon: Icon(Icons.menu), label: tr.more),
            ],
          ),
        ),
      );
    }
    final extended = size == ScreenSize.expanded;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: _go,
            extended: extended,
            minExtendedWidth: _railWidth,
            labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
            leading: _RailHeader(extended: extended),
            trailingAtBottom: true,
            trailing: _SignedInAs(extended: extended),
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

const _railWidth = 240.0;

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    final c = DantaraStatusColors.of(context)[StatusTone.waiting];
    return Container(
      width: double.infinity,
      color: c.background,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Text(
            tr.demoModeSampleDataOnlyNothing,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.foreground),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

/// Logo and patient search above the destinations.
class _RailHeader extends StatelessWidget {
  const _RailHeader({required this.extended});
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final logo = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.asset('assets/logo.png', width: 36, height: 36, semanticLabel: 'Dantara'),
    );
    if (!extended) {
      return Column(
        children: [
          const SizedBox(height: 4),
          logo,
          const SizedBox(height: 12),
          IconButton.outlined(
            key: const Key('find-patient'),
            tooltip: tr.findPatient,
            onPressed: () => showFindPatient(context),
            icon: const Icon(Icons.search),
          ),
          const SizedBox(height: 8),
        ],
      );
    }
    return SizedBox(
      width: _railWidth,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                logo,
                const SizedBox(width: 12),
                Expanded(child: Text('Dantara', style: theme.textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              key: const Key('find-patient'),
              onPressed: () => showFindPatient(context),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                foregroundColor: theme.colorScheme.onSurfaceVariant,
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr.findPatient, overflow: TextOverflow.ellipsis)),
                  Text(
                    'Ctrl K',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks first, warning about changes not yet sent, then signs out.
void _signOut(BuildContext context, WidgetRef ref, Future<void> Function() signOut) =>
    confirmSignOut(context, ref.read(repositoryProvider), signOut);

/// Who is signed in, so staff sharing a front-desk computer can check, with a
/// menu to sign out.
class _SignedInAs extends ConsumerWidget {
  const _SignedInAs({required this.extended});
  final bool extended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    if (me == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final role = trRole(me.role);
    final avatar = PersonAvatar(me.name);
    final who = extended
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(me.name, style: text.titleSmall, overflow: TextOverflow.ellipsis),
                      Text(role, style: text.bodySmall),
                    ],
                  ),
                ),
                const Icon(Icons.unfold_more, size: 20),
              ],
            ),
          )
        : Padding(padding: const EdgeInsets.all(8), child: avatar);
    final signOut = ref.watch(signOutProvider);
    final Widget child = signOut == null
        ? Tooltip(message: '${me.name}, $role', child: who)
        : PopupMenuButton<void>(
            key: const Key('account-menu'),
            tooltip: '${me.name}, $role',
            position: PopupMenuPosition.over,
            itemBuilder: (_) => [
              if (!extended) ...[
                PopupMenuItem<void>(
                  enabled: false,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: avatar,
                    title: Text(me.name, overflow: TextOverflow.ellipsis),
                    subtitle: Text(role),
                  ),
                ),
                const PopupMenuDivider(),
              ],
              PopupMenuItem<void>(
                key: const Key('sign-out'),
                onTap: () => _signOut(context, ref, signOut),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout),
                  title: Text(tr.signOut),
                ),
              ),
            ],
            child: who,
          );
    return extended
        ? SizedBox(width: _railWidth, child: child)
        : Padding(padding: const EdgeInsets.only(bottom: 8), child: child);
  }
}
