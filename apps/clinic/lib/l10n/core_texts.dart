import 'package:dantara_core/dantara_core.dart';

import 'l10n.dart';

/// [text] from `dantara_core` or the server in the app's language.
///
/// Those stay English at the source, because exports, printed documents and the
/// audit log use them. Anything not listed here is shown as it is, so a new
/// message is never hidden.
String trCore(String text) {
  if (appLanguage.value != AppLanguage.te) return text;
  final exact = coreTextsTe[text] ?? coreTextsTe[_sentence(text)];
  if (exact != null) return exact;
  for (final (pattern, telugu) in corePatternsTe) {
    final m = pattern.firstMatch(text);
    if (m == null) continue;
    return telugu.replaceAllMapped(RegExp(r'\{(\d)\}'), (p) => trCore(m.group(int.parse(p.group(1)!)) ?? ''));
  }
  // Several problems joined into one line.
  final parts = text.split(RegExp(r'(?<=\.) (?=[A-Z])'));
  return parts.length == 1 ? text : parts.map(trCore).join(' ');
}

/// The database writes some messages without a capital and a full stop.
String _sentence(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}${s.endsWith('.') ? '' : '.'}';

/// A staff role, with the words for what it may do.
String trRole(String role) => trCore(roleLabel(role));

const coreTextsTe = {
  // Roles
  'Owner': 'ఓనర్',
  'Manager': 'మేనేజర్',
  'Dentist': 'డెంటిస్ట్',
  'Assistant': 'అసిస్టెంట్',
  'Front desk': 'ఫ్రంట్ డెస్క్',
  'Accountant': 'అకౌంటెంట్',
  'Everything, including the audit log and other owners': 'అన్నీ, ఆడిట్ లాగ్, ఇతర ఓనర్లతో సహా',
  'Staff, chairs, prices and settings; billing; no clinical notes':
      'స్టాఫ్, చైర్లు, ధరలు, సెట్టింగ్స్; బిల్లింగ్; క్లినికల్ నోట్స్ ఉండవు',
  'Patients, visit notes, prescriptions, plans and billing':
      'పేషెంట్లు, విజిట్ నోట్స్, ప్రిస్క్రిప్షన్లు, ప్లాన్లు, బిల్లింగ్',
  'Patients, charting, draft visit notes and plans; no signing or billing':
      'పేషెంట్లు, చార్టింగ్, విజిట్ నోట్స్ డ్రాఫ్ట్‌లు, ప్లాన్లు; సంతకం, బిల్లింగ్ ఉండవు',
  'Patients, appointments, payments and cash-up': 'పేషెంట్లు, అపాయింట్‌మెంట్లు, పేమెంట్లు, క్యాష్-అప్',
  'Bills, payments, refunds and reports; no clinical records':
      'బిల్లులు, పేమెంట్లు, రీఫండ్‌లు, రిపోర్టులు; క్లినికల్ రికార్డులు ఉండవు',
  // Files
  'Intraoral photo': 'నోటి లోపలి ఫోటో',
  'IOPA X-ray': 'IOPA ఎక్స్-రే',
  'OPG': 'OPG',
  'CBCT': 'CBCT',
  'Intraoral scan': 'నోటి లోపలి స్కాన్',
  'Document': 'డాక్యుమెంట్',
  // Messages
  'Appointment booked': 'అపాయింట్‌మెంట్ బుక్ అయింది',
  'Appointment reminder': 'అపాయింట్‌మెంట్ రిమైండర్',
  'Treatment plan': 'చికిత్స ప్లాన్',
  'After-care instructions': 'తర్వాత జాగ్రత్తలు',
  'Payment link': 'పేమెంట్ లింక్',
  'Receipt': 'రసీదు',
  'Review request': 'రివ్యూ అభ్యర్థన',
  'Recall': 'రీకాల్',
  // Tooth chart
  'Caries': 'పుచ్చు',
  'Filling': 'ఫిల్లింగ్',
  'Missing': 'లేని పన్ను',
  'Crown': 'క్రౌన్ (క్యాప్)',
  'Root canal treated': 'రూట్ కెనాల్ చేసిన పన్ను',
  'Implant': 'ఇంప్లాంట్',
  'Bridge pontic': 'బ్రిడ్జ్ పాంటిక్',
  'Fracture': 'విరిగిన పన్ను',
  'Mobility': 'కదులుతున్న పన్ను',
  'Periodontal pocket': 'చిగుళ్ల పాకెట్',
  'Impacted': 'ఇరుక్కున్న పన్ను',
  'Extraction indicated': 'తీయాల్సిన పన్ను',
  // Document names
  'Bill': 'బిల్లు',
  'Tax Invoice': 'ట్యాక్స్ ఇన్‌వాయిస్',
  'Bill of Supply': 'బిల్ ఆఫ్ సప్లై',
  // Billing and payments
  'Add at least one item to bill.': 'బిల్లు వేయడానికి కనీసం ఒక ఐటమ్ జోడించండి.',
  'The invoice total cannot be negative.': 'ఇన్‌వాయిస్ మొత్తం సున్నా కంటే తక్కువ ఉండకూడదు.',
  'Some items carry GST. Add the clinic GSTIN in Settings → Invoice series and GSTIN before billing them.':
      'కొన్ని ఐటమ్స్‌కు GST ఉంది. బిల్లు వేసే ముందు సెట్టింగ్స్ → ఇన్‌వాయిస్ సిరీస్, GSTINలో క్లినిక్ GSTIN జోడించండి.',
  'Add the clinic GSTIN before billing taxable items.':
      'పన్ను వర్తించే ఐటమ్స్‌కు బిల్లు వేసే ముందు క్లినిక్ GSTIN జోడించండి.',
  'Some of these treatments were already billed.': 'ఈ చికిత్సల్లో కొన్నింటికి ఇప్పటికే బిల్లు వేశారు.',
  'Enter an amount more than zero.': 'సున్నా కంటే ఎక్కువ మొత్తం టైప్ చేయండి.',
  'Only a received payment can be refunded.': 'అందిన పేమెంట్‌ను మాత్రమే రీఫండ్ చేయవచ్చు.',
  'Give a reason for the refund.': 'రీఫండ్‌కు కారణం రాయండి.',
  'A refund needs a reason.': 'రీఫండ్‌కు కారణం రాయండి.',
  'Give a reason for the credit note.': 'క్రెడిట్ నోట్‌కు కారణం రాయండి.',
  'A credit note needs a reason.': 'క్రెడిట్ నోట్‌కు కారణం రాయండి.',
  'Credit note is more than what is left on the invoice.':
      'ఇన్‌వాయిస్‌లో మిగిలిన దానికంటే క్రెడిట్ నోట్ ఎక్కువగా ఉంది.',
  'Refund is more than what is left of the payment.': 'పేమెంట్‌లో మిగిలిన దానికంటే రీఫండ్ ఎక్కువగా ఉంది.',
  'Payment is more than what is due on the invoice; record the rest as an advance.':
      'ఇన్‌వాయిస్ బాకీ కంటే పేమెంట్ ఎక్కువగా ఉంది; మిగతాది అడ్వాన్స్‌గా నమోదు చేయండి.',
  'Amount must be at least ₹1.': 'మొత్తం కనీసం ₹1 ఉండాలి.',
  'Only an unpaid link can be cancelled.': 'చెల్లించని లింక్‌ను మాత్రమే రద్దు చేయవచ్చు.',
  'Only completed treatment for this patient can be billed.':
      'ఈ పేషెంట్‌కు పూర్తయిన చికిత్సకు మాత్రమే బిల్లు వేయవచ్చు.',
  'This day is already closed.': 'ఈ రోజు ఇప్పటికే క్లోజ్ అయింది.',
  'This payment is already in a closed cash-up.': 'ఈ పేమెంట్ ఇప్పటికే క్లోజ్ చేసిన క్యాష్-అప్‌లో ఉంది.',
  'A future day cannot be closed.': 'రాబోయే రోజును క్లోజ్ చేయలేరు.',
  'Enter the cash counted in the drawer.': 'డ్రాయర్‌లో లెక్కించిన క్యాష్‌ను టైప్ చేయండి.',
  'Invoice prefix must be 1–4 letters or digits.': 'ఇన్‌వాయిస్ ప్రిఫిక్స్‌లో 1–4 ఇంగ్లీష్ అక్షరాలు లేదా అంకెలు ఉండాలి.',
  'This GSTIN is not valid. Check it against the registration certificate.':
      'ఈ GSTIN సరైనది కాదు. రిజిస్ట్రేషన్ సర్టిఫికెట్‌తో సరిచూడండి.',
  // Clinic details
  "Only an owner or a manager can change the clinic's details.": 'ఓనర్ లేదా మేనేజర్ మాత్రమే క్లినిక్ వివరాలు మార్చగలరు.',
  'Only an owner can change this.': 'దీన్ని ఓనర్ మాత్రమే మార్చగలరు.',
  'Only an owner can see this.': 'దీన్ని ఓనర్ మాత్రమే చూడగలరు.',
  'Only an owner can do this.': 'దీన్ని ఓనర్ మాత్రమే చేయగలరు.',
  'Set up two-step sign-in for yourself first.': 'ముందు మీ కోసం రెండు దశల సైన్-ఇన్ సెట్ చేసుకోండి.',
  // Patients' requests and export
  'The date received must be within the last 30 days.': 'అందిన తేదీ గత 30 రోజుల్లోపు ఉండాలి.',
  'This request is already closed.': 'ఈ రిక్వెస్ట్ ఇప్పటికే మూసివేశారు.',
  'Say what was done.': 'ఏమి చేశారో రాయండి.',
  "Only owners and managers can see patients' requests": 'పేషెంట్ల రిక్వెస్ట్‌లను ఓనర్లు, మేనేజర్లు మాత్రమే చూడగలరు',
  "Only an owner can export a patient's data.": 'పేషెంట్ డేటాను ఓనర్ మాత్రమే ఎక్స్‌పోర్ట్ చేయగలరు.',
  "Only an owner can change the clinic's accounts.": 'క్లినిక్ అకౌంట్లను ఓనర్ మాత్రమే మార్చగలరు.',
  'Unknown account.': 'తెలియని అకౌంట్.',
  'Enter the phone number ID from Meta: digits only.': 'Meta నుండి ఫోన్ నంబర్ ID ఇవ్వండి: అంకెలు మాత్రమే.',
  'A template name has only small letters, digits and _.': 'టెంప్లేట్ పేరులో చిన్న ఇంగ్లీష్ అక్షరాలు, అంకెలు, _ మాత్రమే ఉంటాయి.',
  'Unknown language for codes.': 'కోడ్‌లకు తెలియని భాష.',
  'The MSG91 template ID has only letters and digits.': 'MSG91 టెంప్లేట్ IDలో అక్షరాలు, అంకెలు మాత్రమే ఉంటాయి.',
  'Enter the Razorpay key ID: it starts with rzp_live_ or rzp_test_.': 'Razorpay key ID ఇవ్వండి: ఇది rzp_live_ లేదా rzp_test_ తో మొదలవుతుంది.',
  'A new key ID needs its key secret too.': 'కొత్త key IDకి దాని key secret కూడా కావాలి.',
  'That key does not look right. Copy it again, without spaces.': 'ఆ కీ సరిగా లేనట్లుంది. ఖాళీలు లేకుండా మళ్ళీ కాపీ చేయండి.',
  'Enter every key the first time.': 'మొదటిసారి అన్ని కీలూ ఇవ్వండి.',
  'Another owner has to do this for you.': 'మీ కోసం దీన్ని వేరే ఓనర్ చేయాలి.',
  'Two-step sign-in is not set up for this person.': 'వీరు రెండు దశల సైన్-ఇన్ సెట్ చేసుకోలేదు.',
  'This person also works at another clinic. Ask the Dantara administrator to do this.':
      'వీరు వేరే క్లినిక్‌లో కూడా పనిచేస్తున్నారు. దీన్ని చేయమని Dantara అడ్మినిస్ట్రేటర్‌ను అడగండి.',
  "Only an owner can change the clinic's name.": 'ఓనర్ మాత్రమే క్లినిక్ పేరు మార్చగలరు.',
  "Enter the clinic's name, branch, address and phone number.":
      'క్లినిక్ పేరు, బ్రాంచ్, అడ్రస్, ఫోన్ నంబర్ టైప్ చేయండి.',
  'Use English letters: bills and prescriptions cannot print other scripts.':
      'ఇంగ్లీష్ అక్షరాలు వాడండి: బిల్లులు, ప్రిస్క్రిప్షన్లపై వేరే లిపి ప్రింట్ కాదు.',
  'These details are too long to print on a bill.': 'ఈ వివరాలు బిల్లుపై ప్రింట్ చేయడానికి చాలా పొడవుగా ఉన్నాయి.',
  'Enter one phone number, with the area code for a landline.':
      'ఒక ఫోన్ నంబర్ టైప్ చేయండి. ల్యాండ్‌లైన్ అయితే ఏరియా కోడ్ చేర్చండి.',
  // Appointments
  'That chair is already booked at this time.': 'ఆ సమయానికి ఆ చైర్ ఇప్పటికే బుక్ అయింది.',
  'This appointment was changed by someone else. Refresh and try again.':
      'ఈ అపాయింట్‌మెంట్‌ను వేరొకరు మార్చారు. రిఫ్రెష్ చేసి మళ్ళీ ప్రయత్నించండి.',
  'The appointment no longer exists.': 'ఆ అపాయింట్‌మెంట్ ఇప్పుడు లేదు.',
  // Patients and visits
  'Consent to process health data is required to register a patient.':
      'పేషెంట్‌ను రిజిస్టర్ చేయడానికి ఆరోగ్య డేటా వినియోగానికి సమ్మతి కావాలి.',
  'This visit note is already signed.': 'ఈ విజిట్ నోట్‌పై ఇప్పటికే సంతకం అయింది.',
  'A signed visit note cannot be edited. Add an addendum.':
      'సంతకం చేసిన విజిట్ నోట్‌ను మార్చలేరు. అనుబంధ నోట్ జోడించండి.',
  'A signed visit note cannot be edited; add an addendum.':
      'సంతకం చేసిన విజిట్ నోట్‌ను మార్చలేరు; అనుబంధ నోట్ జోడించండి.',
  'A signed visit note cannot be changed; add an addendum.':
      'సంతకం చేసిన విజిట్ నోట్‌ను మార్చలేరు; అనుబంధ నోట్ జోడించండి.',
  'Edit the draft instead of adding an addendum.': 'అనుబంధ నోట్ జోడించే బదులు డ్రాఫ్ట్‌ను మార్చండి.',
  'Write the addendum first.': 'ముందుగా అనుబంధ నోట్ రాయండి.',
  'A visit note needs a dentist and a complaint or diagnosis before signing.':
      'సంతకం చేసే ముందు విజిట్ నోట్‌లో డెంటిస్ట్, సమస్య లేదా డయాగ్నోసిస్ ఉండాలి.',
  'Add at least one medicine.': 'కనీసం ఒక మందు జోడించండి.',
  'The file is empty.': 'ఈ ఫైల్ ఖాళీగా ఉంది.',
  'Files must be under 25 MB.': 'ఫైల్ 25 MB కంటే తక్కువ ఉండాలి.',
  'Use JPG, PNG, WEBP, HEIC, PDF, DICOM, STL or ZIP files.':
      'JPG, PNG, WEBP, HEIC, PDF, DICOM, STL లేదా ZIP ఫైళ్లు వాడండి.',
  'Choose the treating dentist.': 'చికిత్స చేసే డెంటిస్ట్‌ను ఎంచుకోండి.',
  'Enter a chief complaint or a diagnosis.': 'ప్రధాన సమస్య లేదా డయాగ్నోసిస్ రాయండి.',
  'Blood pressure must look like 120/80.': 'BPని 120/80 లాగా టైప్ చేయండి.',
  // Plans
  'Visit number must be 1 or more.': 'విజిట్ నంబర్ 1 లేదా అంతకంటే ఎక్కువ ఉండాలి.',
  'Discount cannot be negative.': 'డిస్కౌంట్ సున్నా కంటే తక్కువ ఉండకూడదు.',
  'Discount cannot be more than the price.': 'డిస్కౌంట్ ధర కంటే ఎక్కువ ఉండకూడదు.',
  'An alternative needs a group and an option.': 'ప్రత్యామ్నాయానికి సెట్, ఆప్షన్ రెండూ కావాలి.',
  'Plan discount is larger than the plan value.': 'ప్లాన్ విలువ కంటే ప్లాన్ డిస్కౌంట్ ఎక్కువగా ఉంది.',
  'Only a draft plan can be presented.': 'డ్రాఫ్ట్ ప్లాన్‌ను మాత్రమే పేషెంట్‌కు చూపించవచ్చు.',
  'Add at least one procedure before presenting the plan.': 'ప్లాన్‌ను చూపించే ముందు కనీసం ఒక ప్రొసీజర్ జోడించండి.',
  'Present the plan to the patient before recording a decision.':
      'నిర్ణయాన్ని నమోదు చేసే ముందు ప్లాన్‌ను పేషెంట్‌కు చూపించండి.',
  'Treatment already done cannot be declined.': 'ఇప్పటికే చేసిన చికిత్సను తిరస్కరించలేరు.',
  'The plan has changed since it was shown. Present it again before recording a decision.':
      'చూపించిన తర్వాత ప్లాన్ మారింది. నిర్ణయాన్ని నమోదు చేసే ముందు మళ్ళీ చూపించండి.',
  'The plan has changed since it was shown; present it again.': 'చూపించిన తర్వాత ప్లాన్ మారింది; మళ్ళీ చూపించండి.',
  'The plan changed while it was being presented; refresh and try again.':
      'చూపిస్తుండగా ప్లాన్ మారింది; రిఫ్రెష్ చేసి మళ్ళీ ప్రయత్నించండి.',
  'The patient must sign to accept the plan.': 'ప్లాన్‌ను అంగీకరించడానికి పేషెంట్ సంతకం చేయాలి.',
  'The patient declined this treatment.': 'పేషెంట్ ఈ చికిత్సను తిరస్కరించారు.',
  'Only planned items can be removed.': 'ప్లాన్ చేసిన ఐటమ్స్‌ను మాత్రమే తీసేయవచ్చు.',
  'This plan was already decided.': 'ఈ ప్లాన్‌పై ఇప్పటికే నిర్ణయం అయింది.',
  'This plan was already decided; add further treatment to a new plan.':
      'ఈ ప్లాన్‌పై ఇప్పటికే నిర్ణయం అయింది; కొత్త చికిత్సను కొత్త ప్లాన్‌లో జోడించండి.',
  'Choose an option for every set of alternatives.': 'ప్రతి ప్రత్యామ్నాయాల సెట్‌లో ఒక ఆప్షన్ ఎంచుకోండి.',
  // Messages in Settings
  'WhatsApp template names use lower-case letters, digits and underscores.':
      'WhatsApp టెంప్లేట్ పేర్లలో చిన్న ఇంగ్లీష్ అక్షరాలు, అంకెలు, అండర్‌స్కోర్లు మాత్రమే ఉండాలి.',
  'The message cannot be empty.': 'మెసేజ్ ఖాళీగా ఉండకూడదు.',
  'Use the SMS template id exactly as MSG91 shows it.': 'SMS టెంప్లేట్ idని MSG91లో ఉన్నట్లే వాడండి.',
  'Add the SMS wording, exactly as registered on DLT.': 'DLTలో రిజిస్టర్ చేసినట్లే SMS మెసేజ్‌ను జోడించండి.',
  'The SMS wording is too long.': 'SMS మెసేజ్ చాలా పొడవుగా ఉంది.',
  'Switch on the English message first.': 'ముందుగా ఇంగ్లీష్ మెసేజ్‌ను ఆన్ చేయండి.',
  // Staff, chairs and hours
  'Only the clinic owner can see the audit log.': 'క్లినిక్ ఓనర్ మాత్రమే ఆడిట్ లాగ్ చూడగలరు.',
  'Only the treating dentist can sign this visit note.': 'చికిత్స చేసే డెంటిస్ట్ మాత్రమే ఈ విజిట్ నోట్‌పై సంతకం చేయగలరు.',
  'This consent was already withdrawn.': 'ఈ సమ్మతిని ఇప్పటికే వెనక్కి తీసుకున్నారు.',
  'Your role cannot change consent.': 'మీ రోల్‌తో సమ్మతిని మార్చలేరు.',
  'Only an owner or a manager can invite staff.': 'ఓనర్ లేదా మేనేజర్ మాత్రమే స్టాఫ్‌ను ఆహ్వానించగలరు.',
  'Only an owner or a manager can change staff.': 'ఓనర్ లేదా మేనేజర్ మాత్రమే స్టాఫ్ వివరాలు మార్చగలరు.',
  'Only an owner or a manager can change chairs.': 'ఓనర్ లేదా మేనేజర్ మాత్రమే చైర్లను మార్చగలరు.',
  'Only an owner or a manager can change opening hours.': 'ఓనర్ లేదా మేనేజర్ మాత్రమే పని వేళలను మార్చగలరు.',
  'Only an owner can make someone an owner.': 'ఓనర్ మాత్రమే వేరొకరిని ఓనర్‌గా చేయగలరు.',
  'Only an owner can give access to clinical records.': 'క్లినికల్ రికార్డులు చూసే అనుమతిని ఓనర్ మాత్రమే ఇవ్వగలరు.',
  'There is no open payment link to send.': 'పంపడానికి చెల్లించని పేమెంట్ లింక్ ఏదీ లేదు.',
  'Only an owner can change an owner.': 'ఓనర్ వివరాలను ఓనర్ మాత్రమే మార్చగలరు.',
  'Enter their email address, e.g. name@gmail.com.': 'వారి ఈమెయిల్ అడ్రస్ టైప్ చేయండి, ఉదా. name@gmail.com.',
  'Enter their name as it should appear in the app.': 'యాప్‌లో కనిపించాల్సిన వారి పేరు టైప్ చేయండి.',
  'Choose a role.': 'ఒక రోల్ ఎంచుకోండి.',
  'Enter a name.': 'పేరు టైప్ చేయండి.',
  'You cannot change your own role or switch yourself off. Ask another owner.':
      'మీరు మీ రోల్‌ను మార్చుకోలేరు, మిమ్మల్ని మీరు ఆఫ్ చేసుకోలేరు. వేరే ఓనర్‌ను అడగండి.',
  'The clinic needs at least one active owner.': 'క్లినిక్‌కు కనీసం ఒక యాక్టివ్ ఓనర్ ఉండాలి.',
  'This invitation has already been used.': 'ఈ ఆహ్వానాన్ని ఇప్పటికే వాడారు.',
  'You are not allowed to change this staff member.': 'ఈ స్టాఫ్ వివరాలను మార్చడానికి మీకు అనుమతి లేదు.',
  'Enter a name, e.g. Chair 3.': 'పేరు టైప్ చేయండి, ఉదా. Chair 3.',
  'Keep the name under 40 characters.': 'పేరు 40 అక్షరాల కంటే తక్కువ ఉండాలి.',
  'Add at least one session.': 'కనీసం ఒక సెషన్ జోడించండి.',
  'Use at most three sessions a day.': 'రోజుకు గరిష్ఠంగా మూడు సెషన్లు వాడండి.',
  'Sessions must be within the day.': 'సెషన్లు ఆ రోజు లోపలే ఉండాలి.',
  'Choose a slot length.': 'స్లాట్ వ్యవధి ఎంచుకోండి.',
  'The clinic must be open at least one day a week.': 'క్లినిక్ వారానికి కనీసం ఒక రోజు తెరిచి ఉండాలి.',
  'These opening hours are not valid.': 'ఈ పని వేళలు సరైనవి కావు.',
  'The server could not do that.': 'సర్వర్ ఇది చేయలేకపోయింది.',
  'Not allowed.': 'దీనికి అనుమతి లేదు.',
  'Sign in first.': 'ముందుగా సైన్ ఇన్ చేయండి.',
};

