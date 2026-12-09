import 'dart:convert';

import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';

/// Who did what, and when: the append-only audit log (owner only).
class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  static const _page = 100;
  final _search = TextEditingController();
  final _entries = <AuditEntry>[];
  String? _table;
  var _loading = false;
  var _more = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _entries.clear();
        _more = true;
      }
    });
    try {
      final page = await ref
          .read(repositoryProvider)
          .auditLog(tableName: _table, before: _entries.isEmpty ? null : _entries.last.at, limit: _page);
      setState(() {
        _entries.addAll(page);
        _more = page.length == _page;
      });
    } on StateError catch (e) {
      setState(() => _error = e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final shown = query.isEmpty ? _entries : _entries.where((e) => e.searchText.contains(query)).toList();
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Audit log')),
      body: _error != null
          ? Center(
              child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!)),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextField(
                          key: const Key('audit-search'),
                          controller: _search,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Search staff, patient or change',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      DropdownButton<String?>(
                        key: const Key('audit-table'),
                        value: _table,
                        hint: const Text('Everything'),
                        items: [
                          const DropdownMenuItem(value: null, child: Text('Everything')),
                          for (final e in auditTableLabels.entries)
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) {
                          _table = v;
                          _load(reset: true);
                        },
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    'Entries cannot be edited or deleted. Opening a patient record is logged too.',
                    style: text.bodySmall,
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    key: const Key('audit-list'),
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                    itemCount: shown.length + 1,
                    itemBuilder: (context, i) {
                      if (i == shown.length) {
                        if (_loading) {
                          return const Center(
                            child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()),
                          );
                        }
                        if (_entries.isEmpty) {
                          return const Padding(padding: EdgeInsets.all(24), child: Text('Nothing recorded yet.'));
                        }
                        return _more
                            ? Center(
                                child: TextButton(onPressed: _load, child: const Text('Load older entries')),
                              )
                            : const SizedBox.shrink();
                      }
                      return _AuditTile(entry: shown[i]);
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _AuditTile extends StatelessWidget {
  const _AuditTile({required this.entry});
  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final details = e.changed.isNotEmpty
        ? const JsonEncoder.withIndent('  ').convert({
            for (final c in e.changed.entries) c.key: {'old': c.value.$1, 'new': c.value.$2},
          })
        : e.row == null
        ? null
        : const JsonEncoder.withIndent('  ').convert(e.row);
    final subtitle = [
      DateFormat('d MMM y, h:mm:ss a').format(e.at),
      e.actorName ?? 'System',
      ?e.patientName,
    ].join(' · ');
    final icon = Icon(switch (e.action) {
      AuditAction.insert => Icons.add_circle_outline,
      AuditAction.update => Icons.edit_outlined,
      AuditAction.delete => Icons.delete_outline,
      AuditAction.view => Icons.visibility_outlined,
    });
    if (details == null) return ListTile(leading: icon, title: Text(e.summary), subtitle: Text(subtitle));
    return ExpansionTile(
      key: ValueKey('audit-${e.id}'),
      leading: icon,
      title: Text(e.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [SelectableText(details, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))],
    );
  }
}
