import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';
import '../common/page.dart';

enum _Preset { week, month, last30, custom }

final _short = DateFormat('d MMM');
String _pct(double v) => '${(v * 100).toStringAsFixed(v < 0.1 && v > 0 ? 1 : 0)}%';

/// Branch reports for a period: the numbers an owner checks each week.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  var _preset = _Preset.month;
  ReportPeriod? _custom;

  ReportPeriod _period(DateTime today) => switch (_preset) {
    _Preset.week => ReportPeriod.week(today),
    _Preset.month => ReportPeriod.month(today),
    _Preset.last30 => ReportPeriod.lastDays(today, 30),
    _Preset.custom => _custom ?? ReportPeriod.month(today),
  };

  Future<void> _pickCustom(DateTime today) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 3),
      lastDate: DateTime(today.year + 1, 12, 31),
      initialDateRange: _custom == null ? null : DateTimeRange(start: _custom!.from, end: _custom!.to),
    );
    if (range != null) {
      setState(() {
        _custom = ReportPeriod(range.start, range.end);
        _preset = _Preset.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(clockProvider)();
    final period = _period(today);
    final report = ref.watch(reportProvider(period));
    return PageScaffold(
      title: 'Reports',
      actions: [
        IconButton(
          key: const Key('copy-csv'),
          tooltip: 'Copy as CSV (for Excel or your CA)',
          icon: const Icon(Icons.table_view_outlined),
          onPressed: report.value == null
              ? null
              : () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await Clipboard.setData(ClipboardData(text: report.value!.toCsv()));
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Report copied as CSV. Paste it into a spreadsheet.')),
                  );
                },
        ),
        IconButton(
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: () => ref.invalidate(reportProvider(period)),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Filters in one row above the figures.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                for (final (p, label) in [
                  (_Preset.week, 'This week'),
                  (_Preset.month, 'This month'),
                  (_Preset.last30, 'Last 30 days'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: ValueKey('period-${p.name}'),
                      label: Text(label),
                      selected: _preset == p,
                      onSelected: (_) => setState(() => _preset = p),
                    ),
                  ),
                ActionChip(
                  key: const Key('period-custom'),
                  avatar: const Icon(Icons.date_range, size: 18),
                  label: Text(
                    _preset == _Preset.custom
                        ? '${_short.format(period.from)} – ${_short.format(period.to)}'
                        : 'Pick dates',
                  ),
                  onPressed: () => _pickCustom(today),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${DateFormat('d MMM y').format(period.from)} – ${DateFormat('d MMM y').format(period.to)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
          Expanded(
            child: asyncView(
              report,
              (r) => _ReportBody(report: r),
              onRetry: () => ref.invalidate(reportProvider(period)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report});
  final ClinicReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final a = r.appointments;
    final text = Theme.of(context).textTheme;
    Widget section(String title, List<Widget> children, {Key? key}) => Card(
      key: key,
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: text.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
    final maxRevenue = r.revenue.isEmpty ? Money.none : r.revenue.first.amount;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        TileGrid(
          children: [
            // Money first: it is what owners open this screen for.
            StatTile(
              label: 'Collected',
              value: inr(r.collected),
              note: 'net of refunds',
              key: const Key('stat-collected'),
            ),
            StatTile(label: 'Billed', value: inr(r.billed), note: 'in this period', key: const Key('stat-billed')),
            StatTile(
              label: 'Outstanding',
              value: inr(r.outstanding.total),
              note: 'all unpaid bills, any date',
              key: const Key('stat-outstanding'),
            ),
            StatTile(
              label: 'Plan acceptance',
              value: r.plans.decided == 0 ? '—' : _pct(r.plans.rate),
              note: '${r.plans.accepted} of ${r.plans.decided} decided',
              key: const Key('stat-plans'),
            ),
            StatTile(
              label: 'Appointments',
              value: '${a.total}',
              note: '${a.completed} seen · ${a.walkIns} walk-ins',
              key: const Key('stat-appointments'),
            ),
            StatTile(
              label: 'No-show rate',
              value: _pct(a.noShowRate),
              note: '${a.noShows} missed · ${a.cancelled} cancelled',
              key: const Key('stat-noshow'),
            ),
            StatTile(
              label: 'Chair utilisation',
              value: _pct(r.utilisation),
              note: 'booked ÷ open chair time',
              key: const Key('stat-utilisation'),
            ),
            StatTile(
              label: 'Recall conversion',
              value: r.recalls.due == 0 ? '—' : _pct(r.recalls.conversion),
              note: '${r.recalls.booked} of ${r.recalls.due} booked',
              key: const Key('stat-recalls'),
            ),
          ],
        ),
        _Columns([
          section('Revenue by procedure', key: const Key('revenue'), [
            if (r.revenue.isEmpty) const Text('Nothing billed in this period.'),
            for (final l in r.revenue.take(12))
              BarRow(
                label: '${l.name} · ${l.count}',
                value: inr(l.amount),
                fraction: maxRevenue.isZero ? 0 : l.amount.paise / maxRevenue.paise,
              ),
            if (r.revenue.length > 12) Text('and ${r.revenue.length - 12} more in the CSV', style: text.bodySmall),
          ]),
          section('Collected by method', [
            if (r.collectedByMethod.isEmpty) const Text('Nothing received in this period.'),
            for (final m in PaymentMethod.values)
              if (r.collectedByMethod[m] case final amount?)
                BarRow(
                  label: methodLabel(m),
                  value: inr(amount),
                  fraction: r.collected.isZero ? 0 : (amount.paise / r.collected.paise).clamp(0, 1).toDouble(),
                ),
          ]),
          section('Chair utilisation by day', [
            if (r.utilisationByDay.isEmpty) const Text('The clinic was closed all period.'),
            for (final e in r.utilisationByDay.entries)
              BarRow(label: DateFormat('EEE d MMM').format(e.key), value: _pct(e.value), fraction: e.value),
          ]),
          section('Outstanding by age', key: const Key('outstanding'), [
            for (final (bucket, label) in [
              (AgeBucket.upTo30, 'Up to 30 days'),
              (AgeBucket.upTo60, '31–60 days'),
              (AgeBucket.upTo90, '61–90 days'),
              (AgeBucket.over90, 'Over 90 days'),
            ])
              BarRow(
                label: label,
                value: inr(r.outstanding.byAge[bucket]!),
                fraction: r.outstanding.total.isZero
                    ? 0
                    : r.outstanding.byAge[bucket]!.paise / r.outstanding.total.paise,
              ),
            if (r.outstanding.invoices.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Oldest unpaid', style: text.titleSmall),
              for (final b in r.outstanding.invoices.take(5))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${b.invoice.patientName} · ${b.invoice.number}'),
                  subtitle: Text(DateFormat('d MMM y').format(b.invoice.date)),
                  trailing: Text(inr(b.outstanding)),
                ),
            ],
          ]),
          section('Treatment plans', [
            _KeyValue('Presented', '${r.plans.presented} · ${inr(r.plans.presentedValue)}'),
            _KeyValue('Accepted (fully or in part)', '${r.plans.accepted} · ${inr(r.plans.acceptedValue)}'),
            _KeyValue('Declined', '${r.plans.declined}'),
            _KeyValue('Waiting for the patient', '${r.plans.awaiting}'),
          ]),
          section('Recalls due in this period', [
            _KeyValue('Due', '${r.recalls.due}'),
            _KeyValue('Contacted', '${r.recalls.contacted}'),
            _KeyValue('Booked or seen', '${r.recalls.booked}'),
            _KeyValue('Dismissed', '${r.recalls.dismissed}'),
          ]),
        ]),
      ],
    );
  }
}

/// One column of sections on phones and tablets, two where there is room.
class _Columns extends StatelessWidget {
  const _Columns(this.sections);
  final List<Widget> sections;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 840) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: sections);
      Widget column(int n) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, s) in sections.indexed)
              if (i % 2 == n) s,
          ],
        ),
      );
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [column(0), const SizedBox(width: 12), column(1)],
      );
    },
  );
}

/// One horizontal bar: label, a thin bar from zero, and the value in text ink.
class BarRow extends StatelessWidget {
  const BarRow({super.key, required this.label, required this.value, required this.fraction});
  final String label;
  final String value;

  /// 0..1 of the longest bar.
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: '$label: $value',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ],
            ),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (_, c) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: (c.maxWidth * fraction.clamp(0, 1)).clamp(fraction > 0 ? 4.0 : 0.0, c.maxWidth),
                  height: 8,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(value),
      ],
    ),
  );
}
