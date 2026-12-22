import 'package:dantara_core/dantara_core.dart';

/// The languages of the patient pages, each named in its own script.
enum Lang {
  en,
  te,
  hi;

  String get label => patientLanguages[name]!;

  /// From a stored language code; English when we do not have it.
  static Lang of(String? code) => values.asNameMap()[patientLanguageOr(code)] ?? en;
}

class S {
  const S(this.lang);
  final Lang lang;

  String _t(String en, String hi, String te) => switch (lang) { Lang.en => en, Lang.hi => hi, Lang.te => te };

  String get language => _t('Language', 'भाषा', 'భాష');
  String get appearance => _t('Light or dark screen', 'लाइट या डार्क स्क्रीन', 'లైట్ లేదా డార్క్ స్క్రీన్');
  String get appearanceDevice => _t('Same as device', 'डिवाइस जैसा', 'డివైస్ లాగా');
  String get appearanceLight => _t('Light', 'लाइट', 'లైట్');
  String get appearanceDark => _t('Dark', 'डार्क', 'డార్క్');
  // The home page, for anyone who opens the site without a link.
  String get homeTitle => _t('Your dental clinic, on your phone', 'आपका डेंटल क्लिनिक, आपके फ़ोन पर', 'మీ డెంటల్ క్లినిక్, మీ ఫోన్‌లో');
  String get homeIntro => _t(
      'Clinics that use Dantara send their patients links to see appointments, treatment plans, bills, prescriptions and after-care advice.',
      'Dantara इस्तेमाल करने वाले क्लिनिक अपने मरीज़ों को लिंक भेजते हैं, जिनमें अपॉइंटमेंट, इलाज की योजना, बिल, प्रिस्क्रिप्शन और इलाज के बाद की सलाह देखी जा सकती है।',
      'Dantara వాడే క్లినిక్‌లు తమ పేషెంట్లకు లింక్‌లు పంపుతాయి. వాటిలో అపాయింట్‌మెంట్లు, చికిత్స ప్లాన్, బిల్లులు, ప్రిస్క్రిప్షన్లు, చికిత్స తర్వాత జాగ్రత్తలు చూడవచ్చు.');
  String get homeLinkTitle => _t('Got a message from your clinic?', 'क्या आपके क्लिनिक से संदेश आया है?', 'మీ క్లినిక్ నుంచి మెసేజ్ వచ్చిందా?');
  String get homeLinkText => _t(
      'Open the link in the WhatsApp or SMS message. Each link is only for you, and private details need a code sent to your phone.',
      'WhatsApp या SMS संदेश में दिया गया लिंक खोलें। हर लिंक सिर्फ़ आपके लिए है, और निजी जानकारी देखने के लिए आपके फ़ोन पर भेजा गया कोड चाहिए।',
      'WhatsApp లేదా SMS మెసేజ్‌లోని లింక్‌ను తెరవండి. ప్రతి లింక్ మీ కోసం మాత్రమే. వ్యక్తిగత వివరాలు చూడటానికి మీ ఫోన్‌కు వచ్చే కోడ్ అవసరం.');
  String get homeFooter => _t(
      'Dantara is software for dental clinics, made by Vasista Technologies.',
      'Dantara डेंटल क्लिनिक के लिए सॉफ़्टवेयर है, जिसे Vasista Technologies ने बनाया है।',
      'Dantara డెంటల్ క్లినిక్‌ల కోసం సాఫ్ట్‌వేర్. దీన్ని Vasista Technologies తయారు చేసింది.');

  String get noToken => _t('Please open the link your clinic sent you on WhatsApp.',
      'कृपया वह लिंक खोलें जो आपके क्लिनिक ने WhatsApp पर भेजा है।',
        'దయచేసి మీ క్లినిక్ WhatsAppలో పంపిన లింక్‌ను తెరవండి.');
  String get loading => _t('Loading your details…', 'आपकी जानकारी लोड हो रही है…', 'మీ వివరాలు లోడ్ అవుతున్నాయి…');
  String get tryAgain => _t('Try again', 'फिर से कोशिश करें', 'మళ్ళీ ప్రయత్నించండి');
  String hello(String name) => name.isEmpty ? _t('Hello', 'नमस्ते', 'నమస్తే') : _t('Hello $name', 'नमस्ते $name', 'నమస్తే $name');
  String callClinic(String phone) => _t('Questions? Call the clinic on $phone', 'कोई सवाल? क्लिनिक को $phone पर कॉल करें',
        'ఏమైనా సందేహాలా? క్లినిక్‌కు $phone నంబర్‌లో కాల్ చేయండి');

