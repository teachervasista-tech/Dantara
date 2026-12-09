import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/providers.dart';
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
    if (counted == null || counted.isNegative) return setState(() => _error = 'Enter the cash counted in the drawer');
    final variance = counted - expected.expectedCash;
    if (!variance.isZero && _note.text.trim().isEmpty) {
      return setState(
        () => _error =
            'The count is ${variance.isNegative ? 'short' : 'over'} by ${inr(Money(variance.paise.abs()))}. '
            'Add a note saying why before closing.',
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
      _error = '${e.message}';
    } on StateError catch (e) {
      _error = e.message;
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
        title: const Text('Cash-up'),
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
              closed == null ? 'Collections so far' : 'Closed at ${DateFormat('h:mm a').format(closed.closedAt!)}',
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
                  if (shown.expected.isEmpty) const ListTile(dense: true, title: Text('Nothing received on this day')),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Total'),
                    trailing: Text(inr(shown.total), key: const Key('cash-up-total'), style: text.titleMedium),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${t.payments.length} payments${t.refunds.isEmpty ? '' : ', ${t.refunds.length} refunds'}. '
              'Card, UPI and payment-link totals are checked against the bank and Razorpay settlements; only cash is '
              'counted here.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 24),
            if (closed != null) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cash counted'),
                trailing: Text(inr(closed.countedCash!), style: text.titleMedium),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Difference'),
                trailing: Text(
                  closed.variance!.isZero ? 'None' : inr(closed.variance!),
                  key: const Key('cash-up-variance'),
                  style: text.titleMedium?.copyWith(
                    color: closed.variance!.isZero ? null : Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
              if (closed.note != null) Text('Note: ${closed.note}'),
            ] else ...[
              Text('Expected cash in the drawer: ${inr(computed.expectedCash)}', style: text.titleSmall),
              const SizedBox(height: 8),
              TextField(
                key: const Key('cash-counted'),
                controller: _counted,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Cash counted (₹)', prefixText: '₹ '),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('cash-note'),
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (needed if the count does not match)'),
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
                label: const Text('Close the day'),
              ),
            ],
          ],
        );
      }),
    );
  }
}
