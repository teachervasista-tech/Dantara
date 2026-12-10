import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/offline/offline_repository.dart';
import '../../data/providers.dart';
import '../../l10n/l10n.dart';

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
            content: Text(tr.offlineChangesNotSaved(s.conflicts.length)),
            actions: [
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(tr.notSaved),
                    content: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final c in s.conflicts)
                            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(c)),
                        ],
                      ),
                    ),
                    actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.close))],
                  ),
                ),
                child: Text(tr.details),
              ),
              TextButton(onPressed: repo.dismissConflicts, child: Text(tr.dismiss)),
            ],
          );
        }
        if (!s.offline && s.pending == 0) return const SizedBox.shrink();
        // A browser forgets unsent changes when the tab is closed.
        final waiting = s.pending == 0
            ? ''
            : ' ${tr.changesSentOnReconnect(s.pending)}${kIsWeb ? ' ${tr.keepThisTabOpen}' : ''}';
        return MaterialBanner(
          key: const Key('sync-banner'),
          leading: Icon(s.offline ? Icons.cloud_off_outlined : Icons.cloud_upload_outlined),
          content: Text(s.offline ? tr.offlineShowingSavedCopies(waiting) : tr.sendingSavedChanges(s.pending)),
          actions: [
            TextButton(key: const Key('sync-now'), onPressed: s.syncing ? null : repo.sync, child: Text(tr.tryNow)),
          ],
        );
      },
    );
  }
}