  // One-time code
  String get otpTitle => _t('Confirm it is you', 'पुष्टि करें कि यह आप हैं', 'ఇది మీరేనని నిర్ధారించండి');
  String otpExplain(String phone) => _t(
        'Your treatment details are private. We will send a 6-digit code to $phone on WhatsApp, or by SMS if WhatsApp does not reach you.',
        'आपके इलाज की जानकारी निजी है। हम $phone पर WhatsApp से 6 अंकों का कोड भेजेंगे, या WhatsApp न पहुँचे तो SMS से।',
        'మీ చికిత్స వివరాలు గోప్యంగా ఉంటాయి. మేము $phone నంబర్‌కు WhatsAppలో 6 అంకెల కోడ్ పంపుతాము. WhatsApp అందకపోతే SMS ద్వారా పంపుతాము.',
      );
  String get sendCode => _t('Send code', 'कोड भेजें', 'కోడ్ పంపండి');
  String get resendCode => _t('Send a new code', 'नया कोड भेजें', 'కొత్త కోడ్ పంపండి');
  String codeSent(String channel) => channel == 'sms'
      ? _t('We could not reach you on WhatsApp, so the code was sent by SMS. It is valid for 10 minutes.',
          'हम आप तक WhatsApp पर नहीं पहुँच सके, इसलिए कोड SMS से भेजा गया है। यह 10 मिनट तक मान्य है।',
        'WhatsAppలో మీకు పంపలేకపోయాము, అందుకే కోడ్‌ను SMS ద్వారా పంపాము. ఇది 10 నిమిషాలు పనిచేస్తుంది.')
      : _t('Code sent on WhatsApp. It is valid for 10 minutes.', 'कोड WhatsApp पर भेज दिया गया है। यह 10 मिनट तक मान्य है।',
        'కోడ్‌ను WhatsAppలో పంపాము. ఇది 10 నిమిషాలు పనిచేస్తుంది.');
  String get enterCode => _t('6-digit code', '6 अंकों का कोड', '6 అంకెల కోడ్');
  String get verify => _t('Continue', 'आगे बढ़ें', 'కొనసాగించండి');

  // Appointment
  String get yourAppointment => _t('Your appointment', 'आपका अपॉइंटमेंट', 'మీ అపాయింట్‌మెంట్');
  String withDentist(String name) => _t('with $name', '$name के साथ', '$name గారితో');
  String get confirm => _t('Confirm', 'पुष्टि करें', 'కన్ఫర్మ్ చేయండి');
  String get reschedule => _t('I need another time', 'मुझे दूसरा समय चाहिए', 'నాకు వేరే సమయం కావాలి');
  String get cancel => _t('Cancel appointment', 'अपॉइंटमेंट रद्द करें', 'అపాయింట్‌మెంట్ రద్దు చేయండి');
  String get cancelAsk => _t('Cancel this appointment?', 'क्या यह अपॉइंटमेंट रद्द करें?', 'ఈ అపాయింట్‌మెంట్‌ను రద్దు చేయాలా?');
  String get yesCancel => _t('Yes, cancel', 'हाँ, रद्द करें', 'అవును, రద్దు చేయండి');
  String get keep => _t('Keep it', 'रहने दें', 'అలాగే ఉంచండి');
  String get rescheduleRequested =>
      _t('We have told the clinic. They will call you with a new time.', 'हमने क्लिनिक को बता दिया है। वे नए समय के लिए आपको कॉल करेंगे।',
        'క్లినిక్‌కు తెలియజేశాము. కొత్త సమయం చెప్పడానికి వారు మీకు కాల్ చేస్తారు.');
  String get cannotChange =>
      _t('This appointment can no longer be changed online. Please call the clinic.', 'यह अपॉइंटमेंट अब ऑनलाइन नहीं बदला जा सकता। कृपया क्लिनिक को कॉल करें।',
        'ఈ అపాయింట్‌మెంట్‌ను ఇప్పుడు ఆన్‌లైన్‌లో మార్చలేము. దయచేసి క్లినిక్‌కు కాల్ చేయండి.');
  String appointmentStatus(AppointmentStatus s) => switch (s) {
        AppointmentStatus.booked => _t('Booked — please confirm', 'बुक है — कृपया पुष्टि करें', 'బుక్ అయింది — దయచేసి కన్ఫర్మ్ చేయండి'),
        AppointmentStatus.confirmed => _t('Confirmed. See you then!', 'पुष्टि हो गई। मिलते हैं!', 'కన్ఫర్మ్ అయింది. క్లినిక్‌లో కలుద్దాం!'),
        AppointmentStatus.cancelled => _t('Cancelled', 'रद्द', 'రద్దు అయింది'),
        AppointmentStatus.completed => _t('Visit completed', 'विज़िट पूरी हुई', 'విజిట్ పూర్తయింది'),
        AppointmentStatus.noShow => _t('Missed', 'छूट गया', 'మీరు రాలేదు'),
        AppointmentStatus.arrived || AppointmentStatus.inChair => _t('You are at the clinic', 'आप क्लिनिक में हैं', 'మీరు క్లినిక్‌లో ఉన్నారు'),
      };

