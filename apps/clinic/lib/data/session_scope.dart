import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'providers.dart';
import 'repository.dart';

/// Gives one signed-in session its own root provider container, with the
/// session's repository set at the root, just as demo mode sets it in main().
///
/// Overriding [repositoryProvider] in a nested ProviderScope is not enough:
/// providers that read it (todayAppointmentsProvider, syncStatusProvider, ...)
/// are not declared as scoped, so they would still be created in the outer
/// container, where the repository is unset ("repositoryProvider not set").
///
/// Give it a new key for a new session: the old container, and every cached
/// patient and appointment in it, is thrown away with the old widget.
class SessionScope extends StatefulWidget {
  const SessionScope({
    super.key,
    required this.repository,
    this.signOut,
    this.overrides = const [],
    required this.child,
  });

  final ClinicRepository repository;
  final Future<void> Function()? signOut;

  /// Extra overrides, for tests.
  final List<Override> overrides;
  final Widget child;

  @override
  State<SessionScope> createState() => _SessionScopeState();
}

class _SessionScopeState extends State<SessionScope> {
  late final ProviderContainer _container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(widget.repository),
      if (widget.signOut != null) signOutProvider.overrideWithValue(widget.signOut),
      ...widget.overrides,
    ],
  );

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(container: _container, child: widget.child);
}
