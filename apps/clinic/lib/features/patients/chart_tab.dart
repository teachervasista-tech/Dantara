import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../clinical/files_tab.dart';
import '../common/formatting.dart';

/// Suggested procedure for a planned condition, by catalogue code.
const _suggestedProcedure = {
  ToothCondition.caries: 'CMP',
  ToothCondition.restoration: 'CMP',
  ToothCondition.rootCanal: 'RCT',
  ToothCondition.crown: 'ZRC',
  ToothCondition.missing: 'IMP',
  ToothCondition.implant: 'IMP',
  ToothCondition.extractionIndicated: 'EXT',
};

class ChartTab extends ConsumerStatefulWidget {
  const ChartTab({super.key, required this.patientId});
  final String patientId;
  @override
  ConsumerState<ChartTab> createState() => _ChartTabState();
}

class _ChartTabState extends ConsumerState<ChartTab> {
  var _dentition = Dentition.adult;
  final _chartScroll = ScrollController();

  @override
  void dispose() {
    _chartScroll.dispose();
    super.dispose();
  }

  Future<void> _onTap(Tooth tooth, ToothSurface surface) async {
    final result = await showModalBottomSheet<_ChartEntry>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FindingSheet(patientId: widget.patientId, tooth: tooth, initialSurface: surface),
    );
    if (result == null) return;
    final repo = ref.read(repositoryProvider);
    await repo.addFinding(widget.patientId, result.finding);
    if (result.procedure case final proc?) {
      await repo.addPlanItem(
        widget.patientId,
        PlanItem(
          id: 'new-${DateTime.now().microsecondsSinceEpoch}',
          procedureCode: proc.code,
          description: proc.name,
          tooth: tooth,
          surfaces: result.finding.surfaces,
          price: proc.price,
          tax: proc.tax,
          chairMinutes: proc.minutes,
          phase: result.phase,
        ),
      );
      ref.invalidate(planItemsProvider(widget.patientId));
    }
    ref.invalidate(findingsProvider(widget.patientId));
  }

  Future<void> _supersede(ToothFinding f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.removeNamed(f.label)),
        content: Text(tr.theFindingIsHiddenFromThe),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr.cancel)),
          FilledButton(
            key: const Key('confirm-supersede'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr.remove),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(repositoryProvider).supersedeFinding(widget.patientId, f);
    ref.invalidate(findingsProvider(widget.patientId));
  }

  @override
  Widget build(BuildContext context) {
    final findings = ref.watch(findingsProvider(widget.patientId));
    return asyncView(
      findings,
      (list) => ListView(
        key: const Key('chart-list'),
        padding: const EdgeInsets.all(16),
        children: [
          Align(
            child: SegmentedButton<Dentition>(
              segments: [
                ButtonSegment(value: Dentition.adult, label: Text(tr.adult)),
                ButtonSegment(value: Dentition.mixed, label: Text(tr.mixed)),
                ButtonSegment(value: Dentition.primary, label: Text(tr.primary)),
              ],
              selected: {_dentition},
              onSelectionChanged: (s) => setState(() => _dentition = s.first),
            ),
          ),
          const SizedBox(height: 16),
          if (ScreenSize.of(context) == ScreenSize.compact) ...[
            // Shrunk to fit a phone, a tooth is 20 px wide: too small to tap
            // the right surface. Full size and swipe instead.
            Scrollbar(
              controller: _chartScroll,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _chartScroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 12),
                child: Odontogram(findings: list, dentition: _dentition, onTap: _onTap, toothSize: 44),
              ),
            ),
            Text(tr.swipeTheChartToSeeAll, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          ] else
            Odontogram(findings: list, dentition: _dentition, onTap: _onTap, toothSize: 44),
          const SizedBox(height: 12),
          const _Legend(),
          const Divider(height: 32),
          Text(tr.findings, style: Theme.of(context).textTheme.titleMedium),
          if (list.isEmpty) Padding(padding: EdgeInsets.all(8), child: Text(tr.tapAToothSurfaceToChart)),
          for (final f in list.reversed)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 6, backgroundColor: findingColor(f)),
              title: Text(_findingLabel(f)),
              subtitle: Text('${f.tooth.name} · ${_statusWord(f.status)}'),
              trailing: f.id == null
                  ? null
                  : IconButton(
                      key: ValueKey('supersede-${f.id}'),
                      tooltip: tr.removeChartedInError,
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () => _supersede(f),
                    ),
            ),
        ],
      ),
    );
  }
}

String _statusWord(FindingStatus s) => switch (s) {
  FindingStatus.existing => tr.findingFound,
  FindingStatus.planned => tr.treatmentPlanned,
  FindingStatus.completed => tr.findingDone,
};

/// "36 MO Caries": the tooth and surfaces, with the condition in the app's language.
String _findingLabel(ToothFinding f) => f.label.replaceFirst(f.condition.label, trCore(f.condition.label));

