import 'package:dantara_core/dantara_core.dart';

/// The patient pages in English and Hindi.
enum Lang { en, hi }

class S {
  const S(this.lang);
  final Lang lang;

  String _t(String en, String hi) => lang == Lang.hi ? hi : en;

  String get switchTo => _t('हिंदी', 'English');
  String get noToken => _t('Please open the link your clinic sent you on WhatsApp.',
      'कृपया वह लिंक खोलें जो आपके क्लिनिक ने WhatsApp पर भेजा है।');
  String get loading => _t('Loading your details…', 'आपकी जानकारी लोड हो रही है…');
  String get tryAgain => _t('Try again', 'फिर से कोशिश करें');
  String hello(String name) => name.isEmpty ? _t('Hello', 'नमस्ते') : _t('Hello $name', 'नमस्ते $name');
  String callClinic(String phone) => _t('Questions? Call the clinic on $phone', 'कोई सवाल? क्लिनिक को $phone पर कॉल करें');

  // One-time code
  String get otpTitle => _t('Confirm it is you', 'पुष्टि करें कि यह आप हैं');
  String otpExplain(String phone) => _t(
        'Your treatment details are private. We will send a 6-digit code to $phone on WhatsApp, or by SMS if WhatsApp does not reach you.',
        'आपके इलाज की जानकारी निजी है। हम $phone पर WhatsApp से 6 अंकों का कोड भेजेंगे, या WhatsApp न पहुँचे तो SMS से।',
      );
  String get sendCode => _t('Send code', 'कोड भेजें');
  String get resendCode => _t('Send a new code', 'नया कोड भेजें');
  String codeSent(String channel) => channel == 'sms'
      ? _t('We could not reach you on WhatsApp, so the code was sent by SMS. It is valid for 10 minutes.',
          'हम आप तक WhatsApp पर नहीं पहुँच सके, इसलिए कोड SMS से भेजा गया है। यह 10 मिनट तक मान्य है।')
      : _t('Code sent on WhatsApp. It is valid for 10 minutes.', 'कोड WhatsApp पर भेज दिया गया है। यह 10 मिनट तक मान्य है।');
  String get enterCode => _t('6-digit code', '6 अंकों का कोड');
  String get verify => _t('Continue', 'आगे बढ़ें');

  // Appointment
  String get yourAppointment => _t('Your appointment', 'आपका अपॉइंटमेंट');
  String withDentist(String name) => _t('with $name', '$name के साथ');
  String get confirm => _t('Confirm', 'पुष्टि करें');
  String get reschedule => _t('I need another time', 'मुझे दूसरा समय चाहिए');
  String get cancel => _t('Cancel appointment', 'अपॉइंटमेंट रद्द करें');
  String get cancelAsk => _t('Cancel this appointment?', 'क्या यह अपॉइंटमेंट रद्द करें?');
  String get yesCancel => _t('Yes, cancel', 'हाँ, रद्द करें');
  String get keep => _t('Keep it', 'रहने दें');
  String get rescheduleRequested =>
      _t('We have told the clinic. They will call you with a new time.', 'हमने क्लिनिक को बता दिया है। वे नए समय के लिए आपको कॉल करेंगे।');
  String get cannotChange =>
      _t('This appointment can no longer be changed online. Please call the clinic.', 'यह अपॉइंटमेंट अब ऑनलाइन नहीं बदला जा सकता। कृपया क्लिनिक को कॉल करें।');
  String appointmentStatus(AppointmentStatus s) => switch (s) {
        AppointmentStatus.booked => _t('Booked — please confirm', 'बुक है — कृपया पुष्टि करें'),
        AppointmentStatus.confirmed => _t('Confirmed. See you then!', 'पुष्टि हो गई। मिलते हैं!'),
        AppointmentStatus.cancelled => _t('Cancelled', 'रद्द'),
        AppointmentStatus.completed => _t('Visit completed', 'विज़िट पूरी हुई'),
        AppointmentStatus.noShow => _t('Missed', 'छूट गया'),
        AppointmentStatus.arrived || AppointmentStatus.inChair => _t('You are at the clinic', 'आप क्लिनिक में हैं'),
      };

