import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';

/// Settings → Clinic details: the letterhead of every printed document.
class ClinicDetailsScreen extends ConsumerWidget {
  const ClinicDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(tr.clinicDetails)),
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
  late final _clinic = TextEditingController(text: widget.profile.clinicName);
  late final _branch = TextEditingController(text: widget.profile.branchName);
  late final _address = TextEditingController(text: widget.profile.address);
  late final _phone = TextEditingController(text: widget.profile.phone);
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_clinic, _branch, _address, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(repositoryProvider)
          .saveClinicDetails(
            clinicName: _clinic.text,
            branchName: _branch.text,
            address: _address.text,
            phone: _phone.text,
          );
      ref.invalidate(clinicProfileProvider);
      if (!mounted) return;
      // Show what was stored: an address typed on several lines prints as one.
      _address.text = saved.address;
      showMessage(context, tr.clinicDetailsSaved);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final role = ref.watch(meProvider).value?.role;
    final canManage = canManageClinic(role);
    Widget field(String key, TextEditingController c, String label, {String? help, bool? enabled, int max = 60, TextInputType? type, int? lines = 1}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            key: Key(key),
            controller: c,
            enabled: enabled ?? canManage,
            keyboardType: type,
            textCapitalization: type == TextInputType.phone ? TextCapitalization.none : TextCapitalization.words,
            maxLength: max,
            minLines: lines == 1 ? null : 2,
            maxLines: lines,
            decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 3, counterText: ''),
          ),
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(tr.clinicDetailsIntro, style: text.bodyMedium),
            if (!canManage)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(tr.onlyManagersChangeThese, style: text.bodySmall),
              ),
            const SizedBox(height: 16),
            field(
              'clinic-name',
              _clinic,
              tr.clinicName,
              max: 100,
              enabled: role == 'owner',
              help: canManage && role != 'owner' ? tr.onlyOwnerRenamesClinic : null,
            ),
            field('clinic-branch', _branch, tr.branchOrArea),
            field('clinic-address', _address, tr.clinicAddress, max: 200, type: TextInputType.multiline, lines: 4),
            field('clinic-phone', _phone, tr.clinicPhone, max: 20, type: TextInputType.phone, help: tr.clinicPhoneHelp),
            Text(tr.clinicDetailsOldBills, style: text.bodySmall),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  key: const Key('clinic-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            if (canManage)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(key: const Key('save-clinic'), onPressed: _busy ? null : _save, child: Text(tr.save)),
              ),
          ],
        ),
      ),
    );
  }
}
