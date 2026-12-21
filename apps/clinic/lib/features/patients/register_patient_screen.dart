import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/repository.dart';
import '../../data/consent_texts.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import 'patient_language.dart';

/// Indian mobile: 10 digits starting 6–9, optional +91/0 prefix.
String? normalizeIndianMobile(String input) {
  var d = input.replaceAll(RegExp(r'[\s\-()]'), '');
  if (d.startsWith('+91')) d = d.substring(3);
  if (d.startsWith('0') && d.length == 11) d = d.substring(1);
  return RegExp(r'^[6-9][0-9]{9}$').hasMatch(d) ? d : null;
}

class RegisterPatientScreen extends ConsumerStatefulWidget {
  const RegisterPatientScreen({super.key});
  @override
  ConsumerState<RegisterPatientScreen> createState() => _RegisterPatientScreenState();
}

class _RegisterPatientScreenState extends ConsumerState<RegisterPatientScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _age = TextEditingController();
  final _alerts = TextEditingController();
  Gender? _gender;
  var _language = 'en';
  var _dataConsent = false;
  var _whatsappConsent = true;
  var _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _age, _alerts]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (!_dataConsent) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr.thePatientMustConsentToData)));
      return;
    }
    setState(() => _saving = true);
    final consent = registrationConsentVersions(_language);
    try {
      final patient = await ref
          .read(repositoryProvider)
          .registerPatient(
            NewPatient(
              fullName: _name.text,
              phone: normalizeIndianMobile(_phone.text)!,
              gender: _gender,
              ageYears: int.tryParse(_age.text),
              language: _language,
              alerts: [
                for (final a in _alerts.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty))
                  MedicalAlert(kind: 'condition', description: a, severity: 'high'),
              ],
            ),
            RegistrationConsent(
              dataProcessing: _dataConsent,
              whatsapp: _whatsappConsent,
              version: consent.data,
              messagesVersion: consent.messages,
            ),
          );
      ref.invalidate(patientSearchProvider);
      if (mounted) context.go('/patients/${patient.id}');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final consent = registrationConsentVersions(_language);
    return Scaffold(
      appBar: AppBar(title: Text(tr.registerPatient)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                PatientNameField(fieldKey: const Key('name'), controller: _name, label: tr.fullNameRequired),
                gap,
                TextFormField(
                  key: const Key('phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: tr.mobileWhatsapp, prefixText: '+91 '),
                  validator: (v) => normalizeIndianMobile(v ?? '') == null ? tr.enterA10DigitIndianMobile : null,
                ),
                gap,
                Row(
                  children: [
                    SizedBox(
                      width: 120,
                      child: TextFormField(
                        key: const Key('age'),
                        controller: _age,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(labelText: tr.age),
                        validator: (v) {
                          if (v == null || v.isEmpty) return null;
                          final n = int.tryParse(v);
                          return (n == null || n > 120) ? tr.invalid : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      // Chips, not a SegmentedButton: its equal widths split "Female" when text is enlarged.
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (gender, label) in [
                            (Gender.female, tr.female),
                            (Gender.male, tr.male),
                            (Gender.other, tr.otherLabel),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: _gender == gender,
                              onSelected: (on) => setState(() => _gender = on ? gender : null),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                gap,
                TextFormField(
                  controller: _alerts,
                  decoration: InputDecoration(
                    labelText: tr.medicalAlertsAllergies,
                    hintText: tr.eGPenicillinAllergyDiabetesBlood,
                  ),
                ),
                gap,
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
                const SizedBox(height: 24),
                Text(tr.consent, style: Theme.of(context).textTheme.titleMedium),
                CheckboxListTile(
                  key: const Key('consent-data'),
                  value: _dataConsent,
                  onChanged: (v) => setState(() => _dataConsent = v ?? false),
                  title: Text(tr.dataProcessingRequired),
                  subtitle: Text(ConsentTexts.text('data_processing', consent.data)),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                CheckboxListTile(
                  key: const Key('consent-messages'),
                  value: _whatsappConsent,
                  onChanged: (v) => setState(() => _whatsappConsent = v ?? false),
                  title: Text(tr.whatsappOrSmsMessagesOptional),
                  subtitle: Text(ConsentTexts.text('whatsapp_messages', consent.messages)),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('register'),
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.check),
                  label: Text(tr.register),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
