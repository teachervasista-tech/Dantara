import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

final _date = DateFormat('d MMM');

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

String _message(Object e) => switch (e) {
  ArgumentError(:final message) => '$message',
  StateError(:final message) => message,
  _ => '$e',
};

/// Settings → Staff and roles: who works here, what they may do, and
/// invitations for people who have not signed in yet.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  Future<void> _invite(BuildContext context, WidgetRef ref, String? actorRole) async {
    final invite = await showDialog<StaffInvite>(
      context: context,
      builder: (_) => InviteDialog(actorRole: actorRole),
    );
    if (invite == null) return;
    invalidateClinicSetup(ref);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Invitation ready'),
        content: Text(
          'Ask ${invite.name} to install Dantara or open it in a browser and sign in with '
          '${invite.email}. They join as ${roleLabel(invite.role).toLowerCase()} the first time they sign in. '
          'The invitation lasts until ${_date.format(invite.expiresAt)}.',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    StaffMember member,
    StaffMember me,
    List<StaffMember> all,
  ) async {
    final updated = await showDialog<StaffMember>(
      context: context,
      builder: (_) => StaffDialog(member: member, me: me, everyone: all),
    );
    if (updated == null) return;
    try {
      await ref.read(repositoryProvider).updateStaff(updated);
      invalidateClinicSetup(ref);
    } catch (e) {
      if (context.mounted) _say(context, _message(e));
    }
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref, StaffInvite invite) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel invitation?'),
        content: Text('${invite.email} will no longer be able to join by signing in.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel invitation')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(repositoryProvider).revokeInvite(invite.id);
      invalidateClinicSetup(ref);
    } catch (e) {
      if (context.mounted) _say(context, _message(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).value;
    final canManage = canManageClinic(me?.role);
    final staff = ref.watch(staffProvider);
    final invites = ref.watch(staffInvitesProvider).value ?? const <StaffInvite>[];
    final now = ref.watch(clockProvider)();
    final text = Theme.of(context).textTheme;

    Widget heading(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
      child: Text(title, style: text.titleSmall),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Staff and roles')),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              key: const Key('invite-staff'),
              onPressed: () => _invite(context, ref, me?.role),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Invite'),
            )
          : null,
      body: asyncView(staff, (all) {
        final active = all.where((s) => s.active).toList();
        final off = all.where((s) => !s.active).toList();
        Widget tile(StaffMember s) {
          final isMe = s.id == me?.id;
          return Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              key: ValueKey('staff-${s.id}'),
              leading: CircleAvatar(child: Text(_initials(s.name))),
              title: Text(s.name),
              subtitle: Text(
                [
                  roleLabel(s.role),
                  if (s.registrationNumber != null && s.registrationNumber!.isNotEmpty) 'Reg. ${s.registrationNumber}',
                ].join(' · '),
              ),
              trailing: isMe ? const Chip(label: Text('You')) : (canManage ? const Icon(Icons.edit_outlined) : null),
              onTap: canManage && me != null ? () => _edit(context, ref, s, me, all) : null,
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (!canManage)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Text('Only an owner or a manager can change staff.', style: text.bodySmall),
              ),
            heading('Team (${active.length})'),
            for (final s in active) tile(s),
            if (canManage && invites.isNotEmpty) ...[
              heading('Waiting to join'),
              for (final i in invites)
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    key: ValueKey('invite-${i.email}'),
                    leading: const CircleAvatar(child: Icon(Icons.mail_outline)),
                    title: Text(i.name),
                    subtitle: Text(
                      [
                        i.email,
                        roleLabel(i.role),
                        i.isExpired(now) ? 'expired, invite again' : 'until ${_date.format(i.expiresAt)}',
                      ].join(' · '),
                    ),
                    trailing: IconButton(
                      key: ValueKey('revoke-${i.email}'),
                      tooltip: 'Cancel invitation',
                      icon: const Icon(Icons.close),
                      onPressed: () => _revoke(context, ref, i),
                    ),
                  ),
                ),
            ],
            if (off.isNotEmpty) ...[
              heading('Switched off'),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                child: Text('They cannot sign in. Their notes, bills and history stay.', style: text.bodySmall),
              ),
              for (final s in off) tile(s),
            ],
          ],
        );
      }),
    );
  }
}

