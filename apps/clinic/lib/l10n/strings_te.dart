// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'strings.dart';

// ignore_for_file: type=lint

/// The translations for Telugu (`te`).
class L10nTe extends L10n {
  L10nTe([String locale = 'te']) : super(locale);

  @override
  String cashCountShort(String amount) {
    return 'లెక్కలో $amount తక్కువగా ఉంది. క్లోజ్ చేసే ముందు కారణాన్ని నోట్‌లో రాయండి.';
  }

  @override
  String cashCountOver(String amount) {
    return 'లెక్కలో $amount ఎక్కువగా ఉంది. క్లోజ్ చేసే ముందు కారణాన్ని నోట్‌లో రాయండి.';
  }

  @override
  String paymentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count పేమెంట్లు.',
      one: '1 పేమెంట్.',
    );
    return '$_temp0';
  }

  @override
  String paymentAndRefundCount(int payments, int refunds) {
    String _temp0 = intl.Intl.pluralLogic(
      payments,
      locale: localeName,
      other: '$payments పేమెంట్లు',
      one: '1 పేమెంట్',
    );
    String _temp1 = intl.Intl.pluralLogic(
      refunds,
      locale: localeName,
      other: '$refunds రీఫండ్‌లు',
      one: '1 రీఫండ్',
    );
    return '$_temp0, $_temp1.';
  }

  @override
  String get onlyCashIsCountedHere => 'కార్డ్, UPI, పేమెంట్ లింక్ మొత్తాలను బ్యాంక్, Razorpay సెటిల్‌మెంట్లతో సరిచూస్తారు; ఇక్కడ క్యాష్ మాత్రమే లెక్కిస్తారు.';

  @override
  String addendumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count అనుబంధ నోట్లు',
      one: '1 అనుబంధ నోట్',
    );
    return '$_temp0';
  }

  @override
  String billDoneTreatments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'పూర్తయిన $count చికిత్సలకు బిల్లు వేయండి',
      one: 'పూర్తయిన 1 చికిత్సకు బిల్లు వేయండి',
    );
    return '$_temp0';
  }

  @override
  String chairFreeAt(String chair, String time) {
    return '$timeకు $chair ఖాళీగా ఉంటుంది.';
  }

  @override
  String chairFreeAtIn(String chair, String time, int minutes) {
    return '$timeకు $chair ఖాళీగా ఉంటుంది (ఇంకా $minutes నిమి.).';
  }

  @override
  String noFreeSlot(String chair, int minutes) {
    return '$chairలో $minutes నిమిషాల ఖాళీ స్లాట్ లేదు.';
  }

  @override
  String get thisChair => 'ఈ చైర్';

  @override
  String smsPartsBeforePlaceholders(int parts) {
    String _temp0 = intl.Intl.pluralLogic(
      parts,
      locale: localeName,
      other: '$parts SMS భాగాలు',
      one: '1 SMS',
    );
    return 'ప్లేస్‌హోల్డర్లు నింపక ముందు $_temp0; లింకులు, పేర్లతో ఇంకా పొడవవుతుంది.';
  }

  @override
  String get placeholders => 'ప్లేస్‌హోల్డర్లు';

  @override
  String unsentChangesWillBeLost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count మార్పులు ఇంకా పంపలేదు, అవి పోతాయి',
      one: '1 మార్పు ఇంకా పంపలేదు, అది పోతుంది',
    );
    return 'ఆఫ్‌లైన్‌లో చేసిన $_temp0. వీలైతే ముందు ఇంటర్నెట్‌కు కనెక్ట్ అయి, పై బ్యానర్ పోయే వరకు ఆగండి.';
  }

  @override
  String offlineChangesNotSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count మార్పులు సేవ్ కాలేదు',
      one: '1 మార్పు సేవ్ కాలేదు',
    );
    return 'ఆఫ్‌లైన్‌లో చేసిన $_temp0.';
  }

  @override
  String changesSentOnReconnect(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count మార్పులు పంపబడతాయి',
      one: '1 మార్పు పంపబడుతుంది',
    );
    return 'ఇంటర్నెట్ వచ్చాక $_temp0.';
  }

  @override
  String sendingSavedChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'సేవ్ చేసిన $count మార్పులను పంపుతున్నాము…',
      one: 'సేవ్ చేసిన 1 మార్పును పంపుతున్నాము…',
    );
    return '$_temp0';
  }

  @override
  String get setUpYourClinic => 'మీ క్లినిక్‌ను సెటప్ చేయండి';

  @override
  String get tellUsAboutYourClinic => 'మీ క్లినిక్ గురించి చెప్పండి';

  @override
  String get thisTakesAMinuteChairsOpening => 'దీనికి ఒక నిమిషం పడుతుంది. చైర్లు, పని వేళలు, ధరలను తర్వాత సెట్టింగ్స్‌లో మార్చవచ్చు.';

  @override
  String get yourNameEGDrKavya => 'మీ పేరు (ఉదా. Dr. Kavya Rao)';

  @override
  String get required => 'ఇది తప్పనిసరి';

  @override
  String get clinicName => 'క్లినిక్ పేరు';

  @override
  String get branchAreaEGIndiranagar => 'బ్రాంచ్ / ఏరియా (ఉదా. Indiranagar)';

  @override
  String get stateForGst => 'రాష్ట్రం (GST కోసం)';

  @override
  String get invoicePrefix14LettersE => 'ఇన్‌వాయిస్ ప్రిఫిక్స్ (1–4 అక్షరాలు, ఉదా. IND)';

  @override
  String get n14LettersOrDigits => '1–4 ఇంగ్లీష్ అక్షరాలు లేదా అంకెలు';

  @override
  String get createClinic => 'క్లినిక్‌ను క్రియేట్ చేయండి';

  @override
  String get wrongEmailOrPassword => 'ఈమెయిల్ లేదా పాస్‌వర్డ్ తప్పు.';

  @override
  String get confirmYourEmailFirstOpenThe => 'ముందుగా మీ ఈమెయిల్‌ను కన్ఫర్మ్ చేయండి: మేము పంపిన ఈమెయిల్‌లోని లింక్‌ను తెరిచి, తర్వాత సైన్ ఇన్ చేయండి.';

  @override
  String get thereIsAlreadyAnAccountFor => 'ఈ ఈమెయిల్‌తో ఇప్పటికే అకౌంట్ ఉంది. సైన్ ఇన్ చేయండి, లేదా \"పాస్‌వర్డ్ మర్చిపోయారా?\" వాడండి.';

  @override
  String get thatCodeIsWrongOrHas => 'ఆ కోడ్ తప్పు లేదా గడువు ముగిసింది. కొత్త కోడ్ అడగండి.';

  @override
  String get tooManyAttemptsWaitAFew => 'చాలాసార్లు ప్రయత్నించారు. కొన్ని నిమిషాలు ఆగి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get yourAccessHasBeenSwitchedOff => 'మీ యాక్సెస్‌ను ఆఫ్ చేశారు';

  @override
  String get theClinicSwitchedOffYourAccess => 'మీ క్లినిక్ Dantaraలో మీ యాక్సెస్‌ను ఆఫ్ చేసింది. ఇది పొరపాటు అనుకుంటే, క్లినిక్ ఓనర్‌ను అడగండి.';

  @override
  String accountCreatedOpenTheConfirmationLink(Object email) {
    return '$emailకు ఇంకా అకౌంట్ లేకపోతే, దానికి కన్ఫర్మేషన్ లింక్ పంపాము. ఆ లింక్‌ను తెరిచి, తర్వాత ఇక్కడ సైన్ ఇన్ చేయండి. ఇప్పటికే అకౌంట్ ఉంటే, సైన్ ఇన్ చేయండి, లేదా \"పాస్‌వర్డ్ మర్చిపోయారా?\" వాడండి.';
  }

  @override
  String ifHasAnAccountAReset(Object email) {
    return '$emailకు అకౌంట్ ఉంటే, రీసెట్ కోడ్ వస్తుంది.';
  }

  @override
  String get couldNotReachTheServerCheck => 'సర్వర్‌కు కనెక్ట్ కాలేదు. ఇంటర్నెట్ కనెక్షన్ చూసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get enterYourWorkEmail => 'మీ వర్క్ ఈమెయిల్ టైప్ చేయండి';

  @override
  String atLeastCharacters(Object minPasswordLength) {
    return 'కనీసం $minPasswordLength అక్షరాలు';
  }

  @override
  String get signIn => 'సైన్ ఇన్';

  @override
  String get createYourAccount => 'మీ అకౌంట్ క్రియేట్ చేయండి';

  @override
  String get createAccount => 'అకౌంట్ క్రియేట్ చేయండి';

  @override
  String get forgotPassword => 'పాస్‌వర్డ్ మర్చిపోయారు';

  @override
  String get sendResetCode => 'రీసెట్ కోడ్ పంపండి';

  @override
  String get chooseANewPassword => 'కొత్త పాస్‌వర్డ్ ఎంచుకోండి';

  @override
  String get savePasswordAndSignIn => 'పాస్‌వర్డ్ సేవ్ చేసి సైన్ ఇన్ చేయండి';

  @override
  String get dantaraLogo => 'Dantara లోగో';

  @override
  String get workEmail => 'వర్క్ ఈమెయిల్';

  @override
  String get codeFromTheEmail => 'ఈమెయిల్‌లో వచ్చిన కోడ్';

  @override
  String get enterTheCodeFromTheEmail => 'ఈమెయిల్‌లో వచ్చిన కోడ్ టైప్ చేయండి';

  @override
  String get newPassword => 'కొత్త పాస్‌వర్డ్';

  @override
  String get password => 'పాస్‌వర్డ్';

  @override
  String get showPassword => 'పాస్‌వర్డ్ చూపించండి';

  @override
  String get hidePassword => 'పాస్‌వర్డ్ దాచండి';

  @override
  String get enterYourPassword => 'మీ పాస్‌వర్డ్ టైప్ చేయండి';

  @override
  String get typeTheNewPasswordAgain => 'కొత్త పాస్‌వర్డ్‌ను మళ్ళీ టైప్ చేయండి';

  @override
  String get thePasswordsDoNotMatch => 'పాస్‌వర్డ్‌లు ఒకేలా లేవు';

  @override
  String get forgotPasswordQuestion => 'పాస్‌వర్డ్ మర్చిపోయారా?';

  @override
  String get newHereCreateAnAccount => 'కొత్తవారా? అకౌంట్ క్రియేట్ చేయండి';

  @override
  String get backToSignIn => 'సైన్ ఇన్‌కు తిరిగి వెళ్ళండి';

  @override
  String get runYourDentalClinicGrowYour => 'మీ డెంటల్ క్లినిక్‌ను నడపండి, మీ ప్రాక్టీస్‌ను పెంచుకోండి.';

  @override
  String get billing => 'బిల్లింగ్';

  @override
  String get refresh => 'రిఫ్రెష్';

  @override
  String get cashUp => 'క్యాష్-అప్';

  @override
  String get newInvoice => 'కొత్త ఇన్‌వాయిస్';

  @override
  String get noInvoicesYet => 'ఇంకా ఇన్‌వాయిస్‌లు లేవు';

  @override
  String get billCompletedTreatmentFromAPatients => 'పేషెంట్ ప్లాన్‌లో పూర్తయిన చికిత్సకు బిల్లు వేయండి, లేదా కొత్త ఇన్‌వాయిస్ మొదలుపెట్టండి.';

  @override
  String get outstanding => 'రావాల్సిన మొత్తం';

  @override
  String get collectedToday => 'ఈరోజు వసూలు';

  @override
  String get billed => 'బిల్లు వేసినది';

  @override
  String get all => 'అన్నీ';

  @override
  String get due => 'బాకీ';

  @override
  String get paid => 'చెల్లించారు';

  @override
  String get nothingIsDue => 'బాకీ ఏమీ లేదు';

  @override
  String get noPaidInvoicesYet => 'పూర్తిగా చెల్లించిన ఇన్‌వాయిస్‌లు ఇంకా లేవు';

  @override
  String amountDue(Object amount) {
    return '$amount బాకీ';
  }

  @override
  String get unpaid => 'చెల్లించలేదు';

  @override
  String credited(Object amount) {
    return '$amount క్రెడిట్ ఇచ్చారు';
  }

  @override
  String get invoiceActions => 'ఇన్‌వాయిస్ ఆప్షన్లు';

  @override
  String get recordPayment => 'పేమెంట్ నమోదు చేయండి';

  @override
  String get paymentLinkQr => 'పేమెంట్ లింక్ / QR';

  @override
  String get creditNote => 'క్రెడిట్ నోట్';

  @override
  String get printInvoice => 'ఇన్‌వాయిస్ ప్రింట్ చేయండి';

  @override
  String get print => 'ప్రింట్';

  @override
  String get nothingDue => 'బాకీ లేదు';

  @override
  String advanceHeld(Object amount) {
    return 'అడ్వాన్స్ ఉంది: $amount';
  }

  @override
  String get noCompletedTreatmentWaitingToBe => 'బిల్లు వేయాల్సిన పూర్తయిన చికిత్స ఏదీ లేదు.';

  @override
  String doneNotYetBilled(Object count) {
    return 'పూర్తయి బిల్లు వేయాల్సినవి: $count';
  }

  @override
  String get noInvoicesYetSentence => 'ఇంకా ఇన్‌వాయిస్‌లు లేవు.';

  @override
  String get invoices => 'ఇన్‌వాయిస్‌లు';

  @override
  String get payments => 'పేమెంట్లు';

  @override
  String get creditNotes => 'క్రెడిట్ నోట్లు';

  @override
  String get advance => 'అడ్వాన్స్';

  @override
  String get invoice => 'ఇన్‌వాయిస్';

  @override
  String get linkSentNotPaidYet => 'లింక్ పంపారు, ఇంకా చెల్లించలేదు';

  @override
  String get linkCancelledOrExpired => 'లింక్ రద్దయింది లేదా గడువు ముగిసింది';

  @override
  String refunded(Object amount) {
    return '$amount రీఫండ్ చేశారు';
  }

  @override
  String paymentReference(Object reference) {
    return 'రెఫ. $reference';
  }

  @override
  String get paymentActions => 'పేమెంట్ ఆప్షన్లు';

  @override
  String scanToPay(Object amount) {
    return '$amount చెల్లించడానికి స్కాన్ చేయండి';
  }

  @override
  String get close => 'మూసివేయండి';

  @override
  String get paymentLink => 'పేమెంట్ లింక్';

  @override
  String get printReceipt => 'రసీదు ప్రింట్ చేయండి';

  @override
  String get refund => 'రీఫండ్';

  @override
  String get showQr => 'QR చూపించండి';

  @override
  String get sendAgainOnWhatsapp => 'WhatsAppలో మళ్ళీ పంపండి';

  @override
  String get cancelLink => 'లింక్ రద్దు చేయండి';

  @override
  String get enterTheCashCountedInThe => 'డ్రాయర్‌లో లెక్కించిన క్యాష్‌ను టైప్ చేయండి';

  @override
  String get collectionsSoFar => 'ఇప్పటివరకు వసూళ్లు';

  @override
  String closedAt(Object date) {
    return '$dateకు క్లోజ్ చేశారు';
  }

  @override
  String get nothingReceivedOnThisDay => 'ఈ రోజు ఏమీ రాలేదు';

  @override
  String get total => 'మొత్తం';

  @override
  String get cashCounted => 'లెక్కించిన క్యాష్';

  @override
  String get difference => 'తేడా';

  @override
  String get none => 'ఏమీ లేదు';

  @override
  String note(Object note) {
    return 'నోట్: $note';
  }

  @override
  String expectedCashInTheDrawer(Object amount) {
    return 'డ్రాయర్‌లో ఉండాల్సిన క్యాష్: $amount';
  }

  @override
  String get cashCountedRupees => 'లెక్కించిన క్యాష్ (₹)';

  @override
  String get noteNeededIfTheCountDoes => 'నోట్ (లెక్క సరిపోకపోతే తప్పనిసరి)';

  @override
  String get closeTheDay => 'ఈ రోజును క్లోజ్ చేయండి';

  @override
  String get aGstinHas15Characters => 'GSTINలో 15 అక్షరాలు ఉంటాయి.';

  @override
  String get completedTreatment => 'పూర్తయిన చికిత్స';

  @override
  String get nothingDoneIsWaitingToBe => 'పూర్తయి బిల్లు వేయాల్సింది ఏదీ లేదు.';

  @override
  String get otherItems => 'ఇతర ఐటమ్స్';

  @override
  String get remove => 'తీసేయండి';

  @override
  String get addToInvoice => 'ఇన్‌వాయిస్‌కు జోడించండి';

  @override
  String get addItem => 'ఐటమ్ జోడించండి';

  @override
  String get businessCustomerGstin => 'బిజినెస్ కస్టమర్ (GSTIN)';

  @override
  String get customerGstinOptional => 'కస్టమర్ GSTIN (ఐచ్ఛికం)';

  @override
  String placeOfSupply(Object stateLabel) {
    return 'సరఫరా స్థలం (Place of supply): $stateLabel';
  }

  @override
  String get discounts => 'డిస్కౌంట్లు';

  @override
  String get taxableValue => 'పన్ను వర్తించే విలువ';

  @override
  String get exemptFromGst => 'GST మినహాయింపు';

  @override
  String issueDocument(Object title) {
    return '$title జారీ చేయండి';
  }

  @override
  String issueThis(Object title) {
    return 'ఈ $titleను జారీ చేయాలా?';
  }

  @override
  String forIssuedInvoicesCannotBeEdited(Object amount, Object patientName) {
    return '$patientName పేరుతో $amount. జారీ చేసిన ఇన్‌వాయిస్‌లను మార్చడం లేదా తొలగించడం కుదరదు; తప్పులను క్రెడిట్ నోట్‌తో సరిచేస్తారు.';
  }

  @override
  String get back => 'వెనుకకు';

  @override
  String get issueAction => 'జారీ చేయండి';

  @override
  String issued(Object number) {
    return '$number జారీ అయింది';
  }

  @override
  String billedTo(Object amount, Object patientName) {
    return '$patientNameకు $amount బిల్లు వేశారు.';
  }

  @override
  String get doneAction => 'సరే';

  @override
  String get enterTheAmountReceived => 'వచ్చిన మొత్తాన్ని టైప్ చేయండి';

  @override
  String get towards => 'దేనికోసం';

  @override
  String invoiceAmountDue(Object number, Object amount) {
    return '$number · $amount బాకీ';
  }

  @override
  String get advanceNotAgainstAnInvoice => 'అడ్వాన్స్ (ఏ ఇన్‌వాయిస్‌కూ కాదు)';

  @override
  String get amount => 'మొత్తం (₹)';

  @override
  String get upiReferenceUtrOptional => 'UPI రెఫరెన్స్ (UTR), ఐచ్ఛికం';

  @override
  String get referenceOptional => 'రెఫరెన్స్, ఐచ్ఛికం';

  @override
  String get cancel => 'రద్దు';

  @override
  String get record => 'నమోదు చేయండి';

  @override
  String get enterAnAmount => 'మొత్తాన్ని టైప్ చేయండి';

  @override
  String paymentLinkFor(Object number) {
    return 'పేమెంట్ లింక్ · $number';
  }

  @override
  String isDueThePatientPaysBy(Object amount) {
    return '$amount బాకీ ఉంది. పేషెంట్ UPI లేదా కార్డ్‌తో చెల్లిస్తారు; పేమెంట్ దానంతట అదే నమోదవుతుంది.';
  }

  @override
  String get sendItOnWhatsappToo => 'WhatsAppలో కూడా పంపండి';

  @override
  String get createLink => 'లింక్ క్రియేట్ చేయండి';

  @override
  String get linkCopied => 'లింక్ కాపీ అయింది';

  @override
  String get copy => 'కాపీ';

  @override
  String get enterTheAmountToRefund => 'రీఫండ్ చేయాల్సిన మొత్తాన్ని టైప్ చేయండి';

  @override
  String refundPayment(Object methodLabel) {
    return '$methodLabel పేమెంట్ రీఫండ్';
  }

  @override
  String upToCanBeRefunded(Object amount) {
    return 'గరిష్ఠంగా $amount రీఫండ్ చేయవచ్చు.';
  }

  @override
  String get reason => 'కారణం';

  @override
  String get enterTheAmountToCredit => 'క్రెడిట్ ఇవ్వాల్సిన మొత్తాన్ని టైప్ చేయండి';

  @override
  String creditNoteIssued(Object number) {
    return 'క్రెడిట్ నోట్ $number జారీ అయింది';
  }

  @override
  String creditNoteFor(Object number) {
    return 'క్రెడిట్ నోట్ · $number';
  }

  @override
  String get invoicesCannotBeEditedACredit => 'ఇన్‌వాయిస్‌లను మార్చలేము. క్రెడిట్ నోట్ పేషెంట్ చెల్లించాల్సిన మొత్తాన్ని తగ్గిస్తుంది, దానికి వేరే నంబర్ సిరీస్ ఉంటుంది. పేషెంట్ ఇప్పటికే చెల్లించి ఉంటే, డబ్బును కూడా రీఫండ్ చేయండి.';

  @override
  String get forReferenceUseYourImagingSoftware => 'ఇది చూడటానికి మాత్రమే. డయాగ్నోసిస్ కోసం మీ ఇమేజింగ్ సాఫ్ట్‌వేర్ వాడండి.';

  @override
  String get download => 'డౌన్‌లోడ్';

  @override
  String get previous => 'మునుపటిది';

  @override
  String get next => 'తర్వాతది';

  @override
  String positionOf(Object index, Object count) {
    return '$countలో $index';
  }

  @override
  String get thisFileCannotBeShownHere => 'ఈ ఫైల్‌ను ఇక్కడ చూపించలేము';

  @override
  String get thisDeviceCannotReadTheImage => 'ఈ డివైస్ ఈ ఇమేజ్ ఫార్మాట్‌ను చదవలేదు. డౌన్‌లోడ్ చేసి వేరే యాప్‌లో తెరవండి.';

  @override
  String get downloadItAndOpenItIn => 'డౌన్‌లోడ్ చేసి మీ ఇమేజింగ్ సాఫ్ట్‌వేర్‌లో తెరవండి.';

  @override
  String get before => 'ముందు';

  @override
  String get after => 'తర్వాత';

  @override
  String get compare => 'పోల్చండి';

  @override
  String get moveEachImageOnItsOwn => 'ఒక్కో ఇమేజ్‌ను విడిగా కదపండి';

  @override
  String get moveBothImagesTogether => 'రెండు ఇమేజ్‌లను కలిపి కదపండి';

  @override
  String get visitNoteSigned => 'విజిట్ నోట్‌పై సంతకం అయింది.';

  @override
  String get draftSaved => 'డ్రాఫ్ట్ సేవ్ అయింది.';

  @override
  String get signVisitNote => 'విజిట్ నోట్‌పై సంతకం చేయాలా?';

  @override
  String get aSignedNoteBecomesPartOf => 'సంతకం చేసిన నోట్ మెడికల్ రికార్డ్‌లో భాగం అవుతుంది, దాన్ని మార్చలేరు. తర్వాతి సవరణలను అనుబంధ నోట్లుగా జోడిస్తారు.';

  @override
  String get sign => 'సంతకం';

  @override
  String get addAddendum => 'అనుబంధ నోట్ జోడించండి';

  @override
  String get add => 'జోడించండి';

  @override
  String get saveDraft => 'డ్రాఫ్ట్ సేవ్';

  @override
  String get addendum => 'అనుబంధ నోట్';

  @override
  String signedBy(Object dentistName) {
    return 'సంతకం చేసినవారు: $dentistName';
  }

  @override
  String alerts(Object map) {
    return 'అలర్ట్‌లు: $map';
  }

  @override
  String get treatingDentist => 'చికిత్స చేసే డెంటిస్ట్';

  @override
  String get bpMmhg => 'BP (mmHg)';

  @override
  String get chiefComplaint => 'ప్రధాన సమస్య';

  @override
  String get diagnosis => 'డయాగ్నోసిస్';

  @override
  String get clinicalNotesFindings => 'క్లినికల్ నోట్స్ / పరీక్షలో కనిపించినవి';

  @override
  String get treatmentDone => 'చేసిన చికిత్స';

  @override
  String get tickPlannedItemsCompletedInThis => 'ఈ విజిట్‌లో పూర్తయిన ప్లాన్ ఐటమ్స్‌కు టిక్ పెట్టండి:';

  @override
  String get treatmentPerformed => 'చేసిన చికిత్స';

  @override
  String get materialsUsed => 'వాడిన మెటీరియల్స్';

  @override
  String get nextVisitPlan => 'తర్వాతి విజిట్ ప్లాన్';

  @override
  String get prescriptions => 'ప్రిస్క్రిప్షన్లు';

  @override
  String get writePrescription => 'ప్రిస్క్రిప్షన్ రాయండి';

  @override
  String get photosAndXRays => 'ఫోటోలు, ఎక్స్-రేలు';

  @override
  String get attach => 'జత చేయండి';

  @override
  String get addenda => 'అనుబంధ నోట్లు';

  @override
  String get onlyPhotosAndXRayImages => 'ఫోటోలు, ఎక్స్-రే ఇమేజ్‌లను మాత్రమే పోల్చగలరు.';

  @override
  String compareSelected(Object count) {
    return 'పోల్చండి $count/2';
  }

  @override
  String get upload => 'అప్‌లోడ్';

  @override
  String get noFilesYet => 'ఇంకా ఫైళ్లు లేవు';

  @override
  String get photosXRaysScansAndLab => 'ఈ పేషెంట్ ఫోటోలు, ఎక్స్-రేలు, స్కాన్లు, ల్యాబ్ రిపోర్టులు ఇక్కడ ఉంటాయి.';

  @override
  String get anyTooth => 'ఏ పన్నైనా';

  @override
  String tooth(Object fdi) {
    return 'పన్ను $fdi';
  }

  @override
  String get noFilesMatch => 'సరిపోలే ఫైళ్లు లేవు';

  @override
  String get chooseAllOrAnotherTooth => '\"అన్నీ\" లేదా వేరే పన్నును ఎంచుకోండి.';

  @override
  String get brightness => 'బ్రైట్‌నెస్';

  @override
  String get contrast => 'కాంట్రాస్ట్';

  @override
  String get zoomOut => 'జూమ్ అవుట్';

  @override
  String get zoomIn => 'జూమ్ ఇన్';

  @override
  String get brightnessAndContrast => 'బ్రైట్‌నెస్, కాంట్రాస్ట్';

  @override
  String get swapBlackAndWhite => 'నలుపు, తెలుపును మార్చండి';

  @override
  String get rotate => 'తిప్పండి';

  @override
  String get reset => 'రీసెట్';

  @override
  String prescriptionFor(Object fullName) {
    return '$fullName కోసం ప్రిస్క్రిప్షన్';
  }

  @override
  String get quickAdd => 'త్వరగా జోడించండి';

  @override
  String get otherMedicine => 'ఇతర మందు';

  @override
  String medicine(Object value) {
    return 'మందు $value';
  }

  @override
  String get dose => 'డోస్';

  @override
  String get howOften => 'రోజుకు ఎన్నిసార్లు';

  @override
  String get forLabel => 'ఎన్ని రోజులు';

  @override
  String get instructions => 'సూచనలు';

  @override
  String get iHaveReviewedTheseWarningsAnd => 'ఈ హెచ్చరికలను చూశాను, అయినా ఈ మందులు రాయాలనుకుంటున్నాను';

  @override
  String get adviceOptional => 'సలహా (ఐచ్ఛికం)';

  @override
  String get issuePrescription => 'ప్రిస్క్రిప్షన్ జారీ చేయండి';

  @override
  String get takePhoto => 'ఫోటో తీయండి';

  @override
  String get chooseFile => 'ఫైల్ ఎంచుకోండి';

  @override
  String get addFile => 'ఫైల్ జోడించండి';

  @override
  String addFileFor(Object fullName) {
    return '$fullName కోసం ఫైల్ జోడించండి';
  }

  @override
  String get type => 'రకం';

  @override
  String get teethFdiLabel => 'పళ్లు (FDI, ఉదా. 36, 37)';

  @override
  String get hideTeeth => 'పళ్లను దాచండి';

  @override
  String get pickTeeth => 'పళ్లను ఎంచుకోండి';

  @override
  String get caption => 'వివరణ';

  @override
  String notUploaded(Object error) {
    return 'అప్‌లోడ్ కాలేదు. $error';
  }

  @override
  String get uploading => 'అప్‌లోడ్ అవుతోంది…';

  @override
  String get tryAgain => 'మళ్ళీ ప్రయత్నించండి';

  @override
  String get noPreviewForThisFormatCheck => 'ఈ ఫార్మాట్‌కు ప్రివ్యూ లేదు. ఫైల్ పేరు చూడండి.';

  @override
  String get thePickedImage => 'ఎంచుకున్న ఇమేజ్';

  @override
  String get firstPageOfThePickedPdf => 'ఎంచుకున్న PDF మొదటి పేజీ';

  @override
  String get upper => 'పై దవడ';

  @override
  String get lower => 'కింది దవడ';

  @override
  String get forMilkTeethTypeTheNumbers => 'పాల పళ్ల కోసం నంబర్లు టైప్ చేయండి (51 నుంచి 85).';

  @override
  String get newVisitNote => 'కొత్త విజిట్ నోట్';

  @override
  String get noVisitNotesYet => 'ఇంకా విజిట్ నోట్స్ లేవు.';

  @override
  String get startANoteToRecordThe => 'సమస్య, పరీక్షలో కనిపించినవి, చికిత్సను రాయడానికి నోట్ మొదలుపెట్టండి.';

  @override
  String get visit => 'విజిట్';

  @override
  String get prescriptionIssued => 'ప్రిస్క్రిప్షన్ ఇచ్చారు';

  @override
  String get signed => 'సంతకం అయింది';

  @override
  String get draft => 'డ్రాఫ్ట్';

  @override
  String get save => 'సేవ్';

  @override
  String saved(Object safeFileName) {
    return '$safeFileName సేవ్ అయింది';
  }

  @override
  String get theFileCouldNotBeSaved => 'ఫైల్ సేవ్ కాలేదు. మళ్ళీ ప్రయత్నించండి.';

  @override
  String get thePrinterCouldNotBeOpened => 'ప్రింటర్ తెరుచుకోలేదు. ఫైల్‌ను సేవ్ చేసి అక్కడి నుంచి ప్రింట్ చేయండి.';

  @override
  String get booked => 'బుక్ అయింది';

  @override
  String get confirmed => 'కన్ఫర్మ్ అయింది';

  @override
  String get waiting => 'వేచి ఉన్నారు';

  @override
  String get inChair => 'చైర్‌లో ఉన్నారు';

  @override
  String get statusDone => 'పూర్తయింది';

  @override
  String get noShow => 'రాలేదు';

  @override
  String get cancelled => 'రద్దయింది';

  @override
  String get confirm => 'కన్ఫర్మ్ చేయండి';

  @override
  String get arrived => 'వచ్చారు';

  @override
  String get seat => 'చైర్‌లోకి పంపండి';

  @override
  String get complete => 'పూర్తి చేయండి';

  @override
  String get book => 'బుక్ చేయండి';

  @override
  String get youDoNotHavePermissionTo => 'ఇది చేయడానికి మీకు అనుమతి లేదు. క్లినిక్ ఓనర్‌ను అడగండి.';

  @override
  String get theServerCouldNotDoThis => 'సర్వర్ ఇది చేయలేకపోయింది. మళ్ళీ ప్రయత్నించండి, ఇలాగే జరుగుతుంటే క్లినిక్ ఓనర్‌ను అడగండి.';

  @override
  String get somethingWentWrongCheckTheInternet => 'ఏదో సమస్య వచ్చింది. ఇంటర్నెట్ కనెక్షన్ చూసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get cash => 'క్యాష్';

  @override
  String get card => 'కార్డ్';

  @override
  String get bankTransfer => 'బ్యాంక్ ట్రాన్స్‌ఫర్';

  @override
  String get queued => 'క్యూలో ఉంది';

  @override
  String get sent => 'పంపారు';

  @override
  String get delivered => 'చేరింది';

  @override
  String get read => 'చదివారు';

  @override
  String get failed => 'విఫలమైంది';

  @override
  String get notSentNoWhatsappConsent => 'పంపలేదు (WhatsApp సమ్మతి లేదు)';

  @override
  String get notSentThePatientHasNot => 'పంపలేదు: పేషెంట్ WhatsApp మెసేజ్‌లకు అంగీకరించలేదు లేదా STOP అని రిప్లై ఇచ్చారు';

  @override
  String queuedOnWhatsapp(Object what) {
    return '$what WhatsApp క్యూలో ఉంది';
  }

  @override
  String get thisPdfCannotBeShownHere => 'ఈ PDFను ఇక్కడ చూపించలేము';

  @override
  String get itMayBeDamagedOrLocked => 'ఇది పాడై ఉండవచ్చు లేదా పాస్‌వర్డ్‌తో లాక్ అయి ఉండవచ్చు. అయినా ప్రింట్ చేయవచ్చు లేదా సేవ్ చేయవచ్చు.';

  @override
  String get n1Page => '1 పేజీ';

  @override
  String pageOf(Object current, Object count) {
    return 'పేజీ $current / $count';
  }

  @override
  String get thisPageCouldNotBeDrawn => 'ఈ పేజీని చూపించలేకపోయాము.';

  @override
  String removeNamed(Object label) {
    return '$label తీసేయాలా?';
  }

  @override
  String get theFindingIsHiddenFromThe => 'ఇది చార్ట్‌లో కనిపించదు, కానీ రికార్డ్ హిస్టరీలో ఉంటుంది.';

  @override
  String get adult => 'పెద్దవారి పళ్లు';

  @override
  String get mixed => 'మిశ్రమ పళ్లు';

  @override
  String get primary => 'పాల పళ్లు';

  @override
  String get swipeTheChartToSeeAll => 'అన్ని పళ్లను చూడటానికి చార్ట్‌ను పక్కకు జరపండి.';

  @override
  String get findings => 'పరీక్షలో కనిపించినవి';

  @override
  String get tapAToothSurfaceToChart => 'చార్ట్ చేయడానికి పంటి భాగాన్ని తాకండి.';

  @override
  String get removeChartedInError => 'తీసేయండి (పొరపాటున చార్ట్ చేశారు)';

  @override
  String get treatmentPlanned => 'చికిత్స ప్లాన్ చేశారు';

  @override
  String get caries => 'పుచ్చు';

  @override
  String get existingWork => 'ఇప్పటికే చేసిన చికిత్స';

  @override
  String get planned => 'ప్లాన్ చేసినది';

  @override
  String get completed => 'పూర్తయింది';

  @override
  String get missing => 'లేని పన్ను';

  @override
  String get condition => 'పరిస్థితి';

  @override
  String get surfaces => 'పంటి భాగాలు';

  @override
  String get found => 'కనిపించింది';

  @override
  String get planTreatment => 'చికిత్స ప్లాన్ చేయండి';

  @override
  String get doneToday => 'ఈరోజు చేశారు';

  @override
  String get addToTreatmentPlan => 'చికిత్స ప్లాన్‌కు జోడించండి';

  @override
  String get procedure => 'ప్రొసీజర్';

  @override
  String visitNumber(Object value) {
    return 'విజిట్ $value';
  }

  @override
  String get xRaysAndPhotos => 'ఎక్స్-రేలు, ఫోటోలు';

  @override
  String get medicalAlert => 'మెడికల్ అలర్ట్';

  @override
  String get fullName => 'పూర్తి పేరు';

  @override
  String get pleaseUseEnglishLettersBillsAnd => 'దయచేసి ఇంగ్లీష్ అక్షరాలు వాడండి: బిల్లులు, ప్రిస్క్రిప్షన్లలో ఇవి ప్రింట్ కావు.';

  @override
  String get inEnglishLettersThisNamePrints => 'ఇంగ్లీష్ అక్షరాల్లో. ఈ పేరు బిల్లులు, ప్రిస్క్రిప్షన్లపై ప్రింట్ అవుతుంది.';

  @override
  String get enterThePatientsName => 'పేషెంట్ పేరు టైప్ చేయండి';

  @override
  String get patientsLanguage => 'పేషెంట్ భాష';

  @override
  String get forMessagesAndPatientPagesBills => 'మెసేజ్‌లు, పేషెంట్ పేజీల కోసం. బిల్లులు, ప్రిస్క్రిప్షన్లు ఇంగ్లీష్‌లోనే ఉంటాయి.';

  @override
  String get languageForMessagesAndPatientPages => 'మెసేజ్‌లు, పేషెంట్ పేజీల భాష';

  @override
  String get nameOrMobile => 'పేరు లేదా మొబైల్';

  @override
  String get newLabel => 'కొత్త';

  @override
  String get noMatchUseNewToRegister => 'ఎవరూ దొరకలేదు. రిజిస్టర్ చేయడానికి \"కొత్త\" నొక్కండి.';

  @override
  String get newPatient => 'కొత్త పేషెంట్';

  @override
  String get mobile => 'మొబైల్';

  @override
  String get n10DigitMobile => '10 అంకెల మొబైల్';

  @override
  String get patientConsentsToDataProcessing => 'డేటా వినియోగానికి పేషెంట్ సమ్మతించారు';

  @override
  String get whatsappOrSmsMessages => 'WhatsApp లేదా SMS మెసేజ్‌లు';

  @override
  String get register => 'రిజిస్టర్ చేయండి';

  @override
  String get chart => 'చార్ట్';

  @override
  String get visits => 'విజిట్లు';

  @override
  String get treatmentPlan => 'చికిత్స ప్లాన్';

  @override
  String get files => 'ఫైళ్లు';

  @override
  String get bookVisit => 'విజిట్ బుక్ చేయండి';

  @override
  String get agreedToWhatsappSms => 'WhatsApp + SMSకు అంగీకరించారు';

  @override
  String get agreedToWhatsapp => 'WhatsAppకు అంగీకరించారు';

  @override
  String get noConsentToMessages => 'మెసేజ్‌లకు సమ్మతి లేదు';

  @override
  String get patients => 'పేషెంట్లు';

  @override
  String get searchByNamePhoneOrPatient => 'పేరు, ఫోన్ లేదా పేషెంట్ IDతో వెతకండి';

  @override
  String get noPatientsFound => 'పేషెంట్లు ఎవరూ దొరకలేదు.';

  @override
  String get registerYourFirstPatientToGet => 'మొదలుపెట్టడానికి మీ మొదటి పేషెంట్‌ను రిజిస్టర్ చేయండి.';

  @override
  String get checkTheSpellingOrTheLast => 'స్పెల్లింగ్ లేదా మొబైల్ నంబర్ చివరి అంకెలు చూడండి, లేదా కొత్తగా రిజిస్టర్ చేయండి.';

  @override
  String get thePatientMustConsentToData => 'రిజిస్ట్రేషన్‌కు ముందు డేటా వినియోగానికి పేషెంట్ సమ్మతించాలి.';

  @override
  String get registerPatient => 'పేషెంట్‌ను రిజిస్టర్ చేయండి';

  @override
  String get fullNameRequired => 'పూర్తి పేరు *';

  @override
  String get mobileWhatsapp => 'మొబైల్ (WhatsApp) *';

  @override
  String get enterA10DigitIndianMobile => '10 అంకెల భారతీయ మొబైల్ నంబర్ టైప్ చేయండి';

  @override
  String get age => 'వయసు';

  @override
  String get invalid => 'సరైనది కాదు';

  @override
  String get female => 'స్త్రీ';

  @override
  String get male => 'పురుష';

  @override
  String get otherLabel => 'ఇతర';

  @override
  String get medicalAlertsAllergies => 'మెడికల్ అలర్ట్‌లు / అలర్జీలు';

  @override
  String get eGPenicillinAllergyDiabetesBlood => 'ఉదా. పెన్సిలిన్ అలర్జీ, షుగర్, రక్తం పలుచబడే మందులు (కామాతో వేరు చేయండి)';

  @override
  String get consent => 'సమ్మతి';

  @override
  String get dataProcessingRequired => 'డేటా వినియోగం (తప్పనిసరి)';

  @override
  String get whatsappOrSmsMessagesOptional => 'WhatsApp లేదా SMS మెసేజ్‌లు (ఐచ్ఛికం)';

  @override
  String get addProcedure => 'ప్రొసీజర్ జోడించండి';

  @override
  String get nameOrCode => 'పేరు లేదా కోడ్';

  @override
  String minutesCount(Object minutes) {
    return '$minutes నిమి.';
  }

  @override
  String get enterAnAmountInRupees => 'మొత్తాన్ని రూపాయల్లో టైప్ చేయండి';

  @override
  String get enterTheDiscountInRupees => 'డిస్కౌంట్‌ను రూపాయల్లో టైప్ చేయండి';

  @override
  String priceAndMinutes(Object amount, Object chairMinutes) {
    return '$amount · $chairMinutes నిమి.';
  }

  @override
  String get discount => 'డిస్కౌంట్';

  @override
  String get offerAsAnAlternative => 'ప్రత్యామ్నాయంగా ఇవ్వండి';

  @override
  String get thePatientChoosesOneOptionIn => 'ప్రతి సెట్‌లో పేషెంట్ ఒక ఆప్షన్ ఎంచుకుంటారు, ఉదా. రూట్ కెనాల్ + క్రౌన్ లేదా ఇంప్లాంట్.';

  @override
  String get setOfAlternatives => 'ప్రత్యామ్నాయాల సెట్';

  @override
  String get itemsInTheSameSetAre => 'ఒకే సెట్‌లోని ఐటమ్స్ ఒకదానికొకటి ప్రత్యామ్నాయాలు';

  @override
  String option(Object value) {
    return 'ఆప్షన్ $value';
  }

  @override
  String get optionNameShownToThePatient => 'పేషెంట్‌కు కనిపించే ఆప్షన్ పేరు';

  @override
  String get eGSaveTheTooth => 'ఉదా. Save the tooth';

  @override
  String get noPlannedTreatmentYet => 'ఇంకా ప్లాన్ చేసిన చికిత్స లేదు.';

  @override
  String get onTheChartTabTapA => 'చార్ట్ ట్యాబ్‌లో ఒక పన్నును తాకి \"చికిత్స ప్లాన్ చేయండి\" ఎంచుకోండి, లేదా ఇక్కడ ప్రొసీజర్ జోడించండి.';

  @override
  String get startANewPlan => 'కొత్త ప్లాన్ మొదలుపెట్టండి';

  @override
  String get discountOnTheWholePlan => 'మొత్తం ప్లాన్‌పై డిస్కౌంట్';

  @override
  String get sharedAcrossTheTreatmentsInProportion => 'చికిత్సల ధరల నిష్పత్తిలో పంచబడుతుంది';

  @override
  String changedSinceVersionWasShownPresent(Object version) {
    return 'వెర్షన్ $version చూపించిన తర్వాత ప్లాన్ మారింది. పేషెంట్ సంతకం చేసే ముందు మళ్ళీ చూపించండి.';
  }

  @override
  String discountOf(Object amount) {
    return 'డిస్కౌంట్ $amount';
  }

  @override
  String get notAccepted => 'అంగీకరించలేదు';

  @override
  String get totalsUseTheFirstOptionIn => 'ప్రతి ప్రత్యామ్నాయాల సెట్‌లో మొదటి ఆప్షన్‌తో మొత్తాలు లెక్కించాము.';

  @override
  String get subtotal => 'ఉప మొత్తం';

  @override
  String get itemDiscounts => 'ఐటమ్ డిస్కౌంట్లు';

  @override
  String get planDiscount => 'ప్లాన్ డిస్కౌంట్';

  @override
  String get estimatedTotal => 'అంచనా మొత్తం';

  @override
  String get acceptedTotal => 'అంగీకరించిన మొత్తం';

  @override
  String get visitsChairTime => 'విజిట్లు · చైర్ సమయం';

  @override
  String get presentSign => 'చూపించి సంతకం తీసుకోండి';

  @override
  String get printEstimate => 'ఎస్టిమేట్ ప్రింట్ చేయండి';

  @override
  String get printPlan => 'ప్లాన్ ప్రింట్ చేయండి';

  @override
  String get printSignedPlan => 'సంతకం చేసిన ప్లాన్ ప్రింట్ చేయండి';

  @override
  String get sendOnWhatsapp => 'WhatsAppలో పంపండి';

  @override
  String get noWhatsappConsent => 'WhatsApp సమ్మతి లేదు';

  @override
  String shownToPatientV(Object version) {
    return 'పేషెంట్‌కు చూపించారు · v$version';
  }

  @override
  String acceptedV(Object version) {
    return 'అంగీకరించారు · v$version';
  }

  @override
  String acceptedInPartV(Object version) {
    return 'కొంత భాగం అంగీకరించారు · v$version';
  }

  @override
  String declinedV(Object version) {
    return 'తిరస్కరించారు · v$version';
  }

  @override
  String get change => 'మార్చండి';

  @override
  String get recordedThePatientDeclinedThePlan => 'నమోదైంది: పేషెంట్ ప్లాన్‌ను తిరస్కరించారు.';

  @override
  String get planAcceptedInPartAndSigned => 'ప్లాన్‌లో కొంత భాగాన్ని అంగీకరించి సంతకం చేశారు.';

  @override
  String get planAcceptedAndSigned => 'ప్లాన్‌ను అంగీకరించి సంతకం చేశారు.';

  @override
  String get patientDeclinesThePlan => 'పేషెంట్ ప్లాన్‌ను తిరస్కరిస్తున్నారా?';

  @override
  String get thePlanIsClosedAsDeclined => 'ప్లాన్ తిరస్కరించినట్లుగా క్లోజ్ అవుతుంది. తర్వాత కొత్త ప్లాన్ మొదలుపెట్టవచ్చు.';

  @override
  String get recordDecline => 'తిరస్కరణను నమోదు చేయండి';

  @override
  String treatmentPlanFor(Object fullName) {
    return '$fullName కోసం చికిత్స ప్లాన్';
  }

  @override
  String get patientDeclines => 'పేషెంట్ తిరస్కరించారు';

  @override
  String version(Object title, Object version) {
    return '$title · వెర్షన్ $version';
  }

  @override
  String get alreadyDone => 'ఇప్పటికే పూర్తయింది';

  @override
  String chooseOne(Object group) {
    return 'ఒకటి ఎంచుకోండి: $group';
  }

  @override
  String get treatmentYouAreAccepting => 'మీరు అంగీకరిస్తున్న చికిత్స';

  @override
  String get thePlanDiscountIsMoreThan => 'ఎంచుకున్న చికిత్స కంటే ప్లాన్ డిస్కౌంట్ ఎక్కువగా ఉంది. ప్లాన్‌ను సరిచేయమని డెంటిస్ట్‌ను అడగండి.';

  @override
  String get nameOfPatientOrGuardian => 'పేషెంట్ లేదా గార్డియన్ పేరు';

  @override
  String get clearSignature => 'సంతకం చెరిపేయండి';

  @override
  String get tickAtLeastOneTreatmentOr => 'కనీసం ఒక చికిత్సకు టిక్ పెట్టండి, లేదా \"పేషెంట్ తిరస్కరించారు\" నొక్కండి.';

  @override
  String get stillNeededNameAndSignature => 'ఇంకా కావాలి: పేరు, సంతకం.';

  @override
  String get stillNeededName => 'ఇంకా కావాలి: పేరు.';

  @override
  String get stillNeededSignature => 'ఇంకా కావాలి: సంతకం.';

  @override
  String get acceptAndSign => 'అంగీకరించి సంతకం చేయండి';

  @override
  String get acceptSelectedAndSign => 'ఎంచుకున్నవి అంగీకరించి సంతకం చేయండి';

  @override
  String recommended(Object label) {
    return '$label · డాక్టర్ సూచించినది';
  }

  @override
  String itemVisit(Object displayName, Object phase) {
    return '$displayName · విజిట్ $phase';
  }

  @override
  String get reports => 'రిపోర్టులు';

  @override
  String get copyAsCsvForExcelOr => 'CSVగా కాపీ చేయండి (Excel లేదా మీ CA కోసం)';

  @override
  String get reportCopiedAsCsvPasteIt => 'రిపోర్ట్ CSVగా కాపీ అయింది. స్ప్రెడ్‌షీట్‌లో పేస్ట్ చేయండి.';

  @override
  String get thisWeek => 'ఈ వారం';

  @override
  String get thisMonth => 'ఈ నెల';

  @override
  String get last30Days => 'గత 30 రోజులు';

  @override
  String get pickDates => 'తేదీలు ఎంచుకోండి';

  @override
  String get collected => 'వసూలైనది';

  @override
  String get netOfRefunds => 'రీఫండ్‌లు తీసేసిన తర్వాత';

  @override
  String get inThisPeriod => 'ఈ కాలంలో';

  @override
  String get allUnpaidBillsAnyDate => 'చెల్లించని అన్ని బిల్లులు, ఏ తేదీ అయినా';

  @override
  String get planAcceptance => 'ప్లాన్ అంగీకారం';

  @override
  String ofDecided(Object accepted, Object decided) {
    return 'నిర్ణయించిన $decidedలో $accepted';
  }

  @override
  String get appointments => 'అపాయింట్‌మెంట్లు';

  @override
  String seenWalkIns(Object completed, Object walkIns) {
    return '$completed చూశారు · $walkIns వాక్-ఇన్లు';
  }

  @override
  String get noShowRate => 'రాని వారి శాతం';

  @override
  String missedCancelled(Object noShows, Object cancelled) {
    return '$noShows రాలేదు · $cancelled రద్దయ్యాయి';
  }

  @override
  String get chairUtilisation => 'చైర్ వినియోగం';

  @override
  String get bookedOpenChairTime => 'బుక్ అయిన సమయం ÷ అందుబాటులో ఉన్న చైర్ సమయం';

  @override
  String get recallConversion => 'రీకాల్ బుకింగ్ శాతం';

  @override
  String ofBooked(Object booked, Object due) {
    return '$dueలో $booked బుక్ అయ్యాయి';
  }

  @override
  String get revenueByProcedure => 'ప్రొసీజర్ వారీగా ఆదాయం';

  @override
  String get nothingBilledInThisPeriod => 'ఈ కాలంలో బిల్లులు ఏవీ వేయలేదు.';

  @override
  String andMoreInTheCsv(Object count) {
    return 'CSVలో ఇంకా $count ఉన్నాయి';
  }

  @override
  String get collectedByMethod => 'చెల్లింపు పద్ధతి వారీగా వసూలు';

  @override
  String get nothingReceivedInThisPeriod => 'ఈ కాలంలో ఏమీ రాలేదు.';

  @override
  String get chairUtilisationByDay => 'రోజు వారీగా చైర్ వినియోగం';

  @override
  String get theClinicWasClosedAllPeriod => 'ఈ కాలమంతా క్లినిక్ మూసి ఉంది.';

  @override
  String get outstandingByAge => 'ఎంతకాలంగా బాకీ';

  @override
  String get upTo30Days => '30 రోజుల వరకు';

  @override
  String get n3160Days => '31–60 రోజులు';

  @override
  String get n6190Days => '61–90 రోజులు';

  @override
  String get over90Days => '90 రోజులకు పైగా';

  @override
  String get oldestUnpaid => 'పాత బాకీలు';

  @override
  String get treatmentPlans => 'చికిత్స ప్లాన్లు';

  @override
  String get presented => 'చూపించినవి';

  @override
  String get acceptedFullyOrInPart => 'అంగీకరించినవి (పూర్తిగా లేదా కొంత)';

  @override
  String get declined => 'తిరస్కరించినవి';

  @override
  String get waitingForThePatient => 'పేషెంట్ నిర్ణయం కోసం వేచి ఉన్నవి';

  @override
  String get recallsDueInThisPeriod => 'ఈ కాలంలో రావాల్సిన రీకాల్స్';

  @override
  String get recallsDueCount => 'రావాల్సినవి';

  @override
  String get contacted => 'సంప్రదించారు';

  @override
  String get bookedOrSeen => 'బుక్ అయ్యారు లేదా వచ్చారు';

  @override
  String get dismissed => 'తీసేసినవి';

  @override
  String get tipLongPressAnAppointmentOn => 'చిట్కా: అపాయింట్‌మెంట్‌ను మార్చడానికి గ్రిడ్‌లో దాన్ని నొక్కి పట్టుకుని లాగండి.';

  @override
  String get sendAfterCareOnWhatsapp => 'తర్వాత జాగ్రత్తలను WhatsAppలో పంపండి';

  @override
  String get afterCareLink => 'తర్వాత జాగ్రత్తల లింక్';

  @override
  String get openPatient => 'పేషెంట్‌ను తెరవండి';

  @override
  String get cancelAppointment => 'అపాయింట్‌మెంట్ రద్దు చేయండి';

  @override
  String get markNoShow => 'రాలేదని గుర్తించండి';

  @override
  String pickAnotherTime(Object value) {
    return '$value వేరే సమయం ఎంచుకోండి.';
  }

  @override
  String get addToWaitlist => 'వెయిట్‌లిస్ట్‌కు జోడించండి';

  @override
  String get walkIn => 'వాక్-ఇన్';

  @override
  String get bookRecall => 'రీకాల్ బుక్ చేయండి';

  @override
  String get bookAppointment => 'అపాయింట్‌మెంట్ బుక్ చేయండి';

  @override
  String get changePatient => 'పేషెంట్‌ను మార్చండి';

  @override
  String get notDecided => 'ఇంకా నిర్ణయించలేదు';

  @override
  String get length => 'వ్యవధి';

  @override
  String get chair => 'చైర్';

  @override
  String get dentist => 'డెంటిస్ట్';

  @override
  String time(Object date) {
    return 'సమయం · $date';
  }

  @override
  String get changeDay => 'రోజు మార్చండి';

  @override
  String get clinicClosedOnThisDay => 'ఈ రోజు క్లినిక్ మూసి ఉంటుంది.';

  @override
  String get notesOptional => 'నోట్స్ (ఐచ్ఛికం)';

  @override
  String get checkIn => 'చెక్ ఇన్ చేయండి';

  @override
  String get noChair => 'చైర్ లేదు';

  @override
  String get unassigned => 'డెంటిస్ట్‌ను ఎంచుకోలేదు';

  @override
  String theClinicIsClosedAt(Object date) {
    return '$dateకు క్లినిక్ మూసి ఉంటుంది.';
  }

  @override
  String get thatTimeHasPassedUseWalk => 'ఆ సమయం దాటిపోయింది. ఇప్పుడు ఇక్కడ ఉన్న పేషెంట్ల కోసం వాక్-ఇన్ వాడండి.';

  @override
  String doesNotFitInsideClinicHours(Object patientName, Object date) {
    return '$patientName అపాయింట్‌మెంట్ $dateకు పెడితే క్లినిక్ వేళల్లో పట్టదు.';
  }

  @override
  String movedTo(Object patientName, Object name, Object date) {
    return '$patientName అపాయింట్‌మెంట్‌ను $name, $dateకు మార్చారు.';
  }

  @override
  String get theClinicIsClosedOnThis => 'ఈ రోజు క్లినిక్ మూసి ఉంటుంది.';

  @override
  String get openingDaysAreInSettingsChairs => 'క్లినిక్ తెరిచే రోజులు సెట్టింగ్స్ → చైర్లు, పని వేళలులో ఉన్నాయి.';

  @override
  String get preferenceEGEveningsSaturday => 'వీలైన సమయం (ఉదా. సాయంత్రం, శనివారం)';

  @override
  String get nobodyIsWaiting => 'ఎవరూ వేచి లేరు.';

  @override
  String get addPatientsWhoWantAnEarlier => 'ముందు స్లాట్ కావాల్సిన పేషెంట్లను జోడించండి, ఖాళీ అయినప్పుడు బుక్ చేయండి.';

  @override
  String since(Object format) {
    return '$format నుంచి';
  }

  @override
  String get noRecallsDue => 'రావాల్సిన రీకాల్స్ లేవు.';

  @override
  String get overdue => 'గడువు దాటినవి';

  @override
  String get dueThisWeek => 'ఈ వారం రావాల్సినవి';

  @override
  String get later => 'తర్వాత';

  @override
  String get patientsWhoAgreedToWhatsappGet => 'WhatsAppకు అంగీకరించిన పేషెంట్లకు గడువు తేదీకి వారం ముందు రీకాల్ మెసేజ్ దానంతట అదే వెళ్తుంది. ఇప్పుడే పంపవచ్చు, లేదా కాల్ చేసి సంప్రదించినట్లు గుర్తించవచ్చు.';

  @override
  String daysOverdue(Object days) {
    return 'గడువు దాటి $days రోజులు';
  }

  @override
  String get dueToday => 'ఈరోజు రావాలి';

  @override
  String dueInDays(Object days) {
    return 'ఇంకా $days రోజుల్లో రావాలి';
  }

  @override
  String get recall => 'రీకాల్';

  @override
  String get more => 'మరిన్ని';

  @override
  String get markContacted => 'సంప్రదించినట్లు గుర్తించండి';

  @override
  String get dismiss => 'తీసేయండి';

  @override
  String get schedule => 'షెడ్యూల్';

  @override
  String get day => 'రోజు';

  @override
  String get week => 'వారం';

  @override
  String waitlist(Object waiting) {
    return 'వెయిట్‌లిస్ట్$waiting';
  }

  @override
  String recalls(Object recallsDue) {
    return 'రీకాల్స్$recallsDue';
  }

  @override
  String weekOf(Object date) {
    return '$date వారం';
  }

  @override
  String todayDate(Object date) {
    return 'ఈరోజు, $date';
  }

  @override
  String get today => 'ఈరోజు';

  @override
  String get chairs => 'చైర్లు';

  @override
  String get dentists => 'డెంటిస్టులు';

  @override
  String get cancelThisAppointment => 'ఈ అపాయింట్‌మెంట్‌ను రద్దు చేయాలా?';

  @override
  String get markAsNoShow => 'పేషెంట్ రాలేదని గుర్తించాలా?';

  @override
  String onTheChairTimeIsFreed(Object patientName, Object date, Object date2) {
    return '$patientName, $date2 $date. చైర్ సమయం ఖాళీ అవుతుంది, దీన్ని వెనక్కి తీసుకోలేరు.';
  }

  @override
  String get keepAppointment => 'అపాయింట్‌మెంట్‌ను అలాగే ఉంచండి';

  @override
  String appointmentsThisWeek(Object totalLive) {
    return 'ఈ వారం $totalLive అపాయింట్‌మెంట్లు';
  }

  @override
  String get closed => 'సెలవు';

  @override
  String bookedChairs(Object count, Object value) {
    return '$count బుక్ · చైర్లు $value%';
  }

  @override
  String moreCount(Object count) {
    return 'ఇంకా $count';
  }

  @override
  String get auditLog => 'ఆడిట్ లాగ్';

  @override
  String get searchStaffPatientOrChange => 'స్టాఫ్, పేషెంట్ లేదా మార్పును వెతకండి';

  @override
  String get everything => 'అన్నీ';

  @override
  String get entriesCannotBeEditedOrDeleted => 'ఎంట్రీలను మార్చలేరు, తొలగించలేరు. పేషెంట్ రికార్డ్‌ను తెరిచినా ఇక్కడ నమోదవుతుంది.';

  @override
  String get nothingRecordedYet => 'ఇంకా ఏమీ నమోదు కాలేదు.';

  @override
  String get loadOlderEntries => 'పాత ఎంట్రీలను లోడ్ చేయండి';

  @override
  String get system => 'సిస్టమ్';

  @override
  String get invoiceSeriesAndGstin => 'ఇన్‌వాయిస్ సిరీస్, GSTIN';

  @override
  String get billingSettingsSaved => 'బిల్లింగ్ సెట్టింగ్స్ సేవ్ అయ్యాయి';

  @override
  String get dentalTreatmentIsExemptFromGst => 'దంత చికిత్సకు GST మినహాయింపు ఉంది, అందుకే చాలా క్లినిక్‌లు రిజిస్టర్ కావు. వైటెనింగ్ లేదా ప్రోడక్టుల వంటి పన్ను వర్తించే వాటికి బిల్లు వేయడానికి మాత్రమే GSTIN కావాలి. ప్రతి ప్రొసీజర్ GST సెట్టింగ్‌ను మీ CAతో నిర్ధారించుకోండి.';

  @override
  String get clinicGstin => 'క్లినిక్ GSTIN';

  @override
  String get leaveEmptyIfNotRegistered => 'రిజిస్టర్ కాకపోతే ఖాళీగా వదిలేయండి';

  @override
  String get stateOfTheClinic => 'క్లినిక్ ఉన్న రాష్ట్రం';

  @override
  String get invoicePrefix => 'ఇన్‌వాయిస్ ప్రిఫిక్స్';

  @override
  String firstInvoiceThisYear(Object example) {
    return 'ఈ సంవత్సరం మొదటి ఇన్‌వాయిస్: $example';
  }

  @override
  String get numbersRunInSequenceForEach => 'ప్రతి ఆర్థిక సంవత్సరంలో (ఏప్రిల్–మార్చి) నంబర్లు వరుసగా వస్తాయి, మళ్ళీ వాడరు. ప్రిఫిక్స్‌ను ఆర్థిక సంవత్సరం మొదట్లో మాత్రమే మార్చండి.';

  @override
  String get mon => 'సోమ';

  @override
  String get tue => 'మంగళ';

  @override
  String get wed => 'బుధ';

  @override
  String get thu => 'గురు';

  @override
  String get fri => 'శుక్ర';

  @override
  String get sat => 'శని';

  @override
  String get sun => 'ఆది';

  @override
  String get chairsAndOpeningHours => 'చైర్లు, పని వేళలు';

  @override
  String get onlyManagersChangeThese => 'ఓనర్ లేదా మేనేజర్ మాత్రమే వీటిని మార్చగలరు.';

  @override
  String get addChair => 'చైర్ జోడించండి';

  @override
  String get eachChairIsAColumnIn => 'షెడ్యూల్‌లో ఒక్కో చైర్‌కు ఒక్కో కాలమ్ ఉంటుంది. రిపోర్టుల్లో ఒక్కో యాక్టివ్ చైర్ సమయాన్ని లెక్కిస్తారు.';

  @override
  String get retiredKeptForPastAppointments => 'వాడకంలో లేదు: పాత అపాయింట్‌మెంట్ల కోసం ఉంచాము';

  @override
  String get rename => 'పేరు మార్చండి';

  @override
  String get retire => 'వాడకం ఆపండి';

  @override
  String get bringBack => 'మళ్ళీ వాడండి';

  @override
  String get renameChair => 'చైర్ పేరు మార్చండి';

  @override
  String get name => 'పేరు';

  @override
  String get openingHoursSaved => 'పని వేళలు సేవ్ అయ్యాయి.';

  @override
  String get openingHours => 'పని వేళలు';

  @override
  String get bookingsMustFitInsideASession => 'బుకింగ్‌లు ఒక సెషన్ లోపలే ఉండాలి. వేళలు మార్చినా ఇప్పటికే ఉన్న అపాయింట్‌మెంట్లు మారవు.';

  @override
  String get openOn => 'తెరిచే రోజులు';

  @override
  String get sessions => 'సెషన్లు';

  @override
  String get morning => 'ఉదయం';

  @override
  String get evening => 'సాయంత్రం';

  @override
  String session(Object value) {
    return 'సెషన్ $value';
  }

  @override
  String get removeSession => 'సెషన్ తీసేయండి';

  @override
  String get addSession => 'సెషన్ జోడించండి';

  @override
  String get bookingSlots => 'బుకింగ్ స్లాట్లు';

  @override
  String get saveHours => 'వేళలు సేవ్ చేయండి';

  @override
  String get undoChanges => 'మార్పులను రద్దు చేయండి';

  @override
  String get whatsappAndSmsMessages => 'WhatsApp, SMS మెసేజ్‌లు';

  @override
  String get patientsGetTheseOnlyIfThey => 'మెసేజ్‌లకు అంగీకరించి, STOP అని రిప్లై ఇవ్వని పేషెంట్లకు మాత్రమే ఇవి వెళ్తాయి. రిమైండర్లు విజిట్‌కు ముందు రోజు, రెండు గంటల ముందు వెళ్తాయి; రీకాల్స్ గడువుకు వారం ముందు వెళ్తాయి. WhatsApp మెసేజ్ చేరకపోతే, ఆ మెసేజ్‌కు SMS టెంప్లేట్ ఉండి, SMS గురించి చెప్పే కొత్త సమ్మతికి పేషెంట్ అంగీకరించి ఉంటే, SMS వెళ్తుంది.';

  @override
  String switchAMessageOnOnlyAfter(Object language) {
    return '$language భాషలోని ఈ మెసేజ్‌ను అదే టెంప్లేట్ పేరుతో WhatsApp ఆమోదించిన తర్వాతే ఆన్ చేయండి. అప్పటివరకు ఈ పేషెంట్లకు ఇంగ్లీష్ మెసేజ్ వెళ్తుంది. ఈ భాషలో ఒక SMS భాగంలో 160కి బదులు సుమారు 70 అక్షరాలే పడతాయి, కాబట్టి ఖర్చు ఎక్కువ.';
  }

  @override
  String get edit => 'మార్చండి';

  @override
  String get recentMessages => 'ఇటీవలి మెసేజ్‌లు';

  @override
  String get nothingSentYet => 'ఇంకా ఏమీ పంపలేదు.';

  @override
  String get smsAsWhatsappFailed => 'SMS (WhatsApp విఫలమైంది)';

  @override
  String get approvedWhatsappTemplateName => 'ఆమోదించిన WhatsApp టెంప్లేట్ పేరు';

  @override
  String get whatsappWordingExactlyAsApproved => 'WhatsApp మెసేజ్, ఆమోదించినట్లే';

  @override
  String get smsWhenWhatsappFails => 'WhatsApp విఫలమైతే SMS';

  @override
  String get registerThisWordingOnDltThrough => 'ఈ మెసేజ్‌ను MSG91 ద్వారా DLTలో రిజిస్టర్ చేయండి (ప్రతి ప్లేస్‌హోల్డర్‌ను ##name##గా రాయండి), తర్వాత MSG91 ఇచ్చిన టెంప్లేట్ idని పేస్ట్ చేయండి. ఈ మెసేజ్‌కు SMS వద్దనుకుంటే idని ఖాళీగా వదిలేయండి.';

  @override
  String get msg91TemplateId => 'MSG91 టెంప్లేట్ id';

  @override
  String get notSetUp => 'సెటప్ చేయలేదు';

  @override
  String get smsWordingExactlyAsRegistered => 'SMS మెసేజ్, రిజిస్టర్ చేసినట్లే';

  @override
  String get procedureCatalogue => 'ప్రొసీజర్ల జాబితా';

  @override
  String get gstExempt => 'GST మినహాయింపు';

  @override
  String recallAfterDays(Object followUpDays) {
    return 'రీకాల్ $followUpDays రోజులు';
  }

  @override
  String get newProcedure => 'కొత్త ప్రొసీజర్';

  @override
  String get code => 'కోడ్';

  @override
  String get n28Letters => '2–8 ఇంగ్లీష్ అక్షరాలు';

  @override
  String get price => 'ధర';

  @override
  String get enterAPrice => 'ధర టైప్ చేయండి';

  @override
  String get chairTime => 'చైర్ సమయం';

  @override
  String get atLeast5 => 'కనీసం 5';

  @override
  String get category => 'కేటగిరీ';

  @override
  String get recallAfter => 'రీకాల్ గడువు';

  @override
  String get exemptHealthcare => 'మినహాయింపు (వైద్య సేవ)';

  @override
  String get sacHsn => 'SAC / HSN';

  @override
  String get n48Digits => '4–8 అంకెలు';

  @override
  String get afterCareForThePatient => 'పేషెంట్ కోసం తర్వాత జాగ్రత్తలు';

  @override
  String get oneInstructionPerLine => 'ఒక్కో లైన్‌లో ఒక సూచన';

  @override
  String get shownOnThePatientDocumentsPage => 'విజిట్ పూర్తయిన తర్వాత పేషెంట్ పత్రాల పేజీలో కనిపిస్తుంది.';

  @override
  String get teluguForPatients => 'పేషెంట్ల కోసం తెలుగు';

  @override
  String get notWrittenPatientsSeeEnglish => 'రాయలేదు: పేషెంట్లకు ఇంగ్లీష్ కనిపిస్తుంది';

  @override
  String get shownToPatientsWhoReadTelugu => 'తెలుగు చదివే పేషెంట్లకు కనిపిస్తుంది';

  @override
  String get draftPatientsSeeEnglishUntilIt => 'డ్రాఫ్ట్: సరిచూసే వరకు పేషెంట్లకు ఇంగ్లీష్ కనిపిస్తుంది';

  @override
  String get nameInTelugu => 'తెలుగులో పేరు';

  @override
  String get theEnglishNameIsShownBeneath => 'దీని కింద ఇంగ్లీష్ పేరు కనిపిస్తుంది. బిల్లులు ఇంగ్లీష్‌లోనే ఉంటాయి.';

  @override
  String get afterCareInTelugu => 'తెలుగులో తర్వాత జాగ్రత్తలు';

  @override
  String get checkedShowToPatients => 'సరిచూశాము: పేషెంట్లకు చూపించండి';

  @override
  String get turnsOffWhenTheEnglishName => 'ఇంగ్లీష్ పేరు లేదా తర్వాత జాగ్రత్తలు మారితే ఇది ఆఫ్ అవుతుంది.';

  @override
  String get doneOnASpecificTooth => 'ఒక నిర్దిష్ట పన్నుకు చేస్తారు';

  @override
  String get confirmGstTreatmentWithYourCa => 'GST వర్తింపును మీ CAతో నిర్ధారించుకోండి. దంత చికిత్సకు సాధారణంగా మినహాయింపు ఉంటుంది; అందం కోసం చేసే పనికి సాధారణంగా పన్ను ఉంటుంది.';

  @override
  String get settings => 'సెట్టింగ్స్';

  @override
  String get pricesChairTimeGstAndRecall => 'ధరలు, చైర్ సమయం, GST, రీకాల్ వ్యవధి';

  @override
  String get staffAndRoles => 'స్టాఫ్, రోల్స్';

  @override
  String get invitePeopleAndChooseWhatThey => 'స్టాఫ్‌ను ఆహ్వానించి, వారు ఏమి చేయగలరో ఎంచుకోండి';

  @override
  String get chairsSessionsSlotLengthAndClosed => 'చైర్లు, సెషన్లు, స్లాట్ వ్యవధి, సెలవు రోజులు';

  @override
  String get templatesSmsFallbackRemindersAndWhat => 'టెంప్లేట్లు, SMS ప్రత్యామ్నాయం, రిమైండర్లు, పంపిన మెసేజ్‌లు';

  @override
  String get gstRegistrationStateAndInvoiceNumbering => 'GST రిజిస్ట్రేషన్, రాష్ట్రం, ఇన్‌వాయిస్ నంబర్లు';

  @override
  String get whoChangedOrOpenedWhatAnd => 'ఎవరు, ఎప్పుడు, ఏమి మార్చారు లేదా తెరిచారు';

  @override
  String get signOut => 'సైన్ అవుట్';

  @override
  String get removesClinicDataSavedOnThis => 'ఈ డివైస్‌లో సేవ్ అయిన క్లినిక్ డేటాను తీసేస్తుంది';

  @override
  String nameRemovesClinicData(Object name) {
    return '$name · ఈ డివైస్‌లో సేవ్ అయిన క్లినిక్ డేటాను తీసేస్తుంది';
  }

  @override
  String get signOutQuestion => 'సైన్ అవుట్ చేయాలా?';

  @override
  String get patientDataSavedOnThisDevice => 'ఆఫ్‌లైన్ కోసం ఈ డివైస్‌లో సేవ్ చేసిన పేషెంట్ డేటా తొలగించబడుతుంది.';

  @override
  String get staySignedIn => 'సైన్ ఇన్‌లోనే ఉండండి';

  @override
  String get signOutAndDiscard => 'సైన్ అవుట్ చేసి మార్పులు వదిలేయండి';

  @override
  String get invitationReady => 'ఆహ్వానం సిద్ధంగా ఉంది';

  @override
  String askToInstallDantaraOrOpen(Object name, Object email, Object roleLabel, Object format) {
    return 'Dantaraను ఇన్‌స్టాల్ చేసి లేదా బ్రౌజర్‌లో తెరిచి, $emailతో సైన్ ఇన్ చేయమని $nameకు చెప్పండి. మొదటిసారి సైన్ ఇన్ చేసినప్పుడు వారు $roleLabelగా చేరతారు. ఈ ఆహ్వానం $format వరకు పనిచేస్తుంది.';
  }

  @override
  String get ok => 'సరే';

  @override
  String get cancelInvitationQuestion => 'ఆహ్వానాన్ని రద్దు చేయాలా?';

  @override
  String willNoLongerBeAbleTo(Object email) {
    return '$email ఇకపై సైన్ ఇన్ చేసి చేరలేరు.';
  }

  @override
  String get keep => 'అలాగే ఉంచండి';

  @override
  String get cancelInvitation => 'ఆహ్వానాన్ని రద్దు చేయండి';

  @override
  String get invite => 'ఆహ్వానించండి';

  @override
  String registrationShort(Object registrationNumber) {
    return 'రిజి. $registrationNumber';
  }

  @override
  String get you => 'మీరు';

  @override
  String get onlyManagersChangeStaff => 'ఓనర్ లేదా మేనేజర్ మాత్రమే స్టాఫ్ వివరాలు మార్చగలరు.';

  @override
  String team(Object count) {
    return 'టీమ్ ($count)';
  }

  @override
  String get waitingToJoin => 'చేరాల్సినవారు';

  @override
  String get expiredInviteAgain => 'గడువు ముగిసింది, మళ్ళీ ఆహ్వానించండి';

  @override
  String until(Object format) {
    return '$format వరకు';
  }

  @override
  String get switchedOff => 'ఆఫ్ చేసినవారు';

  @override
  String get theyCannotSignInTheirNotes => 'వారు సైన్ ఇన్ చేయలేరు. వారి నోట్స్, బిల్లులు, హిస్టరీ అలాగే ఉంటాయి.';

  @override
  String get role => 'రోల్';

  @override
  String get inviteToTheClinic => 'క్లినిక్‌కు ఆహ్వానించండి';

  @override
  String get emailTheySignInWith => 'వారు సైన్ ఇన్ చేసే ఈమెయిల్';

  @override
  String get nameShownInTheApp => 'యాప్‌లో కనిపించే పేరు';

  @override
  String get eGDrAnuVarghese => 'ఉదా. Dr. Anu Varghese';

  @override
  String get dentalCouncilRegistrationNoOptional => 'డెంటల్ కౌన్సిల్ రిజిస్ట్రేషన్ నం. (ఐచ్ఛికం)';

  @override
  String get printedOnPrescriptions => 'ప్రిస్క్రిప్షన్లపై ప్రింట్ అవుతుంది';

  @override
  String get yourDetails => 'మీ వివరాలు';

  @override
  String get dentalCouncilRegistrationNo => 'డెంటల్ కౌన్సిల్ రిజిస్ట్రేషన్ నం.';

  @override
  String get canSignIn => 'సైన్ ఇన్ చేయవచ్చు';

  @override
  String get active => 'యాక్టివ్';

  @override
  String get switchedOffTheirRecordsStay => 'ఆఫ్ చేశారు: వారి రికార్డులు అలాగే ఉంటాయి';

  @override
  String get youCannotChangeYourOwnRole => 'మీరు మీ రోల్‌ను మార్చుకోలేరు, మిమ్మల్ని మీరు ఆఫ్ చేసుకోలేరు.';

  @override
  String get onlyAnOwnerCanChangeAn => 'ఓనర్ వివరాలను ఓనర్ మాత్రమే మార్చగలరు.';

  @override
  String get findPatient => 'పేషెంట్‌ను వెతకండి';

  @override
  String get demoModeSampleDataOnlyNothing => 'డెమో మోడ్: నమూనా డేటా మాత్రమే, ఏదీ సేవ్ కాదు.';

  @override
  String get notSaved => 'సేవ్ కాలేదు';

  @override
  String get details => 'వివరాలు';

  @override
  String offlineShowingSavedCopies(Object waiting) {
    return 'ఆఫ్‌లైన్: సేవ్ చేసిన కాపీలు చూపిస్తున్నాము.$waiting';
  }

  @override
  String get tryNow => 'ఇప్పుడే ప్రయత్నించండి';

  @override
  String get comingUp => 'రాబోయేవి';

  @override
  String get now => 'ఇప్పుడు';

  @override
  String get finished => 'పూర్తయినవి';

  @override
  String get showAllVisits => 'అన్ని విజిట్లు చూపించండి';

  @override
  String get noAppointmentsToday => 'ఈరోజు అపాయింట్‌మెంట్లు లేవు';

  @override
  String get nobodyHereRightNow => 'ఇప్పుడు ఇక్కడ ఎవరూ లేరు';

  @override
  String get bookAVisitOrCheckIn => 'విజిట్ బుక్ చేయండి, లేదా నేరుగా వచ్చిన పేషెంట్‌ను చెక్ ఇన్ చేయండి.';

  @override
  String minLate(Object late) {
    return '$late నిమి. ఆలస్యం';
  }

  @override
  String get bill => 'బిల్లు';

  @override
  String get findingFound => 'కనిపించింది';

  @override
  String get findingDone => 'పూర్తయింది';

  @override
  String get toTime => '–';

  @override
  String get couldNotLoad => 'ఇది లోడ్ కాలేదు';

  @override
  String get aDentist => 'డెంటిస్ట్';

  @override
  String get billedTag => 'బిల్లు వేశారు';

  @override
  String get noSms => 'SMS లేదు';

  @override
  String get minutesShort => 'నిమి.';

  @override
  String get daysWord => 'రోజులు';

  @override
  String get noneWord => 'ఏమీ లేదు';

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ఐటమ్స్',
      one: '1 ఐటమ్',
    );
    return '$_temp0';
  }

  @override
  String get appLanguage => 'భాష';

  @override
  String get appLanguageHelp => 'ఈ డివైస్‌లో స్టాఫ్ యాప్ కోసం. బిల్లులు, ప్రిస్క్రిప్షన్లు ఇంగ్లీష్‌లోనే ఉంటాయి.';

  @override
  String get appearance => 'స్క్రీన్ థీమ్';

  @override
  String get appearanceHelp => 'ఈ డివైస్‌లో స్క్రీన్ లైట్‌గా లేదా డార్క్‌గా ఉండాలో ఎంచుకోండి. ప్రింట్ చేసే డాక్యుమెంట్లు తెల్లగానే ఉంటాయి.';

  @override
  String get appearanceDevice => 'డివైస్ లాగా';

  @override
  String get appearanceLight => 'లైట్';

  @override
  String get appearanceDark => 'డార్క్';

  @override
  String onlyDentistCanSign(String dentistName) {
    return '$dentistName మాత్రమే ఈ నోట్‌పై సంతకం చేయగలరు. వారి కోసం డ్రాఫ్ట్‌గా సేవ్ చేయండి.';
  }

  @override
  String get chooseDentistToSign => 'చికిత్స చేసే డెంటిస్ట్‌ను ఎంచుకోండి. వారు మాత్రమే ఈ నోట్‌పై సంతకం చేయగలరు.';

  @override
  String get clinicalRecordsNotForRole => 'మీ రోల్‌తో విజిట్ నోట్స్ తెరవలేరు. డెంటిస్ట్‌ను లేదా క్లినిక్ ఓనర్‌ను అడగండి.';

  @override
  String get consentSee => 'సమ్మతిని చూడండి లేదా మార్చండి';

  @override
  String get consentDataTitle => 'ఆరోగ్య సమాచారం వాడకం';

  @override
  String get consentMessagesTitle => 'WhatsApp, SMS మెసేజ్‌లు';

  @override
  String get consentPlanTitle => 'ట్రీట్‌మెంట్ ప్లాన్';

  @override
  String consentAgreedOn(String date) {
    return '$dateన అంగీకరించారు';
  }

  @override
  String consentWithdrawnOn(String date) {
    return '$dateన వెనక్కి తీసుకున్నారు';
  }

  @override
  String get consentNotGiven => 'అంగీకరించలేదు';

  @override
  String get consentWithdraw => 'సమ్మతి వెనక్కి తీసుకోండి';

  @override
  String get consentWithdrawQuestion => 'సమ్మతిని వెనక్కి తీసుకోవాలా?';

  @override
  String get consentWithdrawMessagesEffect => 'ఈ పేషెంట్‌కు రిమైండర్లు, బిల్లులు, ఇతర మెసేజ్‌లు ఇప్పుడే ఆగిపోతాయి.';

  @override
  String get consentWithdrawDataEffect => 'మెసేజ్‌లు కూడా ఆగిపోతాయి. పాత రికార్డులు అలాగే ఉంటాయి, ఎందుకంటే చట్టం ప్రకారం క్లినిక్ వాటిని ఉంచాల్సి రావచ్చు. పేషెంట్ మళ్ళీ అంగీకరించే వరకు కొత్త ఆరోగ్య సమాచారం చేర్చవద్దు.';

  @override
  String get consentRecord => 'సమ్మతి నమోదు చేయండి';

  @override
  String get consentReadToPatient => 'దీన్ని పేషెంట్‌ను చదవమనండి, లేదా వారికి చదివి వినిపించండి.';

  @override
  String get consentPatientAgrees => 'పేషెంట్ అంగీకరించారు';

  @override
  String get consentHistory => 'పాత రికార్డులు';

  @override
  String get consentWithdrawnBanner => 'ఈ పేషెంట్ సమ్మతిని వెనక్కి తీసుకున్నారు. వారు మళ్ళీ అంగీకరించే వరకు కొత్త ఆరోగ్య సమాచారం చేర్చవద్దు.';

  @override
  String get keepThisTabOpen => 'అప్పటి వరకు ఈ ట్యాబ్‌ను మూసివేయవద్దు.';

  @override
  String pageNotFound(String address) {
    return 'పేజీ దొరకలేదు: $address';
  }

  @override
  String get newVisit => 'కొత్త విజిట్';

  @override
  String ageYears(Object age) {
    return '$age ఏళ్లు';
  }

  @override
  String get genderFemale => 'స్త్రీ';

  @override
  String get genderMale => 'పురుష';

  @override
  String get genderOther => 'ఇతర';

  @override
  String get genderUndisclosed => 'చెప్పలేదు';

  @override
  String get signHere => 'ఇక్కడ సంతకం చేయండి';

  @override
  String get clinicDetails => 'క్లినిక్ వివరాలు';

  @override
  String get clinicDetailsHelp => 'బిల్లులు, ప్రిస్క్రిప్షన్లపై ప్రింట్ అయ్యే పేరు, అడ్రస్, ఫోన్ నంబర్';

  @override
  String get clinicDetailsMissing => 'అడ్రస్, ఫోన్ నంబర్ చేర్చండి. అప్పటి వరకు బిల్లులపై అవి ప్రింట్ కావు.';

  @override
  String get clinicDetailsIntro => 'ఇవి బిల్లులు, రసీదులు, ప్లాన్లు, ప్రిస్క్రిప్షన్ల పైభాగంలో ప్రింట్ అవుతాయి. మెసేజ్‌లలో, పేషెంట్ పేజీలలో పేరు, ఫోన్ నంబర్ కనిపిస్తాయి. ఇంగ్లీష్ అక్షరాలు వాడండి.';

  @override
  String get branchOrArea => 'బ్రాంచ్ లేదా ఏరియా';

  @override
  String get clinicAddress => 'అడ్రస్';

  @override
  String get clinicPhone => 'ఫోన్ నంబర్';

  @override
  String get clinicPhoneHelp => 'పేషెంట్లు ఈ నంబర్‌కు కాల్ చేస్తారు. ల్యాండ్‌లైన్ అయితే ఏరియా కోడ్ కూడా చేర్చండి.';

  @override
  String get onlyOwnerRenamesClinic => 'దీన్ని ఓనర్ మాత్రమే మార్చగలరు.';

  @override
  String get clinicDetailsSaved => 'క్లినిక్ వివరాలు సేవ్ అయ్యాయి';

  @override
  String get clinicDetailsOldBills => 'మళ్ళీ ప్రింట్ చేసే పాత బిల్లులు, ప్రిస్క్రిప్షన్లపై కూడా కొత్త వివరాలు వస్తాయి.';

  @override
  String get twoStep => 'రెండు దశల సైన్-ఇన్';

  @override
  String get twoStepOnHelp => 'ఆన్‌లో ఉంది. సైన్ ఇన్ చేసిన ప్రతిసారి మీ ఫోన్‌లోని కోడ్ కావాలి.';

  @override
  String get twoStepOffHelp => 'ఆఫ్‌లో ఉంది. పాస్‌వర్డ్ దొంగిలిస్తే చాలు, పేషెంట్ రికార్డులు తెరవవచ్చు.';

  @override
  String get twoStepCodeTitle => 'మీ ఫోన్‌లోని కోడ్ ఎంటర్ చేయండి';

  @override
  String get twoStepCodeHelp => 'మీ ఆథెంటికేటర్ యాప్ తెరిచి, Dantara కోసం కనిపించే 6 అంకెలు టైప్ చేయండి.';

  @override
  String get twoStepCodeSavesPassword => 'దీంతో మీ కొత్త పాస్‌వర్డ్ కూడా సేవ్ అవుతుంది.';

  @override
  String get twoStepCode => '6 అంకెల కోడ్';

  @override
  String get twoStepEnterSix => '6 అంకెలు ఎంటర్ చేయండి';

  @override
  String get twoStepWrongCode => 'ఆ కోడ్ పనిచేయలేదు. తర్వాతి కోడ్ కోసం ఆగండి. మీ ఫోన్ టైమ్ ఆటోమేటిక్‌గా సెట్ అయ్యేలా ఉందో చూడండి.';

  @override
  String get twoStepLostPhone => 'ఫోన్ పోయిందా? మీ కోసం రెండు దశల సైన్-ఇన్‌ను రీసెట్ చేయమని క్లినిక్ ఓనర్‌ను అడగండి.';

  @override
  String get twoStepContinue => 'కొనసాగించండి';

  @override
  String get twoStepSessionEnded => 'ఈ సైన్-ఇన్ ముగిసింది. సైన్ అవుట్ చేసి, మళ్ళీ సైన్ ఇన్ చేయండి.';

  @override
  String get twoStepNeeded => 'మీ ఫోన్‌లోని కోడ్‌తో సైన్-ఇన్ పూర్తి చేసి, మళ్ళీ ప్రయత్నించండి.';

  @override
  String get twoStepSetUpTitle => 'రెండు దశల సైన్-ఇన్ సెట్ చేయండి';

  @override
  String get twoStepRequiredIntro => 'మీ క్లినిక్‌లో అందరూ రెండు దశల సైన్-ఇన్ వాడాలి. దీనికి సుమారు రెండు నిమిషాలు పడుతుంది. మీ ఫోన్ దగ్గర ఉంచుకోండి.';

  @override
  String get twoStepInstall => '1. మీ ఫోన్‌లో Google Authenticator లేదా Microsoft Authenticator లాంటి ఆథెంటికేటర్ యాప్ ఇన్‌స్టాల్ చేయండి.';

  @override
  String get twoStepScan => '2. ఆ యాప్‌లో కొత్త అకౌంట్ చేర్చి, ఈ కోడ్‌ను స్కాన్ చేయండి.';

  @override
  String get twoStepKeyHelp => 'Dantara ఇదే ఫోన్‌లో వాడుతున్నారా? ఆ యాప్‌లో సెటప్ కీ టైప్ చేసే ఆప్షన్ ఎంచుకుని, ఈ కీని ఎంటర్ చేయండి. దీన్ని ఎవరితోనూ పంచుకోకండి.';

  @override
  String get twoStepQrLabel => 'ఆథెంటికేటర్ యాప్ కోసం QR కోడ్';

  @override
  String get twoStepKeyCopied => 'సెటప్ కీ కాపీ అయింది';

  @override
  String get twoStepType => '3. ఆ యాప్ చూపే 6 అంకెలు టైప్ చేయండి.';

  @override
  String get twoStepTurnOn => 'ఆన్ చేయండి';

  @override
  String get twoStepOtherDevices => 'మీ ఇతర డివైస్‌లు సైన్ అవుట్ అవుతాయి. అవి ఇంకా పంపని మార్పులు పోతాయి. వాటిలో ఏదైనా ఆఫ్‌లైన్‌లో ఉంటే, ముందు దాని మార్పులు వెళ్లనివ్వండి.';

  @override
  String get twoStepIsOn => 'రెండు దశల సైన్-ఇన్ ఆన్ అయింది';

  @override
  String get twoStepYours => 'మీ సైన్-ఇన్';

  @override
  String twoStepAuthenticator(Object date) {
    return '$dateన చేర్చిన ఆథెంటికేటర్';
  }

  @override
  String get twoStepAddAnother => 'రెండో ఫోన్ చేర్చండి';

  @override
  String get twoStepAddAnotherHelp => 'రెండో ఫోన్ ఉంటే, మొదటిది పోయినా సైన్ ఇన్ చేయవచ్చు. క్లినిక్‌లో ఒక్కరే ఓనర్ అయితే ఇది తప్పనిసరిగా ఉండాలి.';

  @override
  String get twoStepRemoveQuestion => 'ఈ ఆథెంటికేటర్‌ను తీసేయాలా?';

  @override
  String get twoStepRemoveLast => 'దీని తర్వాత మీ పాస్‌వర్డ్ ఒక్కటే ఉంటే పేషెంట్ రికార్డులు తెరవవచ్చు.';

  @override
  String get twoStepRemoveOne => 'ఆ ఫోన్‌లోని కోడ్‌లు ఇక పనిచేయవు.';

  @override
  String get twoStepCannotRemove => 'మీ క్లినిక్‌లో రెండు దశల సైన్-ఇన్ తప్పనిసరి. కాబట్టి దీన్ని తీసే ముందు మరో ఫోన్ చేర్చండి.';

  @override
  String get twoStepEveryone => 'క్లినిక్‌లో అందరూ';

  @override
  String get twoStepRequire => 'స్టాఫ్ అందరికీ తప్పనిసరి చేయండి';

  @override
  String get twoStepRequireHelp => 'సెట్ చేసుకోని స్టాఫ్, పని కొనసాగించే ముందు దాన్ని సెట్ చేసుకోవాలి.';

  @override
  String get twoStepYourselfFirst => 'ముందు మీ కోసం సెట్ చేసుకోండి.';

  @override
  String get twoStepRequireQuestion => 'రెండు దశల సైన్-ఇన్ తప్పనిసరి చేయాలా?';

  @override
  String twoStepRequireNow(Object names) {
    return 'వీరు సెట్ చేసుకునే వరకు పని ఆగిపోతుంది, కాబట్టి రద్దీ లేని సమయం ఎంచుకోండి: $names.';
  }

  @override
  String get twoStepRequireReady => 'అందరూ ఇప్పటికే సెట్ చేసుకున్నారు.';

  @override
  String get twoStepRequireAction => 'తప్పనిసరి చేయండి';

  @override
  String get twoStepStaffOn => 'ఆన్';

  @override
  String get twoStepStaffOff => 'సెట్ చేసుకోలేదు';

  @override
  String get twoStepReset => 'రీసెట్';

  @override
  String twoStepResetQuestion(Object name) {
    return '$name కోసం రెండు దశల సైన్-ఇన్ రీసెట్ చేయాలా?';
  }

  @override
  String get twoStepResetHelp => 'వారితో మాట్లాడి, ఫోన్ పోయిందని నిర్ధారించుకున్నాకే ఇది చేయండి. వారు అన్ని చోట్లా సైన్ అవుట్ అవుతారు. మళ్ళీ సెట్ చేసుకునే వరకు పాస్‌వర్డ్ ఒక్కటే సరిపోతుంది. వారి డివైస్‌లు పంపని మార్పులు పోతాయి.';

  @override
  String twoStepResetDone(Object name) {
    return '$name ఇప్పుడు పాస్‌వర్డ్‌తో సైన్ ఇన్ చేసి, మళ్ళీ సెట్ చేసుకోవచ్చు.';
  }

  @override
  String get moreActions => 'మరిన్ని';

  @override
  String get recordARequest => 'రిక్వెస్ట్ నమోదు చేయండి';

  @override
  String get recordARequestHelp => 'పేషెంట్ వారి రికార్డుల కాపీ, సవరణ, డేటా తొలగింపు అడిగినా లేదా ఫిర్యాదు చేసినా, సమయానికి జవాబు ఇవ్వడానికి ఇక్కడ నమోదు చేయండి.';

  @override
  String get requestKindCopy => 'వారి రికార్డుల కాపీ';

  @override
  String get requestKindCorrection => 'సవరణ';

  @override
  String get requestKindWithdrawConsent => 'సమ్మతి ఉపసంహరణ';

  @override
  String get requestKindDeletion => 'వారి డేటా తొలగింపు';

  @override
  String get requestKindComplaint => 'ఫిర్యాదు';

  @override
  String get requestKindOther => 'ఇంకేదైనా';

  @override
  String get whatDidTheyAskFor => 'వారు ఏమి అడిగారు?';

  @override
  String get requestDetails => 'వివరాలు (ఐచ్ఛికం)';

  @override
  String receivedOn(Object date) {
    return '$dateన అందింది';
  }

  @override
  String get changeDate => 'తేదీ మార్చండి';

  @override
  String requestDueBy(Object date) {
    return '$date లోపు జవాబు ఇవ్వాలి';
  }

  @override
  String requestRecorded(Object date) {
    return 'రిక్వెస్ట్ నమోదైంది. $date లోపు జవాబు ఇవ్వాలి.';
  }

  @override
  String get patientRequests => 'పేషెంట్ల రిక్వెస్ట్‌లు';

  @override
  String get patientRequestsHelp => 'రికార్డులు, సవరణలు, తొలగింపు రిక్వెస్ట్‌లు, ఫిర్యాదులు — ప్రతిదాని గడువు తేదీతో';

  @override
  String get noRequestsYet => 'ఏ రిక్వెస్ట్‌లూ నమోదు కాలేదు. పేషెంట్ పేజీలో \'మరిన్ని\' నుండి నమోదు చేయండి.';

  @override
  String dueOn(Object date) {
    return 'గడువు $date';
  }

  @override
  String get requestDueToday => 'ఈ రోజే గడువు';

  @override
  String overdueSince(Object date) {
    return '$date నుండి గడువు దాటింది';
  }

  @override
  String get requestDone => 'పూర్తయింది';

  @override
  String get requestRefused => 'తిరస్కరించారు';

  @override
  String requestReceivedBy(Object date, Object name) {
    return '$dateన అందింది · నమోదు చేసినవారు $name';
  }

  @override
  String requestClosedBy(Object status, Object date, Object name) {
    return '$dateన $name — $status';
  }

  @override
  String get closeRequest => 'రిక్వెస్ట్ మూసివేయండి';

  @override
  String get whatWasDone => 'ఏమి చేశారు, లేదా ఎందుకు తిరస్కరించారు';

  @override
  String get sayWhatWasDone => 'ఏమి చేశారో రాయండి.';

  @override
  String get deletionNotYetHelp => 'Dantara ఇంకా రికార్డులను తొలగించదు. మెడికల్, టాక్స్ రికార్డులను సాధారణంగా కొన్ని సంవత్సరాలు ఉంచాలి: ఎంతకాలమో మీ లాయర్‌తో నిర్ణయించి, Dantara అడ్మినిస్ట్రేటర్‌ను అడగండి. అప్పటి వరకు ఏమి ఉంచుతాం, ఎందుకు అని పేషెంట్‌కు చెప్పండి.';

  @override
  String get copyRequestHelp => 'కాపీ తయారు చేయడానికి పేషెంట్ పేజీలో \'పేషెంట్ డేటా ఎక్స్‌పోర్ట్\' వాడండి.';

  @override
  String get exportPatientData => 'పేషెంట్ డేటా ఎక్స్‌పోర్ట్';

  @override
  String exportPatientDataTitle(Object name) {
    return '$name డేటా ఎక్స్‌పోర్ట్ చేయాలా?';
  }

  @override
  String get exportPatientDataBody => 'ఈ పేషెంట్ గురించి క్లినిక్ దగ్గర ఉన్న అన్నీ — వివరాలు, విజిట్ నోట్స్, ప్రిస్క్రిప్షన్లు, ప్లాన్లు, బిల్లులు, X-rayలు, ఇతర ఫైళ్లు — ఒకే ZIP ఫైల్‌గా తయారవుతాయి. పేషెంట్‌కు గానీ, వారు రాతపూర్వకంగా అనుమతించిన వారికి గానీ మాత్రమే ఇవ్వండి. ఈ ఎక్స్‌పోర్ట్ ఆడిట్ లాగ్‌లో నమోదవుతుంది.';

  @override
  String get export => 'ఎక్స్‌పోర్ట్';

  @override
  String get preparingExport => 'ఎక్స్‌పోర్ట్ తయారవుతోంది…';

  @override
  String get exportFailed => 'ఎక్స్‌పోర్ట్ తయారు కాలేదు. కనెక్షన్ చూసి మళ్ళీ ప్రయత్నించండి.';

  @override
  String get accountsTitle => 'WhatsApp, SMS, పేమెంట్ అకౌంట్లు';

  @override
  String get accountsTileHelp => 'ఈ క్లినిక్ సొంత WhatsApp నంబర్, SMS సెండర్, Razorpay అకౌంట్';

  @override
  String get accountsIntro => 'మెసేజ్‌లు ఈ క్లినిక్ సొంత WhatsApp నంబర్ నుండి వెళ్తాయి, ఆన్‌లైన్ పేమెంట్లు దీని సొంత Razorpay అకౌంట్‌లోకి వస్తాయి. కీలు ఎన్‌క్రిప్ట్ చేసి దాచబడతాయి; ఓనర్‌తో సహా ఎవరూ వాటిని మళ్ళీ చూడలేరు. కీ మార్చడానికి కొత్తది టైప్ చేయండి.';

  @override
  String get accountsOnlyOwner => 'వీటిని ఓనర్ మాత్రమే మార్చగలరు.';

  @override
  String get whatsappAccount => 'WhatsApp అకౌంట్';

  @override
  String get smsAccount => 'SMS అకౌంట్ (MSG91)';

  @override
  String get razorpayAccount => 'Razorpay ఆన్‌లైన్ పేమెంట్లు';

  @override
  String get accountSetUp => 'సెటప్ అయింది';

  @override
  String get accountNotSetUp => 'సెటప్ కాలేదు';

  @override
  String accountKeysChanged(Object date) {
    return 'కీలు చివరిగా మార్చింది $date';
  }

  @override
  String get whatsappAccountHelp => 'రిమైండర్లు, పేషెంట్ పేజీ లింకులు, వన్-టైమ్ కోడ్‌లు. Meta లో: ఫోన్ నంబర్ ID, టోకెన్ కోసం WhatsApp → API Setup; యాప్ సీక్రెట్ కోసం App settings → Basic.';

  @override
  String get smsAccountHelp => 'WhatsApp పేషెంట్‌ను చేరలేనప్పుడు వాడతారు. ఐచ్ఛికం.';

  @override
  String get razorpayAccountHelp => 'బిల్లులకు పేమెంట్ లింకులు, ఈ క్లినిక్ బ్యాంక్ అకౌంట్‌లోకి. Razorpay లో: Account & Settings → API keys. ఐచ్ఛికం.';

  @override
  String get phoneNumberId => 'ఫోన్ నంబర్ ID';

  @override
  String get codeTemplateName => 'వన్-టైమ్ కోడ్ టెంప్లేట్ పేరు';

  @override
  String get accessToken => 'యాక్సెస్ టోకెన్';

  @override
  String get appSecret => 'యాప్ సీక్రెట్';

  @override
  String get smsAuthKey => 'MSG91 ఆథ్ కీ (auth key)';

  @override
  String get smsCodeTemplateId => 'వన్-టైమ్ కోడ్‌లకు MSG91 టెంప్లేట్ ID (ఐచ్ఛికం)';

  @override
  String get razorpayKeyId => 'కీ ID (Key ID)';

  @override
  String get razorpayKeySecret => 'కీ సీక్రెట్ (Key secret)';

  @override
  String get razorpayWebhookSecret => 'వెబ్‌హుక్ సీక్రెట్ (Webhook secret)';

  @override
  String get keySavedLeaveEmpty => 'సేవ్ అయింది. అదే ఉంచాలంటే ఖాళీగా వదిలేయండి.';

  @override
  String get codeLanguagesApproved => 'కోడ్ టెంప్లేట్‌ను Meta ఆమోదించిన భాషలు';

  @override
  String get codeLanguagesHelp => 'Meta ఆమోదించిన తర్వాతే భాషను ఎంచుకోండి. మిగతా భాషల పేషెంట్లకు కోడ్ ఇంగ్లీష్‌లో వెళ్తుంది.';

  @override
  String get webhookAddress => 'వెబ్‌హుక్ అడ్రస్';

  @override
  String get webhookVerifyToken => 'వెరిఫై టోకెన్';

  @override
  String get whatsappWebhookHelp => 'Meta లో WhatsApp → Configuration లో ఈ అడ్రస్, వెరిఫై టోకెన్ జోడించి, messages కు సబ్‌స్క్రైబ్ చేయండి. ఇది లేకపోతే డెలివరీ అప్‌డేట్లు, STOP లాంటి జవాబులు అందవు.';

  @override
  String get razorpayWebhookHelp => 'Razorpay లో ఈ అడ్రస్, పైన ఉన్న webhook secret తో వెబ్‌హుక్ జోడించండి: payment_link.paid, payment_link.expired, payment_link.cancelled. ఇది లేకపోతే ఆన్‌లైన్ పేమెంట్లు నమోదు కావు.';

  @override
  String copiedText(Object what) {
    return '$what కాపీ అయింది';
  }

  @override
  String accountSaved(Object name) {
    return '$name సేవ్ అయింది';
  }

  @override
  String accountRemoved(Object name) {
    return '$name తీసేశారు';
  }

  @override
  String removeAccountTitle(Object name) {
    return '$name అకౌంట్ తీసేయాలా?';
  }

  @override
  String get removeAccountBody => 'దీని కీలు తొలగించబడతాయి. మళ్ళీ జోడించే వరకు దీని ద్వారా ఏమీ పంపబడదు, అందదు.';
}