class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 16,
    runSpacing: 4,
    children: [
      for (final (label, color) in [
        (tr.caries, DantaraColors.caries),
        (tr.existingWork, DantaraColors.restoration),
        (tr.planned, DantaraColors.planned),
        (tr.completed, DantaraColors.completed),
        (tr.missing, DantaraColors.missing),
      ])
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 5, backgroundColor: color),
            const SizedBox(width: 4),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
    ],
  );
}

class _ChartEntry {
  const _ChartEntry(this.finding, this.procedure, this.phase);
  final ToothFinding finding;
  final Procedure? procedure;
  final int phase;
}

class _FindingSheet extends ConsumerStatefulWidget {
  const _FindingSheet({required this.patientId, required this.tooth, required this.initialSurface});
  final String patientId;
  final Tooth tooth;
  final ToothSurface initialSurface;
  @override
  ConsumerState<_FindingSheet> createState() => _FindingSheetState();
}

class _FindingSheetState extends ConsumerState<_FindingSheet> {
  late Set<ToothSurface> _surfaces = {widget.initialSurface};
  var _condition = ToothCondition.caries;
  var _status = FindingStatus.existing;
  var _addToPlan = true;
  var _phase = 1;
  Procedure? _procedure;

  void _suggest(List<Procedure> catalogue) {
    final code = _suggestedProcedure[_condition];
    _procedure = catalogue.where((p) => p.code == code).firstOrNull ?? _procedure;
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = ref.watch(proceduresProvider).value ?? const <Procedure>[];
    final toothProcedures = catalogue.where((p) => p.toothLevel).toList();
    _procedure ??= toothProcedures.where((p) => p.code == _suggestedProcedure[_condition]).firstOrNull;
    final t = widget.tooth;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${t.fdi} · ${t.name}', style: text.titleLarge),
            _ToothFiles(patientId: widget.patientId, tooth: t),
            const SizedBox(height: 16),
            Text(tr.condition, style: text.labelLarge),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in ToothCondition.values)
                  ChoiceChip(
                    label: Text(trCore(c.label)),
                    selected: _condition == c,
                    onSelected: (_) => setState(() {
                      _condition = c;
                      _suggest(toothProcedures);
                    }),
                  ),
              ],
            ),
            if (_condition.surfaceLevel) ...[
              const SizedBox(height: 16),
              Text(tr.surfaces, style: text.labelLarge),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in ToothSurface.values)
                    FilterChip(
                      label: Text(s == ToothSurface.occlusal ? t.surfaceOcclusalLabel : s.code),
                      tooltip: s.name,
                      selected: _surfaces.contains(s),
                      onSelected: (on) =>
                          setState(() => _surfaces = on ? {..._surfaces, s} : ({..._surfaces}..remove(s))),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            // Chips, not a SegmentedButton: its equal widths split long words on a phone.
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (status, label) in [
                  (FindingStatus.existing, tr.found),
                  (FindingStatus.planned, tr.planTreatment),
                  (FindingStatus.completed, tr.doneToday),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _status == status,
                    onSelected: (_) => setState(() => _status = status),
                  ),
              ],
            ),
            if (_status == FindingStatus.planned) ...[
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.addToTreatmentPlan),
                value: _addToPlan,
                onChanged: (v) => setState(() => _addToPlan = v),
              ),
              if (_addToPlan)
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<Procedure>(
                        initialValue: _procedure,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: tr.procedure),
                        items: [
                          for (final p in toothProcedures)
                            DropdownMenuItem(
                              value: p,
                              child: Text('${p.name} · ${inr(p.price)}', overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (p) => setState(() => _procedure = p),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 140,
                      child: DropdownButtonFormField<int>(
                        initialValue: _phase,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: tr.visit),
                        items: [
                          for (var i = 1; i <= 6; i++) DropdownMenuItem(value: i, child: Text(tr.visitNumber(i))),
                        ],
                        onChanged: (v) => setState(() => _phase = v ?? 1),
                      ),
                    ),
                  ],
                ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('save-finding'),
                onPressed: _condition.surfaceLevel && _surfaces.isEmpty
                    ? null
                    : () => Navigator.pop(
                        context,
                        _ChartEntry(
                          ToothFinding(
                            tooth: t,
                            condition: _condition,
                            surfaces: _condition.surfaceLevel ? _surfaces : const {},
                            status: _status,
                          ),
                          _status == FindingStatus.planned && _addToPlan ? _procedure : null,
                          _phase,
                        ),
                      ),
                child: Text(tr.save),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tooth's X-rays and photos, newest first, so they can be checked while
/// charting. Nothing is shown when there are none.
class _ToothFiles extends ConsumerWidget {
  const _ToothFiles({required this.patientId, required this.tooth});
  final String patientId;
  final Tooth tooth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = [
      for (final a in ref.watch(attachmentsProvider(patientId)).value ?? const <Attachment>[])
        if (a.teeth.contains(tooth)) a,
    ];
    if (files.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(tr.xRaysAndPhotos, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        SizedBox(
          key: const Key('tooth-files'),
          // Room for the two-line label at larger text sizes.
          height: 96 + MediaQuery.textScalerOf(context).scale(64),
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final a in files)
                SizedBox(
                  width: 168,
                  child: AttachmentTile(attachment: a, siblings: files),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
