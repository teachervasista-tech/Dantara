import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Versioned consent wording. The stored hash proves which text the patient agreed to.
abstract final class ConsentTexts {
  static const texts = {
    ('data_processing', 'v1'):
        'I agree that this clinic may collect and use my personal and health information to provide dental care, '
        'keep clinical records, and bill me. I can ask to see, correct or withdraw this consent at any time.',
    ('whatsapp_messages', 'v1'):
        'I agree to receive appointment reminders, treatment plans, bills and care instructions on WhatsApp. '
        'I can reply STOP at any time to opt out.',
    // v2 adds SMS, used when WhatsApp cannot reach the patient.
    ('whatsapp_messages', 'v2'):
        'I agree to receive appointment reminders, treatment plans, bills and care instructions on WhatsApp, '
        'or by SMS when WhatsApp cannot reach me. I can reply STOP on WhatsApp, or tell the clinic, at any time to opt out.',
    ('treatment_plan', 'v1'):
        'The dentist has explained my diagnosis, the treatment I have accepted, the alternatives (including no '
        'treatment), the expected benefits and risks, and the estimated cost. I understand the estimate may change '
        'if the treatment needs to change, and that I will be told before any change. I agree to the treatment above.',
  };

  static String text(String purpose, String version) =>
      texts[(purpose, version)] ?? (throw ArgumentError('No consent text for $purpose $version'));

  /// SHA-256 of the exact consent wording, stored with each consent record.
  static String sha256Of(String purpose, String version) =>
      sha256.convert(utf8.encode(text(purpose, version))).toString();
}
