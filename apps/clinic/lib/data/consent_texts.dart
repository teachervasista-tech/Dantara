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

    // Telugu drafts: see [approvedLanguages].
    ('data_processing', 'v1-te'):
        'నాకు దంత వైద్యం అందించడానికి, వైద్య రికార్డులు ఉంచడానికి, బిల్లు ఇవ్వడానికి ఈ క్లినిక్ నా వ్యక్తిగత, ఆరోగ్య సమాచారాన్ని '
        'సేకరించి ఉపయోగించడానికి నేను అంగీకరిస్తున్నాను. ఈ సమాచారాన్ని చూపించమని లేదా సరిదిద్దమని నేను ఎప్పుడైనా అడగవచ్చు, '
        'ఈ సమ్మతిని ఎప్పుడైనా వెనక్కి తీసుకోవచ్చు.',
    ('whatsapp_messages', 'v2-te'):
        'అపాయింట్‌మెంట్ రిమైండర్లు, చికిత్స ప్లాన్లు, బిల్లులు, జాగ్రత్తల సూచనలు WhatsAppలో, WhatsApp అందనప్పుడు SMS ద్వారా '
        'పొందడానికి నేను అంగీకరిస్తున్నాను. ఇవి వద్దనుకుంటే నేను ఎప్పుడైనా WhatsAppలో STOP అని రిప్లై ఇవ్వవచ్చు, లేదా క్లినిక్‌కు చెప్పవచ్చు.',
    ('treatment_plan', 'v1-te'): 'డెంటిస్ట్ నా సమస్య ఏమిటో, నేను ఒప్పుకున్న చికిత్స ఏమిటో, ఇతర మార్గాలు ఏమిటో (చికిత్స చేయించుకోకపోవడంతో సహా), ఆశించే ప్రయోజనాలు, రిస్క్‌లు, అంచనా ఖర్చు గురించి నాకు వివరించారు. చికిత్సను మార్చాల్సి వస్తే అంచనా ఖర్చు కూడా మారవచ్చని, ఏ మార్పు చేసినా ముందుగా నాకు చెప్తారని నాకు అర్థమైంది. పైన ఉన్న చికిత్సకు నేను అంగీకరిస్తున్నాను.',
  };

  /// Languages whose consent wording the clinic has read and approved. Patients
  /// are shown, and can agree to, only English until a language is listed here.
  /// Change it together with approvedConsentLanguages in
  /// supabase/functions/_shared/consent.ts.
  static const approvedLanguages = <String>{};

  /// The version to show someone reading in [language]: the translation of
  /// [base] (e.g. `v2-te`) when it is approved, otherwise [base] in English.
  static String versionFor(String purpose, String base, String language, {Set<String> approved = approvedLanguages}) =>
      approved.contains(language) && texts.containsKey((purpose, '$base-$language')) ? '$base-$language' : base;

  static String text(String purpose, String version) =>
      texts[(purpose, version)] ?? (throw ArgumentError('No consent text for $purpose $version'));

  /// SHA-256 of the exact consent wording, stored with each consent record.
  static String sha256Of(String purpose, String version) =>
      sha256.convert(utf8.encode(text(purpose, version))).toString();
}