String _initials(String name) {
  final parts = name.replaceAll(RegExp(r'^Dr\.?\s+'), '').trim().split(RegExp(r'\s+'));
  return parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
}

Widget _roleField({
  required String value,
  required List<String> roles,
  required ValueChanged<String>? onChanged,
  Key? key,
}) => Builder(
  builder: (context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      DropdownButtonFormField<String>(
        key: key,
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Role'),
        items: [
          for (final r in {...roles, value}) DropdownMenuItem(value: r, child: Text(roleLabel(r))),
        ],
        onChanged: onChanged == null ? null : (v) => onChanged(v!),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(staffRoleDescriptions[value] ?? '', style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  ),
);

class InviteDialog extends ConsumerStatefulWidget {
  const InviteDialog({super.key, required this.actorRole});
  final String? actorRole;
  @override
  ConsumerState<InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends ConsumerState<InviteDialog> {
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _reg = TextEditingController();
  var _role = 'dentist';
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _reg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final invite = await ref
          .read(repositoryProvider)
          .inviteStaff(
            email: _email.text,
            name: _name.text,
            role: _role,
            registrationNumber: _role == 'dentist' || _role == 'owner' ? _reg.text : null,
          );
      if (mounted) Navigator.pop(context, invite);
    } catch (e) {
      setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clinical = _role == 'dentist' || _role == 'owner';
    return AlertDialog(
      title: const Text('Invite to the clinic'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('invite-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email they sign in with'),
              ),
              TextField(
                key: const Key('invite-name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name shown in the app',
                  hintText: 'e.g. Dr. Anu Varghese',
                ),
              ),
              const SizedBox(height: 12),
              _roleField(
                key: const Key('invite-role'),
                value: _role,
                roles: assignableRoles(widget.actorRole),
                onChanged: (r) => setState(() => _role = r),
              ),
              if (clinical)
                TextField(
                  key: const Key('invite-reg'),
                  controller: _reg,
                  decoration: const InputDecoration(
                    labelText: 'Dental Council registration no. (optional)',
                    helperText: 'Printed on prescriptions',
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('send-invite'), onPressed: _busy ? null : _send, child: const Text('Invite')),
      ],
    );
  }
}

/// Edit a staff member. Returns the changed member, checked against the rules.
class StaffDialog extends StatefulWidget {
  const StaffDialog({super.key, required this.member, required this.me, required this.everyone});
  final StaffMember member;
  final StaffMember me;
  final List<StaffMember> everyone;
  @override
  State<StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<StaffDialog> {
  late final _name = TextEditingController(text: widget.member.name);
  late final _reg = TextEditingController(text: widget.member.registrationNumber ?? '');
  late var _role = widget.member.role;
  late var _active = widget.member.active;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _reg.dispose();
    super.dispose();
  }

  void _save() {
    final updated = widget.member.copyWith(
      name: _name.text.trim(),
      role: _role,
      registrationNumber: _reg.text.trim(),
      active: _active,
    );
    final problem = staffChangeProblem(
      current: widget.member,
      updated: updated,
      meId: widget.me.id,
      actorRole: widget.me.role,
      everyone: widget.everyone,
    );
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final isMe = widget.member.id == widget.me.id;
    final ownerLocked = widget.member.role == 'owner' && widget.me.role != 'owner';
    return AlertDialog(
      title: Text(isMe ? 'Your details' : widget.member.name),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const Key('staff-name'),
                controller: _name,
                enabled: !ownerLocked,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 12),
              _roleField(
                key: const Key('staff-role'),
                value: _role,
                roles: assignableRoles(widget.me.role),
                onChanged: isMe || ownerLocked ? null : (r) => setState(() => _role = r),
              ),
              TextField(
                key: const Key('staff-reg'),
                controller: _reg,
                enabled: !ownerLocked,
                decoration: const InputDecoration(labelText: 'Dental Council registration no.'),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                key: const Key('staff-active'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Can sign in'),
                subtitle: Text(_active ? 'Active' : 'Switched off: their records stay'),
                value: _active,
                onChanged: isMe || ownerLocked ? null : (v) => setState(() => _active = v),
              ),
              if (isMe)
                Text(
                  'You cannot change your own role or switch yourself off.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (ownerLocked) Text('Only an owner can change an owner.', style: Theme.of(context).textTheme.bodySmall),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('save-staff'), onPressed: ownerLocked ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
