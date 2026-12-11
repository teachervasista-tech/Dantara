import 'package:flutter/material.dart';

import '../../data/offline/offline_repository.dart';
import '../../data/repository.dart';
import '../../l10n/l10n.dart';

/// Signs out after a warning: unsent changes on this device would be lost.
Future<void> confirmSignOut(BuildContext context, ClinicRepository? repo, Future<void> Function() signOut) async {
  final pending = repo is OfflineRepository ? await repo.pendingCount() : 0;
  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(tr.signOutQuestion),
      content: Text(pending == 0 ? tr.patientDataSavedOnThisDevice : tr.unsentChangesWillBeLost(pending)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr.staySignedIn)),
        FilledButton(
          key: const Key('confirm-sign-out'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(pending == 0 ? tr.signOut : tr.signOutAndDiscard),
        ),
      ],
    ),
  );
  if (ok == true) await signOut();
}