  // Plan
  String get yourPlan => _t('Your treatment plan', 'आपकी इलाज योजना', 'మీ చికిత్స ప్లాన్');
  String get planIntro => _t(
        'Choose an option where there is one, untick anything you do not want now, then approve.',
        'जहाँ विकल्प हैं वहाँ एक चुनें, जो अभी नहीं करवाना है उसका निशान हटाएँ, फिर मंज़ूरी दें।',
        'ఆప్షన్లు ఉన్న చోట ఒకటి ఎంచుకోండి, ఇప్పుడు వద్దనుకున్న వాటికి టిక్ తీసేయండి, తర్వాత ఆమోదించండి.',
      );
  String visit(int n) => _t('Visit $n', 'विज़िट $n', 'విజిట్ $n');
  String get chooseOne => _t('Choose one', 'एक चुनें', 'ఒకటి ఎంచుకోండి');
  String get recommended => _t('Recommended', 'सुझाया गया', 'డాక్టర్ సూచించినది');
  String get total => _t('Total for what you accept', 'आपके चुने इलाज का कुल', 'మీరు ఎంచుకున్న వాటి మొత్తం');
  String get gstIncluded => _t('Includes GST where it applies', 'जहाँ लागू हो, GST शामिल है', 'వర్తించే చోట GST కలిపి ఉంది');
  String get typeName => _t('Type your full name to sign', 'हस्ताक्षर के लिए अपना पूरा नाम लिखें', 'సంతకంగా మీ పూర్తి పేరు టైప్ చేయండి');
  String get agree => _t('I agree', 'मैं सहमत हूँ', 'నేను అంగీకరిస్తున్నాను');
  /// Above the consent wording; [translated] when it is in the reader's language.
  String consentNote({required bool translated}) => translated
      ? _t('Consent:', 'सहमति:', 'సమ్మతి:')
      : _t('Consent (shown in English as approved by the clinic):', 'सहमति (क्लिनिक द्वारा स्वीकृत, अंग्रेज़ी में):',
        'సమ్మతి (క్లినిక్ ఆమోదించిన విధంగా ఇంగ్లీష్‌లో):');
  String get approve => _t('Approve plan', 'योजना मंज़ूर करें', 'ప్లాన్‌ను ఆమోదించండి');
  String get declineAll => _t('Not now — decline the plan', 'अभी नहीं — योजना अस्वीकार करें', 'ఇప్పుడు వద్దు — ప్లాన్‌ను తిరస్కరించండి');
  String get declineAsk => _t('Decline the whole plan?', 'क्या पूरी योजना अस्वीकार करें?', 'మొత్తం ప్లాన్‌ను తిరస్కరించాలా?');
  String get yesDecline => _t('Yes, decline', 'हाँ, अस्वीकार करें', 'అవును, తిరస్కరించండి');
  String get discountTooBig => _t('Please talk to the clinic about this combination.', 'इस चुनाव के लिए कृपया क्लिनिक से बात करें।',
        'ఈ ఎంపిక గురించి దయచేసి క్లినిక్‌తో మాట్లాడండి.');
  String planDone(PlanStatus s) => switch (s) {
        PlanStatus.accepted => _t('Thank you. Your plan is approved; the clinic will book your visits.',
            'धन्यवाद। आपकी योजना मंज़ूर हो गई है; क्लिनिक आपकी विज़िट बुक करेगा।',
        'ధన్యవాదాలు. మీ ప్లాన్ ఆమోదం అయింది; క్లినిక్ మీ విజిట్లను బుక్ చేస్తుంది.'),
        PlanStatus.partiallyAccepted => _t('Thank you. The clinic has your choices and will book your visits.',
            'धन्यवाद। क्लिनिक को आपका चुनाव मिल गया है और वह आपकी विज़िट बुक करेगा।',
        'ధన్యవాదాలు. మీ ఎంపికలు క్లినిక్‌కు అందాయి; వారు మీ విజిట్లను బుక్ చేస్తారు.'),
        PlanStatus.declined => _t('You declined the plan. You can talk to the clinic any time.',
            'आपने योजना अस्वीकार की। आप कभी भी क्लिनिक से बात कर सकते हैं।',
        'మీరు ప్లాన్‌ను తిరస్కరించారు. మీరు ఎప్పుడైనా క్లినిక్‌తో మాట్లాడవచ్చు.'),
        PlanStatus.completed => _t('This treatment is complete.', 'यह इलाज पूरा हो गया है।', 'ఈ చికిత్స పూర్తయింది.'),
        _ => _t('The clinic is updating this plan. They will send you a new link.', 'क्लिनिक यह योजना बदल रहा है। वे आपको नया लिंक भेजेंगे।',
        'క్లినిక్ ఈ ప్లాన్‌ను మారుస్తోంది. వారు మీకు కొత్త లింక్ పంపుతారు.'),
      };

