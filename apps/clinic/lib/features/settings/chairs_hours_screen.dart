import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _message(Object e) => switch (e) {
  ArgumentError(:final message) => '$message',
  StateError(:final message) => message,
  _ => '$e',
};

String _time(BuildContext context, int minutes) =>
    TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60).format(context);

/// Settings → Chairs and opening hours.
class ChairsHoursScreen extends ConsumerWidget {
  const ChairsHoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = canManageClinic(ref.watch(meProvider).value?.role);
    return Scaffold(
      appBar: AppBar(title: const Text('Chairs and opening hours')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          if (!canManage)
            Padding(
              padding: const EdgeInsets.all(4),
              child: Text('Only an owner or a manager can change these.', style: Theme.of(context).textTheme.bodySmall),
            ),
          _ChairsSection(canManage: canManage),
          const SizedBox(height: 24),
          _HoursSection(canManage: canManage),
        ],
      ),
    );
  }
}

class _ChairsSection extends ConsumerWidget {
  const _ChairsSection({required this.canManage});
  final bool canManage;

  Future<void> _save(BuildContext context, WidgetRef ref, Chair chair) async {
    try {
      await ref.read(repositoryProvider).saveChair(chair);
      invalidateClinicSetup(ref);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(e))));
    }
  }

  Future<void> _name(BuildContext context, WidgetRef ref, List<Chair> all, [Chair? chair]) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _ChairNameDialog(chair: chair, all: all),
    );
    if (name == null || !context.mounted) return;
    await _save(context, ref, chair == null ? Chair(id: '', name: name) : chair.copyWith(name: name));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return asyncView(ref.watch(allChairsProvider), (all) {
      final active = all.where((c) => c.active).toList();
      final retired = all.where((c) => !c.active).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Chairs', style: text.titleMedium)),
              if (canManage)
                TextButton.icon(
                  key: const Key('add-chair'),
                  onPressed: () => _name(context, ref, all),
                  icon: const Icon(Icons.add),
                  label: const Text('Add chair'),
                ),
            ],
          ),
          Text(
            'Each chair is a column in the schedule. Reports count open time per active chair.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          for (final c in [...active, ...retired])
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                key: ValueKey('chair-${c.name}'),
                leading: Icon(Icons.chair_alt_outlined, color: c.active ? null : Theme.of(context).disabledColor),
                title: Text(c.name),
                subtitle: c.active ? null : const Text('Retired: kept for past appointments'),
                trailing: canManage
                    ? PopupMenuButton<String>(
                        key: ValueKey('chair-menu-${c.name}'),
                        onSelected: (v) => switch (v) {
                          'rename' => _name(context, ref, all, c),
                          'retire' => _save(context, ref, c.copyWith(active: false)),
                          _ => _save(context, ref, c.copyWith(active: true)),
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'rename', child: Text('Rename')),
                          if (c.active && active.length > 1)
                            const PopupMenuItem(value: 'retire', child: Text('Retire')),
                          if (!c.active) const PopupMenuItem(value: 'restore', child: Text('Bring back')),
                        ],
                      )
                    : null,
              ),
            ),
        ],
      );
    });
  }
}

class _ChairNameDialog extends StatefulWidget {
  const _ChairNameDialog({required this.all, this.chair});
  final Chair? chair;
  final List<Chair> all;
  @override
  State<_ChairNameDialog> createState() => _ChairNameDialogState();
}

class _ChairNameDialogState extends State<_ChairNameDialog> {
  late final _name = TextEditingController(text: widget.chair?.name ?? 'Chair ${widget.all.length + 1}');
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _ok() {
    final problem = chairNameProblem(_name.text, widget.all, exceptId: widget.chair?.id);
    if (problem != null) return setState(() => _error = problem);
    Navigator.pop(context, _name.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.chair == null ? 'Add chair' : 'Rename chair'),
    content: TextField(
      key: const Key('chair-name'),
      controller: _name,
      autofocus: true,
      decoration: InputDecoration(labelText: 'Name', errorText: _error),
      onSubmitted: (_) => _ok(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(key: const Key('save-chair'), onPressed: _ok, child: const Text('Save')),
    ],
  );
}

class _HoursSection extends ConsumerStatefulWidget {
  const _HoursSection({required this.canManage});
  final bool canManage;
  @override
  ConsumerState<_HoursSection> createState() => _HoursSectionState();
}

class _HoursSectionState extends ConsumerState<_HoursSection> {
  late ClinicHours _saved = ref.read(hoursProvider);
  late ClinicHours _draft = _saved;
  var _busy = false;

