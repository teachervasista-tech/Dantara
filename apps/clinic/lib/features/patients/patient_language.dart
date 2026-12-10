import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/consent_texts.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import '../common/formatting.dart';

/// Full name in English letters, because bills and prescriptions are in
/// English. Other letters get a warning but are not refused.
class PatientNameField extends StatelessWidget {
  const PatientNameField({super.key, required this.fieldKey, required this.controller, this.label = 'Full name'});
  final Key fieldKey;
  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, value, _) {
      final warn = hasIndianScript(value.text);
      return TextFormField(
        key: fieldKey,
        controller: controller,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: label,
          helperText: warn
              ? 'Please use English letters: bills and prescriptions cannot print these.'
              : 'In English letters. This name prints on bills and prescriptions.',
          helperStyle: warn ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
          helperMaxLines: 2,
        ),
        validator: (v) => (v == null || v.trim().length < 2) ? 'Enter the patient\'s name' : null,
      );
    },
  );
}

/// The language the patient reads, asked at registration.
class PatientLanguageField extends StatelessWidget {
  const PatientLanguageField({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    key: const Key('patient-language'),
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(
      labelText: 'Patient\'s language',
      helperText: 'For messages and patient pages. Bills and prescriptions stay in English.',
      helperMaxLines: 2,
    ),
    items: [
      for (final MapEntry(key: code, value: name) in patientLanguages.entries)
        DropdownMenuItem(value: code, child: Text(name)),
    ],
    onChanged: (v) => onChanged(v!),
  );
}

/// Versions of the two registration consents to show someone reading [language].
/// SMS counts on the messaging version, so the two bases are not the same.
({String data, String messages}) registrationConsentVersions(String language) => (
  data: ConsentTexts.versionFor('data_processing', 'v1', language),
  messages: ConsentTexts.versionFor('whatsapp_messages', RegistrationConsent.currentMessagesVersion, language),
);

/// Shows the patient's language and lets staff change it.
class PatientLanguageMenu extends ConsumerWidget {
  const PatientLanguageMenu({super.key, required this.patient});
  final Patient patient;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<String>(
      key: const Key('change-language'),
      tooltip: 'Language for messages and patient pages',
      initialValue: patient.language,
      onSelected: (language) async {
        if (language == patient.language) return;
        try {
          await ref.read(repositoryProvider).setPatientLanguage(patient.id, language);
          ref.invalidate(patientProvider(patient.id));
          ref.invalidate(patientSearchProvider);
        } catch (e) {
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
        }
      },
      itemBuilder: (_) => [
        for (final MapEntry(key: code, value: name) in patientLanguages.entries)
          PopupMenuItem(key: ValueKey('language-$code'), value: code, child: Text(name)),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.translate, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(patientLanguages[patient.language]!, style: Theme.of(context).textTheme.bodySmall),
            Icon(Icons.arrow_drop_down, size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