  /// What is missing before the plan can be approved, or null when nothing is.
  String? stillNeeded({required bool treatment, required bool agreement, required bool name}) {
    if (treatment) {
      return _t('Tick at least one treatment to approve.', 'मंज़ूरी के लिए कम से कम एक इलाज चुनें।',
        'ఆమోదించడానికి కనీసం ఒక చికిత్సకు టిక్ పెట్టండి.');
    }
    if (agreement && name) {
      return _t('To approve, tick "I agree" and type your full name.', 'मंज़ूरी के लिए "मैं सहमत हूँ" पर निशान लगाएँ और अपना पूरा नाम लिखें।',
        'ఆమోదించడానికి "నేను అంగీకరిస్తున్నాను"కు టిక్ పెట్టి, మీ పూర్తి పేరు టైప్ చేయండి.');
    }
    if (agreement) {
      return _t('To approve, tick "I agree".', 'मंज़ूरी के लिए "मैं सहमत हूँ" पर निशान लगाएँ।',
        'ఆమోదించడానికి "నేను అంగీకరిస్తున్నాను"కు టిక్ పెట్టండి.');
    }
    if (name) {
      return _t('To approve, type your full name.', 'मंज़ूरी के लिए अपना पूरा नाम लिखें।',
        'ఆమోదించడానికి మీ పూర్తి పేరు టైప్ చేయండి.');
    }
    return null;
  }

  // Payment
  String get yourBills => _t('Your bills', 'आपके बिल', 'మీ బిల్లులు');
  String amountDue(String amount) => _t('$amount due', '$amount बकाया', '$amount చెల్లించాలి');
  String get nothingDue => _t('Nothing is due. Thank you!', 'कुछ भी बकाया नहीं है। धन्यवाद!', 'చెల్లించాల్సింది ఏమీ లేదు. ధన్యవాదాలు!');
  String pay(String amount) => _t('Pay $amount', '$amount भुगतान करें', '$amount చెల్లించండి');
  String get paid => _t('Paid', 'भुगतान हो गया', 'చెల్లించారు');
  String get payNote => _t('You pay securely by UPI or card on Razorpay. Your receipt comes on WhatsApp.',
      'आप Razorpay पर UPI या कार्ड से सुरक्षित भुगतान करते हैं। रसीद WhatsApp पर आएगी।',
        'మీరు Razorpayలో UPI లేదా కార్డ్‌తో సురక్షితంగా చెల్లించవచ్చు. రసీదు WhatsAppలో వస్తుంది.');

