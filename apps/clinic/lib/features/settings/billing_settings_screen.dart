import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../common/formatting.dart';

/// GSTIN, state and invoice prefix for the branch.
class BillingSettingsScreen extends ConsumerWidget {
  const BillingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Invoice series and GSTIN')),
    body: asyncView(ref.watch(clinicProfileProvider), (p) => _Form(profile: p)),
  );
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.profile});
  final ClinicProfile profile;
  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late final _gstin = TextEditingController(text: widget.profile.gstin ?? '');
  late final _prefix = TextEditingController(text: widget.profile.invoicePrefix);
  late var _state = widget.profile.stateCode;
  String? _error;

  @override
  void dispose() {
    _gstin.dispose();
    _prefix.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = billingSettingsProblem(gstin: _gstin.text, stateCode: _state, invoicePrefix: _prefix.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    try {
      await ref
          .read(repositoryProvider)
          .saveBillingSettings(gstin: _gstin.text, stateCode: _state, invoicePrefix: _prefix.text);
      ref.invalidate(clinicProfileProvider);
      if (!mounted) return;
      setState(() => _error = null);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Billing settings saved')));
    } catch (e) {
      setState(() => _error = e is ArgumentError ? '${e.message}' : '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final prefix = _prefix.text.trim().toUpperCase();
    String? example;
    try {
      example = invoiceNumber(prefix: prefix.isEmpty ? 'X' : prefix, date: ref.watch(clockProvider)(), sequence: 1);
    } on ArgumentError {
      example = null;
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Dental treatment is exempt from GST, so many clinics are not registered. You need a GSTIN only to bill '
          'taxable items such as whitening or products. Confirm each procedure\'s GST setting with your CA.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('gstin'),
          controller: _gstin,
          textCapitalization: TextCapitalization.characters,
          maxLength: 15,
          decoration: const InputDecoration(labelText: 'Clinic GSTIN', helperText: 'Leave empty if not registered'),
          onChanged: (_) => setState(() {}),
        ),
        DropdownButtonFormField<String>(
          key: const Key('state'),
          initialValue: _state,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'State of the clinic'),
          items: [for (final code in gstStates.keys) DropdownMenuItem(value: code, child: Text(stateLabel(code)))],
          onChanged: (v) => setState(() => _state = v ?? _state),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('prefix'),
          controller: _prefix,
          textCapitalization: TextCapitalization.characters,
          maxLength: 4,
          decoration: InputDecoration(
            labelText: 'Invoice prefix',
            helperText: example == null ? '1–4 letters or digits' : 'First invoice this year: $example',
          ),
          onChanged: (_) => setState(() {}),
        ),
        Text(
          'Numbers run in sequence for each financial year (April–March) and are never reused. '
          'Change the prefix only at the start of a financial year.',
          style: text.bodySmall,
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              _error!,
              key: const Key('billing-error'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(key: const Key('save-billing'), onPressed: _save, child: const Text('Save')),
        ),
      ],
    );
  }
}
