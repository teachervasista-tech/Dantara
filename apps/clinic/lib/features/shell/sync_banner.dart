import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/offline/offline_repository.dart';
import '../../data/providers.dart';

/// Tells staff when they are working offline, how many changes are waiting
/// to be sent, and which queued changes the server refused.
class SyncBanner extends ConsumerWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listenable = ref.watch(syncStatusProvider);
    if (listenable == null) return const SizedBox.shrink();
    return ValueListenableBuilder<SyncStatus>(
      valueListenable: listenable,
      builder: (context, s, _) {
        final repo = ref.read(repositoryProvider);
        if (repo is! OfflineRepository) return const SizedBox.shrink();
        if (s.conflicts.isNotEmpty) {
          return MaterialBanner(
            key: const Key('sync-conflicts'),
            leading: const Icon(Icons.sync_problem_outlined),
            content: Text(
              s.conflicts.length == 1
                  ? '1 change made offline could not be saved.'
                  : '${s.conflicts.length} changes made offline could not be saved.',
            ),
            actions: [
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Not saved'),
                    content: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final c in s.conflicts)
                            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(c)),
                        ],
                      ),
                    ),
                    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                  ),
                ),
                child: const Text('Details'),
              ),
              TextButton(onPressed: repo.dismissConflicts, child: const Text('Dismiss')),
            ],
          );
        }
        if (!s.offline && s.pending == 0) return const SizedBox.shrink();
        final waiting = switch (s.pending) {
          0 => '',
          1 => ' 1 change will be sent when you reconnect.',
          final n => ' $n changes will be sent when you reconnect.',
        };
        return MaterialBanner(
          key: const Key('sync-banner'),
          leading: Icon(s.offline ? Icons.cloud_off_outlined : Icons.cloud_upload_outlined),
          content: Text(
            s.offline
                ? 'Offline: showing saved copies.$waiting'
                : 'Sending ${s.pending} saved change${s.pending == 1 ? '' : 's'}…',
          ),
          actions: [
            TextButton(
              key: const Key('sync-now'),
              onPressed: s.syncing ? null : repo.sync,
              child: const Text('Try now'),
            ),
          ],
        );
      },
    );
  }
}