  // Documents
  String get yourDocuments => _t('Your documents', 'आपके दस्तावेज़', 'మీ పత్రాలు');
  String get noDocuments => _t('There is nothing here yet. Your clinic will send you a link when there is.',
      'अभी यहाँ कुछ नहीं है। जब कुछ होगा, आपका क्लिनिक आपको लिंक भेजेगा।',
        'ఇక్కడ ఇంకా ఏమీ లేదు. ఏమైనా ఉన్నప్పుడు మీ క్లినిక్ మీకు లింక్ పంపుతుంది.');
  String afterCare(String procedure) => _t('After your $procedure', '$procedure के बाद', '$procedure తర్వాత జాగ్రత్తలు');
  String get afterCareNote => _t('Follow what your dentist told you first. Call the clinic if you are worried.',
      'पहले वही करें जो आपके डेंटिस्ट ने बताया है। कोई चिंता हो तो क्लिनिक को कॉल करें।',
        'ముందుగా మీ డెంటిస్ట్ చెప్పినట్లు చేయండి. ఏదైనా ఆందోళన ఉంటే క్లినిక్‌కు కాల్ చేయండి.');
  String get inEnglish => _t('', 'क्लिनिक द्वारा अंग्रेज़ी में लिखा गया:', 'క్లినిక్ ఇంగ్లీష్‌లో రాసినది:');
  String get prescriptions => _t('Prescriptions', 'प्रिस्क्रिप्शन', 'ప్రిస్క్రిప్షన్లు');
  String get bills => _t('Bills', 'बिल', 'బిల్లులు');
  String prescribedBy(String name) => _t('By $name', '$name द्वारा', 'రాసినవారు: $name');
  String get download => _t('Download PDF', 'PDF डाउनलोड करें', 'PDF డౌన్‌లోడ్ చేయండి');
  String get downloaded => _t('Saved to your downloads.', 'आपके डाउनलोड में सेव हो गया।', 'మీ డౌన్‌లోడ్స్‌లో సేవ్ అయింది.');
  String get pdfFailed => _t('Could not make the PDF. Please try again.', 'PDF नहीं बन सका। कृपया फिर से कोशिश करें।',
        'PDF తయారు కాలేదు. దయచేసి మళ్ళీ ప్రయత్నించండి.');

