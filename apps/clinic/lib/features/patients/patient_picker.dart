import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/consent_texts.dart';
import '../../data/providers.dart';
import '../../data/repository.dart';
import 'patient_language.dart';
import 'register_patient_screen.dart' show normalizeIndianMobile;

/// Search-as-you-type patient picker with a quick "new patient" option for the front desk.
class PatientPicker extends ConsumerStatefulWidget {
  const PatientPicker({super.key, required this.onSelected});
  final ValueChanged<Patient> onSelected;
  @override
  ConsumerState<PatientPicker> createState() => _PatientPickerState();
}

class _PatientPickerState extends ConsumerState<PatientPicker> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final results = _query.trim().isEmpty ? null : ref.watch(patientSearchProvider(_query));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('picker-search'),
                autofocus: true,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name or mobile'),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              key: const Key('picker-new'),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('New'),
              onPressed: () async {
                final p = await showDialog<Patient>(
                  context: context,
                  builder: (_) => QuickRegisterDialog(initialName: _query),
                );
                if (p != null) widget.onSelected(p);
              },
            ),
          ],
        ),
        if (results != null)
          ...switch (results) {
            AsyncData(:final value) when value.isEmpty => [
              const Padding(padding: EdgeInsets.all(12), child: Text('No match. Use "New" to register.')),
            ],
            AsyncData(:final value) => [
              for (final p in value.take(6))
                ListTile(
                  dense: true,
                  title: Text(p.fullName),
                  subtitle: Text('${p.code} · ${p.phone}'),
                  onTap: () => widget.onSelected(p),
                ),
            ],
            _ => [const LinearProgressIndicator()],
          },
      ],
    );
  }
}

/// Minimal registration for walk-ins and phone bookings: name, mobile, consent.
class QuickRegisterDialog extends ConsumerStatefulWidget {
  const QuickRegisterDialog({super.key, this.initialName = ''});
  final String initialName;
  @override
  ConsumerState<QuickRegisterDialog> createState() => _QuickRegisterDialogState();
}

class _QuickRegisterDialogState extends ConsumerState<QuickRegisterDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: RegExp(r'\d').hasMatch(widget.initialName) ? '' : widget.initialName);
  late final _phone = TextEditingController(
    text: RegExp(r'^[\d\s+]+$').hasMatch(widget.initialName) ? widget.initialName : '',
  );
  var _language = 'en';
  var _dataConsent = false;
  var _whatsapp = true;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New patient'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PatientNameField(fieldKey: const Key('quick-name'), controller: _name),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('quick-phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile', prefixText: '+91 '),
                validator: (v) => normalizeIndianMobile(v!) == null ? '10-digit mobile' : null,
              ),
              const SizedBox(height: 12),
              PatientLanguageField(
                value: _language,
                onChanged: (language) => setState(() {
                  // A tick counts only for the wording that was on screen.
                  if (registrationConsentVersions(language) != registrationConsentVersions(_language)) {
                    _dataConsent = false;
                  }
                  _language = language;
                }),
              ),
              CheckboxListTile(
                key: const Key('quick-consent'),
                contentPadding: EdgeInsets.zero,
                value: _dataConsent,
                onChanged: (v) => setState(() => _dataConsent = v!),
                title: const Text('Patient consents to data processing'),
                subtitle: Text(
                  ConsentTexts.text('data_processing', registrationConsentVersions(_language).data),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _whatsapp,
                onChanged: (v) => setState(() => _whatsapp = v!),
                title: const Text('WhatsApp or SMS messages'),
                subtitle: Text(
                  ConsentTexts.text('whatsapp_messages', registrationConsentVersions(_language).messages),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(
        key: const Key('quick-save'),
        onPressed: _busy || !_dataConsent
            ? null
            : () async {
                if (!_form.currentState!.validate()) return;
                setState(() => _busy = true);
                final consent = registrationConsentVersions(_language);
                try {
                  final p = await ref
                      .read(repositoryProvider)
                      .registerPatient(
                        NewPatient(
                          fullName: _name.text,
                          phone: normalizeIndianMobile(_phone.text)!,
                          language: _language,
                        ),
                        RegistrationConsent(
                          dataProcessing: _dataConsent,
                          whatsapp: _whatsapp,
                          version: consent.data,
                          messagesVersion: consent.messages,
                        ),
                      );
                  ref.invalidate(patientSearchProvider);
                  if (context.mounted) Navigator.pop(context, p);
                } finally {
                  if (mounted) setState(() => _busy = false);
                }
              },
        child: const Text('Register'),
      ),
    ],
  );
}
