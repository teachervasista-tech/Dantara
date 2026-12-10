import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/consent_texts.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import 'patient_language.dart';

/// Shows whether the patient agreed to messages, and opens their consents.
class PatientConsentButton extends StatelessWidget {
  const PatientConsentButton({super.key, required this.patient});
  final Patient patient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    final agreed = patient.smsConsent || patient.whatsappConsent;
    return Tooltip(
      message: tr.consentSee,
      child: InkWell(
        key: const Key('consents'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => _ConsentsDialog(patientId: patient.id),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(agreed ? Icons.mark_chat_read_outlined : Icons.speaker_notes_off_outlined, size: 16, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(switch (patient) {
                  Patient(smsConsent: true) => tr.agreedToWhatsappSms,
                  Patient(whatsappConsent: true) => tr.agreedToWhatsapp,
                  _ => tr.noConsentToMessages,
                }, style: theme.textTheme.bodySmall),
              ),
              Icon(Icons.arrow_drop_down, size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stays on the record while the patient's main consent is withdrawn.
class ConsentWithdrawnBanner extends StatelessWidget {
  const ConsentWithdrawnBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final c = DantaraStatusColors.of(context)[StatusTone.danger];
    return Container(
      key: const Key('consent-withdrawn'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: c.background, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.block, size: 20, color: c.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr.consentWithdrawnBanner,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(color: c.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

String _date(DateTime d) => DateFormat('d MMM y').format(d);

String _title(String purpose) => switch (purpose) {
  'data_processing' => tr.consentDataTitle,
  'whatsapp_messages' => tr.consentMessagesTitle,
  'treatment_plan' => tr.consentPlanTitle,
  _ => purpose,
};

/// The record that counts now for [purpose]: the active one, else the latest.
ConsentRecord? _current(List<ConsentRecord> all, String purpose) {
  final of = all.where((c) => c.purpose == purpose);
  return of.where((c) => c.isActive).firstOrNull ?? of.firstOrNull;
}

/// The two standing consents, each as easy to take back as to give, and every
/// earlier record.
class _ConsentsDialog extends ConsumerWidget {
  const _ConsentsDialog({required this.patientId});
  final String patientId;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(ClinicRepository repo) action) async {
    try {
      await action(ref.read(repositoryProvider));
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e));
    }
    if (!context.mounted) return;
    ref.invalidate(consentsProvider(patientId));
    ref.invalidate(patientProvider(patientId));
    ref.invalidate(patientSearchProvider);
  }

  Future<void> _withdraw(BuildContext context, WidgetRef ref, String purpose) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr.consentWithdrawQuestion),
        content: Text(purpose == 'data_processing' ? tr.consentWithdrawDataEffect : tr.consentWithdrawMessagesEffect),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr.cancel)),
          FilledButton(
            key: const Key('withdraw-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr.consentWithdraw),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) await _run(context, ref, (repo) => repo.withdrawConsent(patientId, purpose));
  }

  Future<void> _record(BuildContext context, WidgetRef ref, String purpose, String version) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_title(purpose)),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr.consentReadToPatient, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 12),
            Text(ConsentTexts.text(purpose, version), style: Theme.of(ctx).textTheme.bodyLarge),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr.cancel)),
          FilledButton(
            key: const Key('consent-agree'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr.consentPatientAgrees),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await _run(context, ref, (repo) => repo.recordConsent(patientId, purpose, version));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canChange = canManageConsent(ref.watch(meProvider).value?.role);
    final versions = registrationConsentVersions(ref.watch(patientProvider(patientId)).value?.language ?? 'en');
    return AlertDialog(
      title: Text(tr.consent),
      scrollable: true,
      content: SizedBox(
        width: 480,
        child: ref
            .watch(consentsProvider(patientId))
            .when(
              skipLoadingOnRefresh: true,
              loading: () => const Center(heightFactor: 3, child: CircularProgressIndicator()),
              error: (e, _) => Text(friendlyError(e)),
              data: (all) {
                final data = _current(all, 'data_processing');
                final messages = _current(all, 'whatsapp_messages');
                final earlier = all.where((c) => c != data && c != messages);
                final text = Theme.of(context).textTheme;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Standing(
                      purpose: 'data_processing',
                      current: data,
                      onWithdraw: canChange ? () => _withdraw(context, ref, 'data_processing') : null,
                      onRecord: canChange ? () => _record(context, ref, 'data_processing', versions.data) : null,
                    ),
                    const Divider(height: 24),
                    _Standing(
                      purpose: 'whatsapp_messages',
                      current: messages,
                      onWithdraw: canChange ? () => _withdraw(context, ref, 'whatsapp_messages') : null,
                      // Messages need the main consent first.
                      onRecord: canChange && (data?.isActive ?? false)
                          ? () => _record(context, ref, 'whatsapp_messages', versions.messages)
                          : null,
                    ),
                    if (earlier.isNotEmpty) ...[
                      const Divider(height: 24),
                      Text(tr.consentHistory, style: text.titleSmall),
                      for (final c in earlier)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            [
                              _title(c.purpose),
                              tr.consentAgreedOn(_date(c.grantedAt)),
                              if (c.withdrawnAt case final at?) tr.consentWithdrawnOn(_date(at)),
                            ].join(' · '),
                            style: text.bodySmall,
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(tr.close))],
    );
  }
}

/// One standing consent: whether it holds, its wording, and the way to change it.
class _Standing extends StatelessWidget {
  const _Standing({required this.purpose, required this.current, this.onWithdraw, this.onRecord});
  final String purpose;
  final ConsentRecord? current;
  final VoidCallback? onWithdraw;
  final VoidCallback? onRecord;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final active = current?.isActive ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_title(purpose), style: text.titleSmall),
        const SizedBox(height: 8),
        StatusPill(
          label: switch (current) {
            null => tr.consentNotGiven,
            ConsentRecord(:final withdrawnAt?) => tr.consentWithdrawnOn(_date(withdrawnAt)),
            final c => tr.consentAgreedOn(_date(c.grantedAt)),
          },
          tone: active ? StatusTone.success : StatusTone.neutral,
          icon: active ? Icons.check : Icons.block,
        ),
        if (active) ...[
          const SizedBox(height: 8),
          Text(ConsentTexts.texts[(purpose, current!.version)] ?? current!.version, style: text.bodySmall),
        ],
        if (active && onWithdraw != null)
          TextButton(key: ValueKey('withdraw-$purpose'), onPressed: onWithdraw, child: Text(tr.consentWithdraw)),
        if (!active && onRecord != null)
          TextButton(key: ValueKey('record-$purpose'), onPressed: onRecord, child: Text(tr.consentRecord)),
      ],
    );
  }
}
