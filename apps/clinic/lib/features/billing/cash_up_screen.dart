import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';

/// End-of-day close: what each payment method should hold, the cash counted
/// in the drawer, and the difference. A closed day cannot be changed.
class CashUpScreen extends ConsumerStatefulWidget {
  const CashUpScreen({super.key});

  @override
  ConsumerState<CashUpScreen> createState() => _CashUpScreenState();
}

class _CashUpScreenState extends ConsumerState<CashUpScreen> {
  DateTime? _day;
  final _counted = TextEditingController();
  final _note = TextEditingController();
  var _closing = false;
  String? _error;

  @override
  void dispose() {
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _close(DateTime day, CashUp expected) async {
    final counted = parseRupees(_counted.text);
    if (counted == null || counted.isNegative) return setState(() => _error = tr.enterTheCashCountedInThe);
    final variance = counted - expected.expectedCash;
    if (!variance.isZero && _note.text.trim().isEmpty) {
      return setState(
        () => _error = variance.isNegative
            ? tr.cashCountShort(inr(Money(variance.paise.abs())))
            : tr.cashCountOver(inr(Money(variance.paise.abs()))),
      );
    }
    setState(() {
      _closing = true;
      _error = null;
    });
    try {
      await ref.read(repositoryProvider).closeCashUp(day, countedCash: counted, note: _note.text);
      ref.invalidate(dayTakingsProvider(day));
      invalidatePayments(ref, null);
    } on ArgumentError catch (e) {
      _error = trCore('${e.message}');
    } on StateError catch (e) {
      _error = trCore(e.message);
    }
    if (mounted) setState(() => _closing = false);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final day = _day ?? today;
    final takings = ref.watch(dayTakingsProvider(day));
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr.cashUp),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: day,
                firstDate: today.subtract(const Duration(days: 90)),
                lastDate: today,
              );
              if (picked != null) setState(() => _day = picked);
            },
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(DateFormat('EEE d MMM').format(day)),
          ),
        ],
      ),
      body: asyncView(takings, (t) {
        final computed = CashUp.compute(day, payments: t.payments, refunds: t.refunds);
        final closed = t.closed;
        final shown = closed ?? computed;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              closed == null ? tr.collectionsSoFar : tr.closedAt(DateFormat('h:mm a').format(closed.closedAt!)),
              style: text.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final m in PaymentMethod.values)
                    if (shown.expected.containsKey(m))
                      ListTile(
                        dense: true,
                        title: Text(methodLabel(m)),
                        trailing: Text(inr(shown.expected[m]!), key: ValueKey('cash-up-${m.name}')),
                      ),
                  if (shown.expected.isEmpty) ListTile(dense: true, title: Text(tr.nothingReceivedOnThisDay)),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(tr.total),
                    trailing: Text(inr(shown.total), key: const Key('cash-up-total'), style: text.titleMedium),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${t.refunds.isEmpty ? tr.paymentCount(t.payments.length) : tr.paymentAndRefundCount(t.payments.length, t.refunds.length)} '
              '${tr.onlyCashIsCountedHere}',
              style: text.bodySmall,
            ),
            const SizedBox(height: 24),
            if (closed != null) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.cashCounted),
                trailing: Text(inr(closed.countedCash!), style: text.titleMedium),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr.difference),
                trailing: Text(
                  closed.variance!.isZero ? tr.none : inr(closed.variance!),
                  key: const Key('cash-up-variance'),
                  style: text.titleMedium?.copyWith(
                    color: closed.variance!.isZero ? null : Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
              if (closed.note != null) Text(tr.note(closed.note!)),
            ] else ...[
              Text(tr.expectedCashInTheDrawer(inr(computed.expectedCash)), style: text.titleSmall),
              const SizedBox(height: 8),
              TextField(
                key: const Key('cash-counted'),
                controller: _counted,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: tr.cashCountedRupees, prefixText: '₹ '),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('cash-note'),
                controller: _note,
                decoration: InputDecoration(labelText: tr.noteNeededIfTheCountDoes),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('close-day'),
                onPressed: _closing ? null : () => _close(day, computed),
                icon: const Icon(Icons.lock_outline),
                label: Text(tr.closeTheDay),
              ),
            ],
          ],
        );
      }),
    );
  }
}
