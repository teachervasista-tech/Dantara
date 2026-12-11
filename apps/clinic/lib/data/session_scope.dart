import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderOrFamily;

import 'providers.dart';
import 'repository.dart';
import 'second_step.dart';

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
  final _refused = _RefusedProviders();
  late final ProviderContainer _container = ProviderContainer(
    observers: [_refused],
    overrides: [
      repositoryProvider.overrideWithValue(widget.repository),
      if (widget.signOut != null) signOutProvider.overrideWithValue(widget.signOut),
      ...widget.overrides,
    ],
  );

  @override
  void initState() {
    super.initState();
    secondStep.done.addListener(_loadRefused);
  }

  /// Loads again whatever failed only because the sign-in was not finished.
  void _loadRefused() {
    final again = {..._refused.providers};
    _refused.providers.clear();
    again.forEach(_container.invalidate);
  }

  @override
  void dispose() {
    secondStep.done.removeListener(_loadRefused);
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(container: _container, child: widget.child);
}

final class _RefusedProviders extends ProviderObserver {
  final providers = <ProviderOrFamily>{};

  @override
  void providerDidFail(ProviderObserverContext context, Object error, StackTrace stackTrace) {
    if (isSecondStepError(error)) providers.add(context.provider);
  }
}