  /// A message from the server in the reader's language. Ones we do not know
  /// stay in English.
  String error(String message) => switch (message.toLowerCase().replaceFirst(RegExp(r'[.]$'), '')) {
        'this link has expired. please ask the clinic to send a new one' ||
        'this link has expired' ||
        'this link has expired; ask the clinic for a new one' =>
          _t('This link has expired. Please ask the clinic to send a new one.',
              'इस लिंक की अवधि समाप्त हो गई है। कृपया क्लिनिक से नया लिंक माँगें।',
              'ఈ లింక్ గడువు ముగిసింది. దయచేసి కొత్త లింక్ పంపమని క్లినిక్‌ను అడగండి.'),
        'no internet connection. please try again' => _t('No internet connection. Please try again.',
            'इंटरनेट कनेक्शन नहीं है। कृपया फिर से कोशिश करें।', 'ఇంటర్నెట్ కనెక్షన్ లేదు. దయచేసి మళ్ళీ ప్రయత్నించండి.'),
        'something went wrong. please try again' => _t('Something went wrong. Please try again.',
            'कुछ गड़बड़ हो गई। कृपया फिर से कोशिश करें।', 'ఏదో సమస్య వచ్చింది. దయచేసి మళ్ళీ ప్రయత్నించండి.'),
        'something went wrong. please try again, or call the clinic' => _t(
            'Something went wrong. Please try again, or call the clinic.',
            'कुछ गड़बड़ हो गई। कृपया फिर से कोशिश करें, या क्लिनिक को कॉल करें।',
            'ఏదో సమస్య వచ్చింది. దయచేసి మళ్ళీ ప్రయత్నించండి, లేదా క్లినిక్‌కు కాల్ చేయండి.'),
        'please wait a minute before asking for another code' => _t('Please wait a minute before asking for another code.',
            'दूसरा कोड माँगने से पहले कृपया एक मिनट रुकें।', 'ఇంకో కోడ్ అడిగే ముందు దయచేసి ఒక నిమిషం ఆగండి.'),
        'that code is not right. please check and try again' => _t('That code is not right. Please check and try again.',
            'यह कोड सही नहीं है। कृपया जाँचें और फिर से कोशिश करें।', 'ఆ కోడ్ సరైనది కాదు. దయచేసి చూసి మళ్ళీ ప్రయత్నించండి.'),
        'that code has expired. ask for a new one' => _t('That code has expired. Ask for a new one.',
            'इस कोड की अवधि समाप्त हो गई है। नया कोड माँगें।', 'ఆ కోడ్ గడువు ముగిసింది. కొత్త కోడ్ అడగండి.'),
        'too many tries. ask for a new code' => _t('Too many tries. Ask for a new code.',
            'बहुत बार कोशिश हो चुकी है। नया कोड माँगें।', 'చాలాసార్లు ప్రయత్నించారు. కొత్త కోడ్ అడగండి.'),
        'too many codes or tries today. please try again tomorrow, or call the clinic' => _t(
            'Too many codes or tries today. Please try again tomorrow, or call the clinic.',
            'आज बहुत बार कोशिश हो चुकी है। कृपया कल फिर से कोशिश करें, या क्लिनिक को कॉल करें।',
            'ఈరోజు చాలాసార్లు ప్రయత్నించారు. దయచేసి రేపు మళ్ళీ ప్రయత్నించండి, లేదా క్లినిక్‌కు కాల్ చేయండి.'),
        'please enter a new code to continue' => _t('Please enter a new code to continue.',
            'आगे बढ़ने के लिए कृपया नया कोड डालें।', 'కొనసాగించడానికి దయచేసి కొత్త కోడ్ ఎంటర్ చేయండి.'),
        'ask for a code first' => _t('Ask for a code first.', 'पहले कोड माँगें।', 'ముందుగా కోడ్ అడగండి.'),
        'this appointment can no longer be changed online; please call the clinic' => cannotChange,
        'the plan has changed since it was shown; present it again' => _t(
            'The clinic has changed this plan. Please open the page again.',
            'क्लिनिक ने यह योजना बदल दी है। कृपया पेज फिर से खोलें।',
            'క్లినిక్ ఈ ప్లాన్‌ను మార్చింది. దయచేసి పేజీని మళ్ళీ తెరవండి.'),
        'the patient must sign to accept the plan' => _t('To approve, type your full name.',
            'मंज़ूरी के लिए अपना पूरा नाम लिखें।', 'ఆమోదించడానికి మీ పూర్తి పేరు టైప్ చేయండి.'),
        'nothing is due' => _t('Nothing is due.', 'कुछ भी बकाया नहीं है।', 'చెల్లించాల్సింది ఏమీ లేదు.'),
        'online payment is not available. please pay at the clinic' => _t('Online payment is not available. Please pay at the clinic.',
            'ऑनलाइन भुगतान उपलब्ध नहीं है। कृपया क्लिनिक पर भुगतान करें।', 'ఆన్‌లైన్ పేమెంట్ అందుబాటులో లేదు. దయచేసి క్లినిక్‌లో చెల్లించండి.'),
        _ => message,
      };

  static const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _monthsHi = ['जन', 'फ़र', 'मार्च', 'अप्रै', 'मई', 'जून', 'जुला', 'अग', 'सित', 'अक्टू', 'नव', 'दिस'];
  static const _monthsTe = ['జన', 'ఫిబ్ర', 'మార్చి', 'ఏప్రి', 'మే', 'జూన్', 'జులై', 'ఆగ', 'సెప్టెం', 'అక్టో', 'నవం', 'డిసెం'];
  static const _daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _daysHi = ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'];
  static const _daysTe = ['సోమ', 'మంగళ', 'బుధ', 'గురు', 'శుక్ర', 'శని', 'ఆది'];

  String date(DateTime d) {
    final (days, months) = switch (lang) {
      Lang.en => (_daysEn, _monthsEn),
      Lang.hi => (_daysHi, _monthsHi),
      Lang.te => (_daysTe, _monthsTe),
    };
    return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}