  // Plan
  String get yourPlan => _t('Your treatment plan', 'आपकी इलाज योजना');
  String get planIntro => _t(
        'Choose an option where there is one, untick anything you do not want now, then approve.',
        'जहाँ विकल्प हैं वहाँ एक चुनें, जो अभी नहीं करवाना है उसका निशान हटाएँ, फिर मंज़ूरी दें।',
      );
  String visit(int n) => _t('Visit $n', 'विज़िट $n');
  String get chooseOne => _t('Choose one', 'एक चुनें');
  String get recommended => _t('Recommended', 'सुझाया गया');
  String get total => _t('Total for what you accept', 'आपके चुने इलाज का कुल');
  String get gstIncluded => _t('Includes GST where it applies', 'जहाँ लागू हो, GST शामिल है');
  String get typeName => _t('Type your full name to sign', 'हस्ताक्षर के लिए अपना पूरा नाम लिखें');
  String get agree => _t('I agree', 'मैं सहमत हूँ');
  String get consentNote => _t('Consent (shown in English as approved by the clinic):', 'सहमति (क्लिनिक द्वारा स्वीकृत, अंग्रेज़ी में):');
  String get approve => _t('Approve plan', 'योजना मंज़ूर करें');
  String get declineAll => _t('Not now — decline the plan', 'अभी नहीं — योजना अस्वीकार करें');
  String get declineAsk => _t('Decline the whole plan?', 'क्या पूरी योजना अस्वीकार करें?');
  String get yesDecline => _t('Yes, decline', 'हाँ, अस्वीकार करें');
  String get discountTooBig => _t('Please talk to the clinic about this combination.', 'इस चुनाव के लिए कृपया क्लिनिक से बात करें।');
  String planDone(PlanStatus s) => switch (s) {
        PlanStatus.accepted => _t('Thank you. Your plan is approved; the clinic will book your visits.',
            'धन्यवाद। आपकी योजना मंज़ूर हो गई है; क्लिनिक आपकी विज़िट बुक करेगा।'),
        PlanStatus.partiallyAccepted => _t('Thank you. The clinic has your choices and will book your visits.',
            'धन्यवाद। क्लिनिक को आपका चुनाव मिल गया है और वह आपकी विज़िट बुक करेगा।'),
        PlanStatus.declined => _t('You declined the plan. You can talk to the clinic any time.',
            'आपने योजना अस्वीकार की। आप कभी भी क्लिनिक से बात कर सकते हैं।'),
        PlanStatus.completed => _t('This treatment is complete.', 'यह इलाज पूरा हो गया है।'),
        _ => _t('The clinic is updating this plan. They will send you a new link.', 'क्लिनिक यह योजना बदल रहा है। वे आपको नया लिंक भेजेंगे।'),
      };

  /// What is missing before the plan can be approved, or null when nothing is.
  String? stillNeeded({required bool treatment, required bool agreement, required bool name}) {
    if (treatment) return _t('Tick at least one treatment to approve.', 'मंज़ूरी के लिए कम से कम एक इलाज चुनें।');
    if (agreement && name) {
      return _t('To approve, tick "I agree" and type your full name.', 'मंज़ूरी के लिए "मैं सहमत हूँ" पर निशान लगाएँ और अपना पूरा नाम लिखें।');
    }
    if (agreement) return _t('To approve, tick "I agree".', 'मंज़ूरी के लिए "मैं सहमत हूँ" पर निशान लगाएँ।');
    if (name) return _t('To approve, type your full name.', 'मंज़ूरी के लिए अपना पूरा नाम लिखें।');
    return null;
  }

  // Payment
  String get yourBills => _t('Your bills', 'आपके बिल');
  String amountDue(String amount) => _t('$amount due', '$amount बकाया');
  String get nothingDue => _t('Nothing is due. Thank you!', 'कुछ भी बकाया नहीं है। धन्यवाद!');
  String pay(String amount) => _t('Pay $amount', '$amount भुगतान करें');
  String get paid => _t('Paid', 'भुगतान हो गया');
  String get payNote => _t('You pay securely by UPI or card on Razorpay. Your receipt comes on WhatsApp.',
      'आप Razorpay पर UPI या कार्ड से सुरक्षित भुगतान करते हैं। रसीद WhatsApp पर आएगी।');

  // Documents
  String get yourDocuments => _t('Your documents', 'आपके दस्तावेज़');
  String get noDocuments => _t('There is nothing here yet. Your clinic will send you a link when there is.',
      'अभी यहाँ कुछ नहीं है। जब कुछ होगा, आपका क्लिनिक आपको लिंक भेजेगा।');
  String afterCare(String procedure) => _t('After your $procedure', '$procedure के बाद');
  String get afterCareNote => _t('Follow what your dentist told you first. Call the clinic if you are worried.',
      'पहले वही करें जो आपके डेंटिस्ट ने बताया है। कोई चिंता हो तो क्लिनिक को कॉल करें।');
  String get inEnglish => _t('', 'क्लिनिक द्वारा अंग्रेज़ी में लिखा गया:');
  String get prescriptions => _t('Prescriptions', 'प्रिस्क्रिप्शन');
  String get bills => _t('Bills', 'बिल');
  String prescribedBy(String name) => _t('By $name', '$name द्वारा');
  String get download => _t('Download PDF', 'PDF डाउनलोड करें');
  String get downloaded => _t('Saved to your downloads.', 'आपके डाउनलोड में सेव हो गया।');
  String get pdfFailed => _t('Could not make the PDF. Please try again.', 'PDF नहीं बन सका। कृपया फिर से कोशिश करें।');

  static const _monthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _monthsHi = ['जन', 'फ़र', 'मार्च', 'अप्रै', 'मई', 'जून', 'जुला', 'अग', 'सित', 'अक्टू', 'नव', 'दिस'];
  static const _daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _daysHi = ['सोम', 'मंगल', 'बुध', 'गुरु', 'शुक्र', 'शनि', 'रवि'];

  String date(DateTime d) =>
      '${(lang == Lang.hi ? _daysHi : _daysEn)[d.weekday - 1]} ${d.day} ${(lang == Lang.hi ? _monthsHi : _monthsEn)[d.month - 1]} ${d.year}';

  String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}