/// Messages with names, numbers or amounts in them. `{1}` is the first group.
final corePatternsTe = [
  (RegExp(r'^"(.+)" is not done yet, so it cannot be billed$'), '"{1}" ఇంకా పూర్తి కాలేదు, కాబట్టి బిల్లు వేయలేరు'),
  (RegExp(r'^The customer GSTIN (.+) is not valid\.$'), 'కస్టమర్ GSTIN {1} సరైనది కాదు.'),
  (RegExp(r'^Invoice (.+) is already paid$'), 'ఇన్‌వాయిస్ {1} ఇప్పటికే చెల్లించారు'),
  (
    RegExp(r'^Only (.+) is due on (.+)\. Record the rest as an advance\.$'),
    '{2}పై {1} మాత్రమే బాకీ ఉంది. మిగతాది అడ్వాన్స్‌గా నమోదు చేయండి.',
  ),
  (RegExp(r'^Only (.+) is due on (.+)$'), '{2}పై {1} మాత్రమే బాకీ ఉంది'),
  (RegExp(r'^At most (.+) of this payment can be refunded$'), 'ఈ పేమెంట్‌లో గరిష్ఠంగా {1} రీఫండ్ చేయవచ్చు'),
  (
    RegExp(r'^A credit note cannot be more than (.+) on this invoice$'),
    'ఈ ఇన్‌వాయిస్‌పై క్రెడిట్ నోట్ {1} కంటే ఎక్కువ ఉండకూడదు',
  ),
  (
    RegExp(r'^The GSTIN is registered in state (.+), not (.+)$'),
    'ఈ GSTIN రాష్ట్ర కోడ్ {1}లో రిజిస్టర్ అయింది, {2}లో కాదు',
  ),
  (RegExp(r'^That chair is booked for (.+) at this time\.$'), 'ఆ సమయానికి ఆ చైర్ {1} కోసం బుక్ అయింది.'),
  (
    RegExp(r'^BP (.+) is very high: defer elective treatment and refer\.$'),
    'BP {1} చాలా ఎక్కువగా ఉంది: అత్యవసరం కాని చికిత్సను వాయిదా వేసి రిఫర్ చేయండి.',
  ),
  (
    RegExp(r'^BP (.+) is high: limit adrenaline in local anaesthetic and monitor\.$'),
    'BP {1} ఎక్కువగా ఉంది: లోకల్ అనస్థీషియాలో అడ్రినలిన్ తగ్గించి, గమనిస్తూ ఉండండి.',
  ),
  (
    RegExp(r'^(.+): patient is allergic to "(.+)" \((.+) group\)\.$'),
    '{1}: పేషెంట్‌కు "{2}" అలర్జీ ఉంది ({3} గ్రూప్).',
  ),
  (
    RegExp(r'^(.+): patient takes a blood thinner; NSAIDs raise bleeding risk\. Prefer paracetamol\.$'),
    '{1}: పేషెంట్ రక్తం పలుచబడే మందు వాడుతున్నారు; NSAIDలతో రక్తస్రావం ప్రమాదం పెరుగుతుంది. పారాసిటమాల్ మేలు.',
  ),
  (RegExp(r'^Not FDI tooth numbers: (.+)$'), 'ఇవి FDI పంటి నంబర్లు కావు: {1}'),
  (RegExp(r'^Unknown placeholders in the SMS: (.+)$'), 'SMSలో తెలియని ప్లేస్‌హోల్డర్లు: {1}'),
  (RegExp(r'^Unknown placeholders: (.+)$'), 'తెలియని ప్లేస్‌హోల్డర్లు: {1}'),
  (
    RegExp(r'^[Tt]he (.+) message (?:template )?is switched off(?: in Settings)?$'),
    '"{1}" మెసేజ్ సెట్టింగ్స్‌లో ఆఫ్‌లో ఉంది',
  ),
  (RegExp(r'^Procedure code (.+) is already used$'), 'ప్రొసీజర్ కోడ్ {1} ఇప్పటికే వాడుకలో ఉంది'),
  (RegExp(r'^There is already a chair called (.+)\.$'), '{1} అనే చైర్ ఇప్పటికే ఉంది.'),
  (RegExp(r'^(.+) already has an invitation waiting\.$'), '{1}కు ఇప్పటికే ఆహ్వానం పంపారు.'),
  (
    RegExp(r'^(.+) has bookings from (.+) onwards\. Move them to another chair first\.$'),
    '{1}లో {2} నుంచి బుకింగ్‌లు ఉన్నాయి. ముందుగా వాటిని వేరే చైర్‌కు మార్చండి.',
  ),
  (RegExp(r'^Session (\d+) must close after it opens\.$'), 'సెషన్ {1} తెరిచిన తర్వాతే మూయాలి.'),
  (RegExp(r'^Sessions (\d+) and (\d+) overlap\.$'), '{1}, {2} సెషన్ల సమయాలు కలిసిపోతున్నాయి.'),
  (
    RegExp(r'^This plan was already (.+); start a new plan for further treatment\.$'),
    'ఈ ప్లాన్‌పై ఇప్పటికే నిర్ణయం అయింది; కొత్త చికిత్స కోసం కొత్త ప్లాన్ మొదలుపెట్టండి.',
  ),
];