  void _set(ClinicHours h) => setState(() => _draft = h);

  Future<void> _pick(int index, {required bool open}) async {
    final s = _draft.sessions[index];
    final current = open ? s.open : s.close;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60 % 24, minute: current % 60),
    );
    if (picked == null) return;
    final m = picked.hour * 60 + picked.minute;
    final sessions = [..._draft.sessions];
    sessions[index] = open ? (open: m, close: s.close) : (open: s.open, close: m);
    _set(_draft.copyWith(sessions: sessions));
  }

  void _addSession() {
    final last = _draft.sessions.isEmpty ? 9 * 60 : _draft.sessions.map((s) => s.close).reduce((a, b) => a > b ? a : b);
    final open = (last + 60).clamp(0, 23 * 60);
    _set(_draft.copyWith(sessions: [..._draft.sessions, (open: open, close: (open + 120).clamp(0, 24 * 60))]));
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final saved = await ref.read(repositoryProvider).saveHours(_draft);
      invalidateClinicSetup(ref);
      setState(() => _saved = _draft = saved);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Opening hours saved.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_message(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final edit = widget.canManage;
    final problems = _draft.problems();
    final dirty = _draft != _saved;
    final sessions = [for (final (i, s) in _draft.sessions.indexed) (i, s)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Opening hours', style: text.titleMedium),
        Text(
          'Bookings must fit inside a session. Changing hours does not move existing appointments.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 12),
        Text('Open on', style: text.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var d = DateTime.monday; d <= DateTime.sunday; d++)
              FilterChip(
                key: ValueKey('day-$d'),
                label: Text(_weekdays[d - 1]),
                selected: !_draft.closedWeekdays.contains(d),
                onSelected: !edit
                    ? null
                    : (open) => _set(
                        _draft.copyWith(
                          closedWeekdays: open
                              ? ({..._draft.closedWeekdays}..remove(d))
                              : {..._draft.closedWeekdays, d},
                        ),
                      ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Sessions', style: text.labelLarge),
        for (final (i, s) in sessions)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 84,
                  child: Text(switch (i) {
                    0 => 'Morning',
                    1 => 'Evening',
                    _ => 'Session ${i + 1}',
                  }),
                ),
                OutlinedButton(
                  key: ValueKey('session-$i-open'),
                  onPressed: edit ? () => _pick(i, open: true) : null,
                  child: Text(_time(context, s.open)),
                ),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('to')),
                OutlinedButton(
                  key: ValueKey('session-$i-close'),
                  onPressed: edit ? () => _pick(i, open: false) : null,
                  child: Text(_time(context, s.close)),
                ),
                if (edit && _draft.sessions.length > 1)
                  IconButton(
                    key: ValueKey('remove-session-$i'),
                    tooltip: 'Remove session',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => _set(_draft.copyWith(sessions: [..._draft.sessions]..removeAt(i))),
                  ),
              ],
            ),
          ),
        if (edit && _draft.sessions.length < 3)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('add-session'),
              onPressed: _addSession,
              icon: const Icon(Icons.add),
              label: const Text('Add session'),
            ),
          ),
        const SizedBox(height: 16),
        Text('Booking slots', style: text.labelLarge),
        const SizedBox(height: 4),
        SegmentedButton<int>(
          key: const Key('slot-minutes'),
          segments: [for (final m in ClinicHours.slotChoices) ButtonSegment(value: m, label: Text('$m min'))],
          selected: {_draft.slotMinutes},
          onSelectionChanged: edit ? (v) => _set(_draft.copyWith(slotMinutes: v.single)) : null,
        ),
        if (problems.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(problems.join('\n'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (edit)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Row(
              children: [
                FilledButton(
                  key: const Key('save-hours'),
                  onPressed: dirty && problems.isEmpty && !_busy ? _save : null,
                  child: const Text('Save hours'),
                ),
                const SizedBox(width: 8),
                if (dirty) TextButton(onPressed: () => _set(_saved), child: const Text('Undo changes')),
              ],
            ),
          ),
      ],
    );
  }
}
