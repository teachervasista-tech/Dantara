// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'strings.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String cashCountShort(String amount) {
    return 'The count is short by $amount. Add a note saying why before closing.';
  }

  @override
  String cashCountOver(String amount) {
    return 'The count is over by $amount. Add a note saying why before closing.';
  }

  @override
  String paymentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments.',
      one: '1 payment.',
    );
    return '$_temp0';
  }

  @override
  String paymentAndRefundCount(int payments, int refunds) {
    String _temp0 = intl.Intl.pluralLogic(
      payments,
      locale: localeName,
      other: '$payments payments',
      one: '1 payment',
    );
    String _temp1 = intl.Intl.pluralLogic(
      refunds,
      locale: localeName,
      other: '$refunds refunds',
      one: '1 refund',
    );
    return '$_temp0, $_temp1.';
  }

  @override
  String get onlyCashIsCountedHere => 'Card, UPI and payment-link totals are checked against the bank and Razorpay settlements; only cash is counted here.';

  @override
  String addendumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count addenda',
      one: '1 addendum',
    );
    return '$_temp0';
  }

  @override
  String billDoneTreatments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bill $count done treatments',
      one: 'Bill 1 done treatment',
    );
    return '$_temp0';
  }

  @override
  String chairFreeAt(String chair, String time) {
    return '$chair is free at $time.';
  }

  @override
  String chairFreeAtIn(String chair, String time, int minutes) {
    return '$chair is free at $time (in $minutes min).';
  }

  @override
  String noFreeSlot(String chair, int minutes) {
    return 'No free slot in $chair for $minutes min.';
  }

  @override
  String get thisChair => 'this chair';

  @override
  String smsPartsBeforePlaceholders(int parts) {
    String _temp0 = intl.Intl.pluralLogic(
      parts,
      locale: localeName,
      other: '$parts SMS parts',
      one: '1 SMS',
    );
    return '$_temp0 before placeholders are filled in; links and names make it longer.';
  }

  @override
  String get placeholders => 'Placeholders';

  @override
  String unsentChangesWillBeLost(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes made offline have',
      one: '1 change made offline has',
    );
    return '$_temp0 not been sent yet and will be lost. Reconnect and wait for the banner to clear first if you can.';
  }

  @override
  String offlineChangesNotSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes made offline could not be saved.',
      one: '1 change made offline could not be saved.',
    );
    return '$_temp0';
  }

  @override
  String changesSentOnReconnect(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes will be sent when you reconnect.',
      one: '1 change will be sent when you reconnect.',
    );
    return '$_temp0';
  }

  @override
  String sendingSavedChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sending $count saved changes…',
      one: 'Sending 1 saved change…',
    );
    return '$_temp0';
  }

  @override
  String get setUpYourClinic => 'Set up your clinic';

  @override
  String get tellUsAboutYourClinic => 'Tell us about your clinic';

  @override
  String get thisTakesAMinuteChairsOpening => 'This takes a minute. Chairs, opening hours and prices can be changed later in Settings.';

  @override
  String get yourNameEGDrKavya => 'Your name (e.g. Dr. Kavya Rao)';

  @override
  String get required => 'Required';

  @override
  String get clinicName => 'Clinic name';

  @override
  String get branchAreaEGIndiranagar => 'Branch / area (e.g. Indiranagar)';

  @override
  String get stateForGst => 'State (for GST)';

  @override
  String get invoicePrefix14LettersE => 'Invoice prefix (1–4 letters, e.g. IND)';

  @override
  String get n14LettersOrDigits => '1–4 letters or digits';

  @override
  String get createClinic => 'Create clinic';

  @override
  String get wrongEmailOrPassword => 'Wrong email or password.';

  @override
  String get confirmYourEmailFirstOpenThe => 'Confirm your email first: open the link in the email we sent you, then sign in.';

  @override
  String get thereIsAlreadyAnAccountFor => 'There is already an account for this email. Sign in, or use \"Forgot password?\".';

  @override
  String get thatCodeIsWrongOrHas => 'That code is wrong or has expired. Ask for a new one.';

  @override
  String get tooManyAttemptsWaitAFew => 'Too many attempts. Wait a few minutes and try again.';

  @override
  String get yourAccessHasBeenSwitchedOff => 'Your access has been switched off';

  @override
  String get theClinicSwitchedOffYourAccess => 'Your clinic has switched off your access to Dantara. Ask the clinic\'s owner if this is a mistake.';

  @override
  String accountCreatedOpenTheConfirmationLink(Object email) {
    return 'We emailed a confirmation link to $email if it has no account yet. Open it, then sign in here. Already have an account? Sign in, or use \"Forgot password?\".';
  }

  @override
  String ifHasAnAccountAReset(Object email) {
    return 'If $email has an account, a reset code is on its way.';
  }

  @override
  String get couldNotReachTheServerCheck => 'Could not reach the server. Check the internet connection and try again.';

  @override
  String get enterYourWorkEmail => 'Enter your work email';

  @override
  String atLeastCharacters(Object minPasswordLength) {
    return 'At least $minPasswordLength characters';
  }

  @override
  String get signIn => 'Sign in';

  @override
  String get createYourAccount => 'Create your account';

  @override
  String get createAccount => 'Create account';

  @override
  String get forgotPassword => 'Forgot password';

  @override
  String get sendResetCode => 'Send reset code';

  @override
  String get chooseANewPassword => 'Choose a new password';

  @override
  String get savePasswordAndSignIn => 'Save password and sign in';

  @override
  String get dantaraLogo => 'Dantara logo';

  @override
  String get workEmail => 'Work email';

  @override
  String get codeFromTheEmail => 'Code from the email';

  @override
  String get enterTheCodeFromTheEmail => 'Enter the code from the email';

  @override
  String get newPassword => 'New password';

  @override
  String get password => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get enterYourPassword => 'Enter your password';

  @override
  String get typeTheNewPasswordAgain => 'Type the new password again';

  @override
  String get thePasswordsDoNotMatch => 'The passwords do not match';

  @override
  String get forgotPasswordQuestion => 'Forgot password?';

  @override
  String get newHereCreateAnAccount => 'New here? Create an account';

  @override
  String get backToSignIn => 'Back to sign in';

  @override
  String get runYourDentalClinicGrowYour => 'Run your dental clinic, grow your practice.';

  @override
  String get billing => 'Billing';

  @override
  String get refresh => 'Refresh';

  @override
  String get cashUp => 'Cash-up';

  @override
  String get newInvoice => 'New invoice';

  @override
  String get noInvoicesYet => 'No invoices yet';

  @override
  String get billCompletedTreatmentFromAPatients => 'Bill completed treatment from a patient\'s plan, or start a new invoice.';

  @override
  String get outstanding => 'Outstanding';

  @override
  String get collectedToday => 'Collected today';

  @override
  String get billed => 'Billed';

  @override
  String get all => 'All';

  @override
  String get due => 'Due';

  @override
  String get paid => 'Paid';

  @override
  String get nothingIsDue => 'Nothing is due';

  @override
  String get noPaidInvoicesYet => 'No paid invoices yet';

  @override
  String amountDue(Object amount) {
    return '$amount due';
  }

  @override
  String get unpaid => 'Unpaid';

  @override
  String credited(Object amount) {
    return 'credited $amount';
  }

  @override
  String get invoiceActions => 'Invoice actions';

  @override
  String get recordPayment => 'Record payment';

  @override
  String get paymentLinkQr => 'Payment link / QR';

  @override
  String get creditNote => 'Credit note';

  @override
  String get printInvoice => 'Print invoice';

  @override
  String get print => 'Print';

  @override
  String get nothingDue => 'Nothing due';

  @override
  String advanceHeld(Object amount) {
    return 'Advance held $amount';
  }

  @override
  String get noCompletedTreatmentWaitingToBe => 'No completed treatment waiting to be billed.';

  @override
  String doneNotYetBilled(Object count) {
    return '$count done, not yet billed';
  }

  @override
  String get noInvoicesYetSentence => 'No invoices yet.';

  @override
  String get invoices => 'Invoices';

  @override
  String get payments => 'Payments';

  @override
  String get creditNotes => 'Credit notes';

  @override
  String get advance => 'Advance';

  @override
  String get invoice => 'Invoice';

  @override
  String get linkSentNotPaidYet => 'Link sent, not paid yet';

  @override
  String get linkCancelledOrExpired => 'Link cancelled or expired';

  @override
  String refunded(Object amount) {
    return 'Refunded $amount';
  }

  @override
  String paymentReference(Object reference) {
    return 'ref $reference';
  }

  @override
  String get paymentActions => 'Payment actions';

  @override
  String scanToPay(Object amount) {
    return 'Scan to pay $amount';
  }

  @override
  String get close => 'Close';

  @override
  String get paymentLink => 'Payment link';

  @override
  String get printReceipt => 'Print receipt';

  @override
  String get refund => 'Refund';

  @override
  String get showQr => 'Show QR';

  @override
  String get sendAgainOnWhatsapp => 'Send again on WhatsApp';

  @override
  String get cancelLink => 'Cancel link';

  @override
  String get enterTheCashCountedInThe => 'Enter the cash counted in the drawer';

  @override
  String get collectionsSoFar => 'Collections so far';

  @override
  String closedAt(Object date) {
    return 'Closed at $date';
  }

  @override
  String get nothingReceivedOnThisDay => 'Nothing received on this day';

  @override
  String get total => 'Total';

  @override
  String get cashCounted => 'Cash counted';

  @override
  String get difference => 'Difference';

  @override
  String get none => 'None';

  @override
  String note(Object note) {
    return 'Note: $note';
  }

  @override
  String expectedCashInTheDrawer(Object amount) {
    return 'Expected cash in the drawer: $amount';
  }

  @override
  String get cashCountedRupees => 'Cash counted (₹)';

  @override
  String get noteNeededIfTheCountDoes => 'Note (needed if the count does not match)';

  @override
  String get closeTheDay => 'Close the day';

  @override
  String get aGstinHas15Characters => 'A GSTIN has 15 characters.';

  @override
  String get completedTreatment => 'Completed treatment';

  @override
  String get nothingDoneIsWaitingToBe => 'Nothing done is waiting to be billed.';

  @override
  String get otherItems => 'Other items';

  @override
  String get remove => 'Remove';

  @override
  String get addToInvoice => 'Add to invoice';

  @override
  String get addItem => 'Add item';

  @override
  String get businessCustomerGstin => 'Business customer (GSTIN)';

  @override
  String get customerGstinOptional => 'Customer GSTIN (optional)';

  @override
  String placeOfSupply(Object stateLabel) {
    return 'Place of supply $stateLabel';
  }

  @override
  String get discounts => 'Discounts';

  @override
  String get taxableValue => 'Taxable value';

  @override
  String get exemptFromGst => 'Exempt from GST';

  @override
  String issueDocument(Object title) {
    return 'Issue $title';
  }

  @override
  String issueThis(Object title) {
    return 'Issue this $title?';
  }

  @override
  String forIssuedInvoicesCannotBeEdited(Object amount, Object patientName) {
    return '$amount for $patientName. Issued invoices cannot be edited or deleted; mistakes are corrected with a credit note.';
  }

  @override
  String get back => 'Back';

  @override
  String get issueAction => 'Issue';

  @override
  String issued(Object number) {
    return '$number issued';
  }

  @override
  String billedTo(Object amount, Object patientName) {
    return '$amount billed to $patientName.';
  }

  @override
  String get doneAction => 'Done';

  @override
  String get enterTheAmountReceived => 'Enter the amount received';

  @override
  String get towards => 'Towards';

  @override
  String invoiceAmountDue(Object number, Object amount) {
    return '$number · $amount due';
  }

  @override
  String get advanceNotAgainstAnInvoice => 'Advance (not against an invoice)';

  @override
  String get amount => 'Amount (₹)';

  @override
  String get upiReferenceUtrOptional => 'UPI reference (UTR), optional';

  @override
  String get referenceOptional => 'Reference, optional';

  @override
  String get cancel => 'Cancel';

  @override
  String get record => 'Record';

  @override
  String get enterAnAmount => 'Enter an amount';

  @override
  String paymentLinkFor(Object number) {
    return 'Payment link · $number';
  }

  @override
  String isDueThePatientPaysBy(Object amount) {
    return '$amount is due. The patient pays by UPI or card; the payment is recorded automatically.';
  }

  @override
  String get sendItOnWhatsappToo => 'Send it on WhatsApp too';

  @override
  String get createLink => 'Create link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get copy => 'Copy';

  @override
  String get enterTheAmountToRefund => 'Enter the amount to refund';

  @override
  String refundPayment(Object methodLabel) {
    return 'Refund $methodLabel payment';
  }

  @override
  String upToCanBeRefunded(Object amount) {
    return 'Up to $amount can be refunded.';
  }

  @override
  String get reason => 'Reason';

  @override
  String get enterTheAmountToCredit => 'Enter the amount to credit';

  @override
  String creditNoteIssued(Object number) {
    return 'Credit note $number issued';
  }

  @override
  String creditNoteFor(Object number) {
    return 'Credit note · $number';
  }

  @override
  String get invoicesCannotBeEditedACredit => 'Invoices cannot be edited. A credit note reduces what the patient owes and is numbered in its own series. If the patient has already paid, refund the money as well.';

  @override
  String get forReferenceUseYourImagingSoftware => 'For reference. Use your imaging software for diagnosis.';

  @override
  String get download => 'Download';

  @override
  String get previous => 'Previous';

  @override
  String get next => 'Next';

  @override
  String positionOf(Object index, Object count) {
    return '$index of $count';
  }

  @override
  String get thisFileCannotBeShownHere => 'This file cannot be shown here';

  @override
  String get thisDeviceCannotReadTheImage => 'This device cannot read the image format. Download it to open it in another app.';

  @override
  String get downloadItAndOpenItIn => 'Download it and open it in your imaging software.';

  @override
  String get before => 'Before';

  @override
  String get after => 'After';

  @override
  String get compare => 'Compare';

  @override
  String get moveEachImageOnItsOwn => 'Move each image on its own';

  @override
  String get moveBothImagesTogether => 'Move both images together';

  @override
  String get visitNoteSigned => 'Visit note signed.';

  @override
  String get draftSaved => 'Draft saved.';

  @override
  String get signVisitNote => 'Sign visit note?';

  @override
  String get aSignedNoteBecomesPartOf => 'A signed note becomes part of the medical record and cannot be edited. Later corrections are added as addenda.';

  @override
  String get sign => 'Sign';

  @override
  String get addAddendum => 'Add addendum';

  @override
  String get add => 'Add';

  @override
  String get saveDraft => 'Save draft';

  @override
  String get addendum => 'Addendum';

  @override
  String signedBy(Object dentistName) {
    return 'Signed by $dentistName';
  }

  @override
  String alerts(Object map) {
    return 'Alerts: $map';
  }

  @override
  String get treatingDentist => 'Treating dentist';

  @override
  String get bpMmhg => 'BP (mmHg)';

  @override
  String get chiefComplaint => 'Chief complaint';

  @override
  String get diagnosis => 'Diagnosis';

  @override
  String get clinicalNotesFindings => 'Clinical notes / findings';

  @override
  String get treatmentDone => 'Treatment done';

  @override
  String get tickPlannedItemsCompletedInThis => 'Tick planned items completed in this visit:';

  @override
  String get treatmentPerformed => 'Treatment performed';

  @override
  String get materialsUsed => 'Materials used';

  @override
  String get nextVisitPlan => 'Next visit plan';

  @override
  String get prescriptions => 'Prescriptions';

  @override
  String get writePrescription => 'Write prescription';

  @override
  String get photosAndXRays => 'Photos and X-rays';

  @override
  String get attach => 'Attach';

  @override
  String get addenda => 'Addenda';

  @override
  String get onlyPhotosAndXRayImages => 'Only photos and X-ray images can be compared.';

  @override
  String compareSelected(Object count) {
    return 'Compare $count/2';
  }

  @override
  String get upload => 'Upload';

  @override
  String get noFilesYet => 'No files yet';

  @override
  String get photosXRaysScansAndLab => 'Photos, X-rays, scans and lab reports for this patient will be here.';

  @override
  String get anyTooth => 'Any tooth';

  @override
  String tooth(Object fdi) {
    return 'Tooth $fdi';
  }

  @override
  String get noFilesMatch => 'No files match';

  @override
  String get chooseAllOrAnotherTooth => 'Choose All or another tooth.';

  @override
  String get brightness => 'Brightness';

  @override
  String get contrast => 'Contrast';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get brightnessAndContrast => 'Brightness and contrast';

  @override
  String get swapBlackAndWhite => 'Swap black and white';

  @override
  String get rotate => 'Rotate';

  @override
  String get reset => 'Reset';

  @override
  String prescriptionFor(Object fullName) {
    return 'Prescription for $fullName';
  }

  @override
  String get quickAdd => 'Quick add';

  @override
  String get otherMedicine => 'Other medicine';

  @override
  String medicine(Object value) {
    return 'Medicine $value';
  }

  @override
  String get dose => 'Dose';

  @override
  String get howOften => 'How often';

  @override
  String get forLabel => 'For';

  @override
  String get instructions => 'Instructions';

  @override
  String get iHaveReviewedTheseWarningsAnd => 'I have reviewed these warnings and want to prescribe anyway';

  @override
  String get adviceOptional => 'Advice (optional)';

  @override
  String get issuePrescription => 'Issue prescription';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFile => 'Choose file';

  @override
  String get addFile => 'Add file';

  @override
  String addFileFor(Object fullName) {
    return 'Add file for $fullName';
  }

  @override
  String get type => 'Type';

  @override
  String get teethFdiLabel => 'Teeth (FDI, e.g. 36, 37)';

  @override
  String get hideTeeth => 'Hide teeth';

  @override
  String get pickTeeth => 'Pick teeth';

  @override
  String get caption => 'Caption';

  @override
  String notUploaded(Object error) {
    return 'Not uploaded. $error';
  }

  @override
  String get uploading => 'Uploading…';

  @override
  String get tryAgain => 'Try again';

  @override
  String get noPreviewForThisFormatCheck => 'No preview for this format. Check the file name.';

  @override
  String get thePickedImage => 'The picked image';

  @override
  String get firstPageOfThePickedPdf => 'First page of the picked PDF';

  @override
  String get upper => 'Upper';

  @override
  String get lower => 'Lower';

  @override
  String get forMilkTeethTypeTheNumbers => 'For milk teeth, type the numbers (51 to 85).';

  @override
  String get newVisitNote => 'New visit note';

  @override
  String get noVisitNotesYet => 'No visit notes yet.';

  @override
  String get startANoteToRecordThe => 'Start a note to record the complaint, findings and treatment.';

  @override
  String get visit => 'Visit';

  @override
  String get prescriptionIssued => 'prescription issued';

  @override
  String get signed => 'Signed';

  @override
  String get draft => 'Draft';

  @override
  String get save => 'Save';

  @override
  String saved(Object safeFileName) {
    return 'Saved $safeFileName';
  }

  @override
  String get theFileCouldNotBeSaved => 'The file could not be saved. Try again.';

  @override
  String get thePrinterCouldNotBeOpened => 'The printer could not be opened. Save the file and print it from there.';

  @override
  String get booked => 'Booked';

  @override
  String get confirmed => 'Confirmed';

  @override
  String get waiting => 'Waiting';

  @override
  String get inChair => 'In chair';

  @override
  String get statusDone => 'Done';

  @override
  String get noShow => 'No-show';

  @override
  String get cancelled => 'Cancelled';

  @override
  String get confirm => 'Confirm';

  @override
  String get arrived => 'Arrived';

  @override
  String get seat => 'Seat';

  @override
  String get complete => 'Complete';

  @override
  String get book => 'Book';

  @override
  String get youDoNotHavePermissionTo => 'You do not have permission to do this. Ask the clinic owner.';

  @override
  String get theServerCouldNotDoThis => 'The server could not do this. Try again, or ask the clinic owner if it keeps happening.';

  @override
  String get somethingWentWrongCheckTheInternet => 'Something went wrong. Check the internet connection and try again.';

  @override
  String get cash => 'Cash';

  @override
  String get card => 'Card';

  @override
  String get bankTransfer => 'Bank transfer';

  @override
  String get queued => 'Queued';

  @override
  String get sent => 'Sent';

  @override
  String get delivered => 'Delivered';

  @override
  String get read => 'Read';

  @override
  String get failed => 'Failed';

  @override
  String get notSentNoWhatsappConsent => 'Not sent (no WhatsApp consent)';

  @override
  String get notSentThePatientHasNot => 'Not sent: the patient has not agreed to WhatsApp messages or replied STOP';

  @override
  String queuedOnWhatsapp(Object what) {
    return '$what queued on WhatsApp';
  }

  @override
  String get thisPdfCannotBeShownHere => 'This PDF cannot be shown here';

  @override
  String get itMayBeDamagedOrLocked => 'It may be damaged or locked with a password. You can still print it or save it.';

  @override
  String get n1Page => '1 page';

  @override
  String pageOf(Object current, Object count) {
    return 'Page $current of $count';
  }

  @override
  String get thisPageCouldNotBeDrawn => 'This page could not be drawn.';

  @override
  String removeNamed(Object label) {
    return 'Remove $label?';
  }

  @override
  String get theFindingIsHiddenFromThe => 'The finding is hidden from the chart but kept in the record history.';

  @override
  String get adult => 'Adult';

  @override
  String get mixed => 'Mixed';

  @override
  String get primary => 'Primary';

  @override
  String get swipeTheChartToSeeAll => 'Swipe the chart to see all teeth.';

  @override
  String get findings => 'Findings';

  @override
  String get tapAToothSurfaceToChart => 'Tap a tooth surface to chart.';

  @override
  String get removeChartedInError => 'Remove (charted in error)';

  @override
  String get treatmentPlanned => 'treatment planned';

  @override
  String get caries => 'Caries';

  @override
  String get existingWork => 'Existing work';

  @override
  String get planned => 'Planned';

  @override
  String get completed => 'Completed';

  @override
  String get missing => 'Missing';

  @override
  String get condition => 'Condition';

  @override
  String get surfaces => 'Surfaces';

  @override
  String get found => 'Found';

  @override
  String get planTreatment => 'Plan treatment';

  @override
  String get doneToday => 'Done today';

  @override
  String get addToTreatmentPlan => 'Add to treatment plan';

  @override
  String get procedure => 'Procedure';

  @override
  String visitNumber(Object value) {
    return 'Visit $value';
  }

  @override
  String get xRaysAndPhotos => 'X-rays and photos';

  @override
  String get medicalAlert => 'Medical alert';

  @override
  String get fullName => 'Full name';

  @override
  String get pleaseUseEnglishLettersBillsAnd => 'Please use English letters: bills and prescriptions cannot print these.';

  @override
  String get inEnglishLettersThisNamePrints => 'In English letters. This name prints on bills and prescriptions.';

  @override
  String get enterThePatientsName => 'Enter the patient\'s name';

  @override
  String get patientsLanguage => 'Patient\'s language';

  @override
  String get forMessagesAndPatientPagesBills => 'For messages and patient pages. Bills and prescriptions stay in English.';

  @override
  String get languageForMessagesAndPatientPages => 'Language for messages and patient pages';

  @override
  String get nameOrMobile => 'Name or mobile';

  @override
  String get newLabel => 'New';

  @override
  String get noMatchUseNewToRegister => 'No match. Use \"New\" to register.';

  @override
  String get newPatient => 'New patient';

  @override
  String get mobile => 'Mobile';

  @override
  String get n10DigitMobile => '10-digit mobile';

  @override
  String get patientConsentsToDataProcessing => 'Patient consents to data processing';

  @override
  String get whatsappOrSmsMessages => 'WhatsApp or SMS messages';

  @override
  String get register => 'Register';

  @override
  String get chart => 'Chart';

  @override
  String get visits => 'Visits';

  @override
  String get treatmentPlan => 'Treatment plan';

  @override
  String get files => 'Files';

  @override
  String get bookVisit => 'Book visit';

  @override
  String get agreedToWhatsappSms => 'Agreed to WhatsApp + SMS';

  @override
  String get agreedToWhatsapp => 'Agreed to WhatsApp';

  @override
  String get noConsentToMessages => 'No consent to messages';

  @override
  String get patients => 'Patients';

  @override
  String get searchByNamePhoneOrPatient => 'Search by name, phone or patient ID';

  @override
  String get noPatientsFound => 'No patients found.';

  @override
  String get registerYourFirstPatientToGet => 'Register your first patient to get started.';

  @override
  String get checkTheSpellingOrTheLast => 'Check the spelling or the last digits of the mobile number, or register them as new.';

  @override
  String get thePatientMustConsentToData => 'The patient must consent to data processing before registration.';

  @override
  String get registerPatient => 'Register patient';

  @override
  String get fullNameRequired => 'Full name *';

  @override
  String get mobileWhatsapp => 'Mobile (WhatsApp) *';

  @override
  String get enterA10DigitIndianMobile => 'Enter a 10-digit Indian mobile number';

  @override
  String get age => 'Age';

  @override
  String get invalid => 'Invalid';

  @override
  String get female => 'Female';

  @override
  String get male => 'Male';

  @override
  String get otherLabel => 'Other';

  @override
  String get medicalAlertsAllergies => 'Medical alerts / allergies';

  @override
  String get eGPenicillinAllergyDiabetesBlood => 'e.g. Penicillin allergy, diabetes, blood thinners (comma separated)';

  @override
  String get consent => 'Consent';

  @override
  String get dataProcessingRequired => 'Data processing (required)';

  @override
  String get whatsappOrSmsMessagesOptional => 'WhatsApp or SMS messages (optional)';

  @override
  String get addProcedure => 'Add procedure';

  @override
  String get nameOrCode => 'Name or code';

  @override
  String minutesCount(Object minutes) {
    return '$minutes min';
  }

  @override
  String get enterAnAmountInRupees => 'Enter an amount in rupees';

  @override
  String get enterTheDiscountInRupees => 'Enter the discount in rupees';

  @override
  String priceAndMinutes(Object amount, Object chairMinutes) {
    return '$amount · $chairMinutes min';
  }

  @override
  String get discount => 'Discount';

  @override
  String get offerAsAnAlternative => 'Offer as an alternative';

  @override
  String get thePatientChoosesOneOptionIn => 'The patient chooses one option in each set, e.g. root canal + crown or implant.';

  @override
  String get setOfAlternatives => 'Set of alternatives';

  @override
  String get itemsInTheSameSetAre => 'Items in the same set are alternatives';

  @override
  String option(Object value) {
    return 'Option $value';
  }

  @override
  String get optionNameShownToThePatient => 'Option name shown to the patient';

  @override
  String get eGSaveTheTooth => 'e.g. Save the tooth';

  @override
  String get noPlannedTreatmentYet => 'No planned treatment yet.';

  @override
  String get onTheChartTabTapA => 'On the Chart tab, tap a tooth and choose \"Plan treatment\", or add a procedure here.';

  @override
  String get startANewPlan => 'Start a new plan';

  @override
  String get discountOnTheWholePlan => 'Discount on the whole plan';

  @override
  String get sharedAcrossTheTreatmentsInProportion => 'Shared across the treatments in proportion to their price';

  @override
  String changedSinceVersionWasShownPresent(Object version) {
    return 'Changed since version $version was shown. Present it again before the patient signs.';
  }

  @override
  String discountOf(Object amount) {
    return 'discount $amount';
  }

  @override
  String get notAccepted => 'Not accepted';

  @override
  String get totalsUseTheFirstOptionIn => 'Totals use the first option in each set of alternatives.';

  @override
  String get subtotal => 'Subtotal';

  @override
  String get itemDiscounts => 'Item discounts';

  @override
  String get planDiscount => 'Plan discount';

  @override
  String get estimatedTotal => 'Estimated total';

  @override
  String get acceptedTotal => 'Accepted total';

  @override
  String get visitsChairTime => 'Visits · chair time';

  @override
  String get presentSign => 'Present & sign';

  @override
  String get printEstimate => 'Print estimate';

  @override
  String get printPlan => 'Print plan';

  @override
  String get printSignedPlan => 'Print signed plan';

  @override
  String get sendOnWhatsapp => 'Send on WhatsApp';

  @override
  String get noWhatsappConsent => 'No WhatsApp consent';

  @override
  String shownToPatientV(Object version) {
    return 'Shown to patient · v$version';
  }

  @override
  String acceptedV(Object version) {
    return 'Accepted · v$version';
  }

  @override
  String acceptedInPartV(Object version) {
    return 'Accepted in part · v$version';
  }

  @override
  String declinedV(Object version) {
    return 'Declined · v$version';
  }

  @override
  String get change => 'Change';

  @override
  String get recordedThePatientDeclinedThePlan => 'Recorded: the patient declined the plan.';

  @override
  String get planAcceptedInPartAndSigned => 'Plan accepted in part and signed.';

  @override
  String get planAcceptedAndSigned => 'Plan accepted and signed.';

  @override
  String get patientDeclinesThePlan => 'Patient declines the plan?';

  @override
  String get thePlanIsClosedAsDeclined => 'The plan is closed as declined. You can start a new plan later.';

  @override
  String get recordDecline => 'Record decline';

  @override
  String treatmentPlanFor(Object fullName) {
    return 'Treatment plan for $fullName';
  }

  @override
  String get patientDeclines => 'Patient declines';

  @override
  String version(Object title, Object version) {
    return '$title · version $version';
  }

  @override
  String get alreadyDone => 'Already done';

  @override
  String chooseOne(Object group) {
    return 'Choose one: $group';
  }

  @override
  String get treatmentYouAreAccepting => 'Treatment you are accepting';

  @override
  String get thePlanDiscountIsMoreThan => 'The plan discount is more than the treatment selected. Ask the dentist to adjust the plan.';

  @override
  String get nameOfPatientOrGuardian => 'Name of patient or guardian';

  @override
  String get clearSignature => 'Clear signature';

  @override
  String get tickAtLeastOneTreatmentOr => 'Tick at least one treatment, or use \"Patient declines\".';

  @override
  String get stillNeededNameAndSignature => 'Still needed: name and signature.';

  @override
  String get stillNeededName => 'Still needed: name.';

  @override
  String get stillNeededSignature => 'Still needed: signature.';

  @override
  String get acceptAndSign => 'Accept and sign';

  @override
  String get acceptSelectedAndSign => 'Accept selected and sign';

  @override
  String recommended(Object label) {
    return '$label · recommended';
  }

  @override
  String itemVisit(Object displayName, Object phase) {
    return '$displayName · visit $phase';
  }

  @override
  String get reports => 'Reports';

  @override
  String get copyAsCsvForExcelOr => 'Copy as CSV (for Excel or your CA)';

  @override
  String get reportCopiedAsCsvPasteIt => 'Report copied as CSV. Paste it into a spreadsheet.';

  @override
  String get thisWeek => 'This week';

  @override
  String get thisMonth => 'This month';

  @override
  String get last30Days => 'Last 30 days';

  @override
  String get pickDates => 'Pick dates';

  @override
  String get collected => 'Collected';

  @override
  String get netOfRefunds => 'net of refunds';

  @override
  String get inThisPeriod => 'in this period';

  @override
  String get allUnpaidBillsAnyDate => 'all unpaid bills, any date';

  @override
  String get planAcceptance => 'Plan acceptance';

  @override
  String ofDecided(Object accepted, Object decided) {
    return '$accepted of $decided decided';
  }

  @override
  String get appointments => 'Appointments';

  @override
  String seenWalkIns(Object completed, Object walkIns) {
    return '$completed seen · $walkIns walk-ins';
  }

  @override
  String get noShowRate => 'No-show rate';

  @override
  String missedCancelled(Object noShows, Object cancelled) {
    return '$noShows missed · $cancelled cancelled';
  }

  @override
  String get chairUtilisation => 'Chair utilisation';

  @override
  String get bookedOpenChairTime => 'booked ÷ open chair time';

  @override
  String get recallConversion => 'Recall conversion';

  @override
  String ofBooked(Object booked, Object due) {
    return '$booked of $due booked';
  }

  @override
  String get revenueByProcedure => 'Revenue by procedure';

  @override
  String get nothingBilledInThisPeriod => 'Nothing billed in this period.';

  @override
  String andMoreInTheCsv(Object count) {
    return 'and $count more in the CSV';
  }

  @override
  String get collectedByMethod => 'Collected by method';

  @override
  String get nothingReceivedInThisPeriod => 'Nothing received in this period.';

  @override
  String get chairUtilisationByDay => 'Chair utilisation by day';

  @override
  String get theClinicWasClosedAllPeriod => 'The clinic was closed all period.';

  @override
  String get outstandingByAge => 'Outstanding by age';

  @override
  String get upTo30Days => 'Up to 30 days';

  @override
  String get n3160Days => '31–60 days';

  @override
  String get n6190Days => '61–90 days';

  @override
  String get over90Days => 'Over 90 days';

  @override
  String get oldestUnpaid => 'Oldest unpaid';

  @override
  String get treatmentPlans => 'Treatment plans';

  @override
  String get presented => 'Presented';

  @override
  String get acceptedFullyOrInPart => 'Accepted (fully or in part)';

  @override
  String get declined => 'Declined';

  @override
  String get waitingForThePatient => 'Waiting for the patient';

  @override
  String get recallsDueInThisPeriod => 'Recalls due in this period';

  @override
  String get recallsDueCount => 'Due';

  @override
  String get contacted => 'Contacted';

  @override
  String get bookedOrSeen => 'Booked or seen';

  @override
  String get dismissed => 'Dismissed';

  @override
  String get tipLongPressAnAppointmentOn => 'Tip: long-press an appointment on the grid and drag it to move it.';

  @override
  String get sendAfterCareOnWhatsapp => 'Send after-care on WhatsApp';

  @override
  String get afterCareLink => 'After-care link';

  @override
  String get openPatient => 'Open patient';

  @override
  String get cancelAppointment => 'Cancel appointment';

  @override
  String get markNoShow => 'Mark no-show';

  @override
  String pickAnotherTime(Object value) {
    return '$value Pick another time.';
  }

  @override
  String get addToWaitlist => 'Add to waitlist';

  @override
  String get walkIn => 'Walk-in';

  @override
  String get bookRecall => 'Book recall';

  @override
  String get bookAppointment => 'Book appointment';

  @override
  String get changePatient => 'Change patient';

  @override
  String get notDecided => 'Not decided';

  @override
  String get length => 'Length';

  @override
  String get chair => 'Chair';

  @override
  String get dentist => 'Dentist';

  @override
  String time(Object date) {
    return 'Time · $date';
  }

  @override
  String get changeDay => 'Change day';

  @override
  String get clinicClosedOnThisDay => 'Clinic closed on this day.';

  @override
  String get notesOptional => 'Notes (optional)';

  @override
  String get checkIn => 'Check in';

  @override
  String get noChair => 'No chair';

  @override
  String get unassigned => 'Unassigned';

  @override
  String theClinicIsClosedAt(Object date) {
    return 'The clinic is closed at $date.';
  }

  @override
  String get thatTimeHasPassedUseWalk => 'That time has passed. Use Walk-in for patients who are here now.';

  @override
  String doesNotFitInsideClinicHours(Object patientName, Object date) {
    return '$patientName does not fit inside clinic hours at $date.';
  }

  @override
  String movedTo(Object patientName, Object name, Object date) {
    return 'Moved $patientName to $name, $date.';
  }

  @override
  String get theClinicIsClosedOnThis => 'The clinic is closed on this day.';

  @override
  String get openingDaysAreInSettingsChairs => 'Opening days are in Settings → Chairs and opening hours.';

  @override
  String get preferenceEGEveningsSaturday => 'Preference (e.g. evenings, Saturday)';

  @override
  String get nobodyIsWaiting => 'Nobody is waiting.';

  @override
  String get addPatientsWhoWantAnEarlier => 'Add patients who want an earlier slot, then book them when one opens.';

  @override
  String since(Object format) {
    return 'since $format';
  }

  @override
  String get noRecallsDue => 'No recalls due.';

  @override
  String get overdue => 'Overdue';

  @override
  String get dueThisWeek => 'Due this week';

  @override
  String get later => 'Later';

  @override
  String get patientsWhoAgreedToWhatsappGet => 'Patients who agreed to WhatsApp get a recall message automatically a week before the due date. Send one now, or call and mark them contacted.';

  @override
  String daysOverdue(Object days) {
    return '$days days overdue';
  }

  @override
  String get dueToday => 'due today';

  @override
  String dueInDays(Object days) {
    return 'due in $days days';
  }

  @override
  String get recall => 'Recall';

  @override
  String get more => 'More';

  @override
  String get markContacted => 'Mark contacted';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get schedule => 'Schedule';

  @override
  String get day => 'Day';

  @override
  String get week => 'Week';

  @override
  String waitlist(Object waiting) {
    return 'Waitlist$waiting';
  }

  @override
  String recalls(Object recallsDue) {
    return 'Recalls$recallsDue';
  }

  @override
  String weekOf(Object date) {
    return 'Week of $date';
  }

  @override
  String todayDate(Object date) {
    return 'Today, $date';
  }

  @override
  String get today => 'Today';

  @override
  String get chairs => 'Chairs';

  @override
  String get dentists => 'Dentists';

  @override
  String get cancelThisAppointment => 'Cancel this appointment?';

  @override
  String get markAsNoShow => 'Mark as no-show?';

  @override
  String onTheChairTimeIsFreed(Object patientName, Object date, Object date2) {
    return '$patientName, $date on $date2. The chair time is freed and this cannot be undone.';
  }

  @override
  String get keepAppointment => 'Keep appointment';

  @override
  String appointmentsThisWeek(Object totalLive) {
    return '$totalLive appointments this week';
  }

  @override
  String get closed => 'Closed';

  @override
  String bookedChairs(Object count, Object value) {
    return '$count booked · $value% chairs';
  }

  @override
  String moreCount(Object count) {
    return '+$count more';
  }

  @override
  String get auditLog => 'Audit log';

  @override
  String get searchStaffPatientOrChange => 'Search staff, patient or change';

  @override
  String get everything => 'Everything';

  @override
  String get entriesCannotBeEditedOrDeleted => 'Entries cannot be edited or deleted. Opening a patient record is logged too.';

  @override
  String get nothingRecordedYet => 'Nothing recorded yet.';

  @override
  String get loadOlderEntries => 'Load older entries';

  @override
  String get system => 'System';

  @override
  String get invoiceSeriesAndGstin => 'Invoice series and GSTIN';

  @override
  String get billingSettingsSaved => 'Billing settings saved';

  @override
  String get dentalTreatmentIsExemptFromGst => 'Dental treatment is exempt from GST, so many clinics are not registered. You need a GSTIN only to bill taxable items such as whitening or products. Confirm each procedure\'s GST setting with your CA.';

  @override
  String get clinicGstin => 'Clinic GSTIN';

  @override
  String get leaveEmptyIfNotRegistered => 'Leave empty if not registered';

  @override
  String get stateOfTheClinic => 'State of the clinic';

  @override
  String get invoicePrefix => 'Invoice prefix';

  @override
  String firstInvoiceThisYear(Object example) {
    return 'First invoice this year: $example';
  }

  @override
  String get numbersRunInSequenceForEach => 'Numbers run in sequence for each financial year (April–March) and are never reused. Change the prefix only at the start of a financial year.';

  @override
  String get mon => 'Mon';

  @override
  String get tue => 'Tue';

  @override
  String get wed => 'Wed';

  @override
  String get thu => 'Thu';

  @override
  String get fri => 'Fri';

  @override
  String get sat => 'Sat';

  @override
  String get sun => 'Sun';

  @override
  String get chairsAndOpeningHours => 'Chairs and opening hours';

  @override
  String get onlyManagersChangeThese => 'Only an owner or a manager can change these.';

  @override
  String get addChair => 'Add chair';

  @override
  String get eachChairIsAColumnIn => 'Each chair is a column in the schedule. Reports count open time per active chair.';

  @override
  String get retiredKeptForPastAppointments => 'Retired: kept for past appointments';

  @override
  String get rename => 'Rename';

  @override
  String get retire => 'Retire';

  @override
  String get bringBack => 'Bring back';

  @override
  String get renameChair => 'Rename chair';

  @override
  String get name => 'Name';

  @override
  String get openingHoursSaved => 'Opening hours saved.';

  @override
  String get openingHours => 'Opening hours';

  @override
  String get bookingsMustFitInsideASession => 'Bookings must fit inside a session. Changing hours does not move existing appointments.';

  @override
  String get openOn => 'Open on';

  @override
  String get sessions => 'Sessions';

  @override
  String get morning => 'Morning';

  @override
  String get evening => 'Evening';

  @override
  String session(Object value) {
    return 'Session $value';
  }

  @override
  String get removeSession => 'Remove session';

  @override
  String get addSession => 'Add session';

  @override
  String get bookingSlots => 'Booking slots';

  @override
  String get saveHours => 'Save hours';

  @override
  String get undoChanges => 'Undo changes';

  @override
  String get whatsappAndSmsMessages => 'WhatsApp and SMS messages';

  @override
  String get patientsGetTheseOnlyIfThey => 'Patients get these only if they agreed to messages and have not replied STOP. Reminders go out the day before and two hours before a visit; recalls go out a week before they are due. When WhatsApp cannot deliver a message, it goes by SMS instead if the message has an SMS template and the patient agreed to the newer wording that mentions SMS.';

  @override
  String switchAMessageOnOnlyAfter(Object language) {
    return 'Switch a message on only after WhatsApp has approved this wording in $language under the same template name. Until then these patients get the English message. An SMS in this language has about 70 characters per part instead of 160, so it costs more.';
  }

  @override
  String get edit => 'Edit';

  @override
  String get recentMessages => 'Recent messages';

  @override
  String get nothingSentYet => 'Nothing sent yet.';

  @override
  String get smsAsWhatsappFailed => 'SMS, as WhatsApp failed';

  @override
  String get approvedWhatsappTemplateName => 'Approved WhatsApp template name';

  @override
  String get whatsappWordingExactlyAsApproved => 'WhatsApp wording, exactly as approved';

  @override
  String get smsWhenWhatsappFails => 'SMS when WhatsApp fails';

  @override
  String get registerThisWordingOnDltThrough => 'Register this wording on DLT through MSG91 (write each placeholder as ##name##), then paste the template id MSG91 gives you. Leave the id empty to send no SMS for this message.';

  @override
  String get msg91TemplateId => 'MSG91 template id';

  @override
  String get notSetUp => 'not set up';

  @override
  String get smsWordingExactlyAsRegistered => 'SMS wording, exactly as registered';

  @override
  String get procedureCatalogue => 'Procedure catalogue';

  @override
  String get gstExempt => 'GST exempt';

  @override
  String recallAfterDays(Object followUpDays) {
    return 'recall $followUpDays d';
  }

  @override
  String get newProcedure => 'New procedure';

  @override
  String get code => 'Code';

  @override
  String get n28Letters => '2–8 letters';

  @override
  String get price => 'Price';

  @override
  String get enterAPrice => 'Enter a price';

  @override
  String get chairTime => 'Chair time';

  @override
  String get atLeast5 => 'At least 5';

  @override
  String get category => 'Category';

  @override
  String get recallAfter => 'Recall after';

  @override
  String get exemptHealthcare => 'Exempt (healthcare)';

  @override
  String get sacHsn => 'SAC / HSN';

  @override
  String get n48Digits => '4–8 digits';

  @override
  String get afterCareForThePatient => 'After-care for the patient';

  @override
  String get oneInstructionPerLine => 'One instruction per line';

  @override
  String get shownOnThePatientDocumentsPage => 'Shown on the patient documents page after a completed visit.';

  @override
  String get teluguForPatients => 'Telugu for patients';

  @override
  String get notWrittenPatientsSeeEnglish => 'Not written: patients see English';

  @override
  String get shownToPatientsWhoReadTelugu => 'Shown to patients who read Telugu';

  @override
  String get draftPatientsSeeEnglishUntilIt => 'Draft: patients see English until it is checked';

  @override
  String get nameInTelugu => 'Name in Telugu';

  @override
  String get theEnglishNameIsShownBeneath => 'The English name is shown beneath it. Bills stay in English.';

  @override
  String get afterCareInTelugu => 'After-care in Telugu';

  @override
  String get checkedShowToPatients => 'Checked: show to patients';

  @override
  String get turnsOffWhenTheEnglishName => 'Turns off when the English name or after-care changes.';

  @override
  String get doneOnASpecificTooth => 'Done on a specific tooth';

  @override
  String get confirmGstTreatmentWithYourCa => 'Confirm GST treatment with your CA. Clinical dental treatment is usually exempt; cosmetic work is usually taxable.';

  @override
  String get settings => 'Settings';

  @override
  String get pricesChairTimeGstAndRecall => 'Prices, chair time, GST and recall intervals';

  @override
  String get staffAndRoles => 'Staff and roles';

  @override
  String get invitePeopleAndChooseWhatThey => 'Invite people and choose what they can do';

  @override
  String get chairsSessionsSlotLengthAndClosed => 'Chairs, sessions, slot length and closed days';

  @override
  String get templatesSmsFallbackRemindersAndWhat => 'Templates, SMS fallback, reminders and what was sent';

  @override
  String get gstRegistrationStateAndInvoiceNumbering => 'GST registration, state and invoice numbering';

  @override
  String get whoChangedOrOpenedWhatAnd => 'Who changed or opened what, and when';

  @override
  String get signOut => 'Sign out';

  @override
  String get removesClinicDataSavedOnThis => 'Removes clinic data saved on this device';

  @override
  String nameRemovesClinicData(Object name) {
    return '$name · removes clinic data saved on this device';
  }

  @override
  String get signOutQuestion => 'Sign out?';

  @override
  String get patientDataSavedOnThisDevice => 'Patient data saved on this device for offline use will be removed.';

  @override
  String get staySignedIn => 'Stay signed in';

  @override
  String get signOutAndDiscard => 'Sign out and discard';

  @override
  String get invitationReady => 'Invitation ready';

  @override
  String askToInstallDantaraOrOpen(Object name, Object email, Object roleLabel, Object format) {
    return 'Ask $name to install Dantara or open it in a browser and sign in with $email. They join as $roleLabel the first time they sign in. The invitation lasts until $format.';
  }

  @override
  String get ok => 'OK';

  @override
  String get cancelInvitationQuestion => 'Cancel invitation?';

  @override
  String willNoLongerBeAbleTo(Object email) {
    return '$email will no longer be able to join by signing in.';
  }

  @override
  String get keep => 'Keep';

  @override
  String get cancelInvitation => 'Cancel invitation';

  @override
  String get invite => 'Invite';

  @override
  String registrationShort(Object registrationNumber) {
    return 'Reg. $registrationNumber';
  }

  @override
  String get you => 'You';

  @override
  String get onlyManagersChangeStaff => 'Only an owner or a manager can change staff.';

  @override
  String team(Object count) {
    return 'Team ($count)';
  }

  @override
  String get waitingToJoin => 'Waiting to join';

  @override
  String get expiredInviteAgain => 'expired, invite again';

  @override
  String until(Object format) {
    return 'until $format';
  }

  @override
  String get switchedOff => 'Switched off';

  @override
  String get theyCannotSignInTheirNotes => 'They cannot sign in. Their notes, bills and history stay.';

  @override
  String get role => 'Role';

  @override
  String get inviteToTheClinic => 'Invite to the clinic';

  @override
  String get emailTheySignInWith => 'Email they sign in with';

  @override
  String get nameShownInTheApp => 'Name shown in the app';

  @override
  String get eGDrAnuVarghese => 'e.g. Dr. Anu Varghese';

  @override
  String get dentalCouncilRegistrationNoOptional => 'Dental Council registration no. (optional)';

  @override
  String get printedOnPrescriptions => 'Printed on prescriptions';

  @override
  String get yourDetails => 'Your details';

  @override
  String get dentalCouncilRegistrationNo => 'Dental Council registration no.';

  @override
  String get canSignIn => 'Can sign in';

  @override
  String get active => 'Active';

  @override
  String get switchedOffTheirRecordsStay => 'Switched off: their records stay';

  @override
  String get youCannotChangeYourOwnRole => 'You cannot change your own role or switch yourself off.';

  @override
  String get onlyAnOwnerCanChangeAn => 'Only an owner can change an owner.';

  @override
  String get findPatient => 'Find patient';

  @override
  String get demoModeSampleDataOnlyNothing => 'Demo mode: sample data only, nothing is saved.';

  @override
  String get notSaved => 'Not saved';

  @override
  String get details => 'Details';

  @override
  String offlineShowingSavedCopies(Object waiting) {
    return 'Offline: showing saved copies.$waiting';
  }

  @override
  String get tryNow => 'Try now';

  @override
  String get comingUp => 'Coming up';

  @override
  String get now => 'Now';

  @override
  String get finished => 'Finished';

  @override
  String get showAllVisits => 'Show all visits';

  @override
  String get noAppointmentsToday => 'No appointments today';

  @override
  String get nobodyHereRightNow => 'Nobody here right now';

  @override
  String get bookAVisitOrCheckIn => 'Book a visit, or check in a patient who walks in.';

  @override
  String minLate(Object late) {
    return '$late min late';
  }

  @override
  String get bill => 'Bill';

  @override
  String get findingFound => 'found';

  @override
  String get findingDone => 'done';

  @override
  String get toTime => 'to';

  @override
  String get couldNotLoad => 'Could not load this';

  @override
  String get aDentist => 'dentist';

  @override
  String get billedTag => 'billed';

  @override
  String get noSms => 'no SMS';

  @override
  String get minutesShort => 'min';

  @override
  String get daysWord => 'days';

  @override
  String get noneWord => 'none';

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get appLanguage => 'Language';

  @override
  String get appLanguageHelp => 'For the staff app on this device. Bills and prescriptions stay in English.';

  @override
  String get appearance => 'Appearance';

  @override
  String get appearanceHelp => 'Light or dark screens on this device. Printed documents stay white.';

  @override
  String get appearanceDevice => 'Device';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String onlyDentistCanSign(String dentistName) {
    return 'Only $dentistName can sign this note. Save it as a draft for them.';
  }

  @override
  String get chooseDentistToSign => 'Choose the treating dentist. Only they can sign this note.';

  @override
  String get clinicalRecordsNotForRole => 'Your role cannot open visit notes. Ask the dentist or the clinic owner.';

  @override
  String get consentSee => 'See or change consent';

  @override
  String get consentDataTitle => 'Use of health information';

  @override
  String get consentMessagesTitle => 'WhatsApp and SMS messages';

  @override
  String get consentPlanTitle => 'Treatment plan';

  @override
  String consentAgreedOn(String date) {
    return 'Agreed on $date';
  }

  @override
  String consentWithdrawnOn(String date) {
    return 'Withdrawn on $date';
  }

  @override
  String get consentNotGiven => 'Not agreed';

  @override
  String get consentWithdraw => 'Withdraw consent';

  @override
  String get consentWithdrawQuestion => 'Withdraw consent?';

  @override
  String get consentWithdrawMessagesEffect => 'Reminders, bills and other messages to this patient stop now.';

  @override
  String get consentWithdrawDataEffect => 'Messages stop too. Existing records are kept, because the clinic may have to keep them by law. Do not add new health information unless the patient agrees again.';

  @override
  String get consentRecord => 'Record consent';

  @override
  String get consentReadToPatient => 'Ask the patient to read this, or read it to them.';

  @override
  String get consentPatientAgrees => 'The patient agrees';

  @override
  String get consentHistory => 'Earlier records';

  @override
  String get consentWithdrawnBanner => 'This patient has withdrawn consent. Do not add new health information until they agree again.';

  @override
  String get keepThisTabOpen => 'Keep this tab open until then.';

  @override
  String pageNotFound(String address) {
    return 'Page not found: $address';
  }

  @override
  String get newVisit => 'New visit';

  @override
  String ageYears(Object age) {
    return '$age y';
  }

  @override
  String get genderFemale => 'female';

  @override
  String get genderMale => 'male';

  @override
  String get genderOther => 'other';

  @override
  String get genderUndisclosed => 'undisclosed';

  @override
  String get signHere => 'Sign here';

  @override
  String get clinicDetails => 'Clinic details';

  @override
  String get clinicDetailsHelp => 'Name, address and phone printed on bills and prescriptions';

  @override
  String get clinicDetailsMissing => 'Add the address and phone number. Bills print without them until you do.';

  @override
  String get clinicDetailsIntro => 'These print at the top of bills, receipts, plans and prescriptions. Patients see the name and phone number in messages and on their pages. Use English letters.';

  @override
  String get branchOrArea => 'Branch or area';

  @override
  String get clinicAddress => 'Address';

  @override
  String get clinicPhone => 'Phone number';

  @override
  String get clinicPhoneHelp => 'Patients call this number. Include the area code for a landline.';

  @override
  String get onlyOwnerRenamesClinic => 'Only an owner can change this.';

  @override
  String get clinicDetailsSaved => 'Clinic details saved';

  @override
  String get clinicDetailsOldBills => 'Bills and prescriptions you print again will also show the new details.';

  @override
  String get twoStep => 'Two-step sign-in';

  @override
  String get twoStepOnHelp => 'On. Your phone\'s code is needed each time you sign in.';

  @override
  String get twoStepOffHelp => 'Off. A stolen password is enough to open patient records.';

  @override
  String get twoStepCodeTitle => 'Enter the code from your phone';

  @override
  String get twoStepCodeHelp => 'Open your authenticator app and type the 6 digits shown for Dantara.';

  @override
  String get twoStepCodeSavesPassword => 'This also saves your new password.';

  @override
  String get twoStepCode => '6-digit code';

  @override
  String get twoStepEnterSix => 'Enter the 6 digits';

  @override
  String get twoStepWrongCode => 'That code did not work. Wait for the next one and check that your phone\'s time is set automatically.';

  @override
  String get twoStepLostPhone => 'Lost your phone? Ask an owner of the clinic to reset two-step sign-in for you.';

  @override
  String get twoStepContinue => 'Continue';

  @override
  String get twoStepSessionEnded => 'This sign-in has ended. Sign out, then sign in again.';

  @override
  String get twoStepNeeded => 'Finish signing in with the code from your phone, then try again.';

  @override
  String get twoStepSetUpTitle => 'Set up two-step sign-in';

  @override
  String get twoStepRequiredIntro => 'Your clinic asks everyone to use two-step sign-in. It takes about two minutes and you need your phone.';

  @override
  String get twoStepInstall => '1. On your phone, install an authenticator app, such as Google Authenticator or Microsoft Authenticator.';

  @override
  String get twoStepScan => '2. In that app, add an account and scan this code.';

  @override
  String get twoStepKeyHelp => 'Using Dantara on the same phone? Choose to type a setup key in that app, and enter this one. Do not share it with anyone.';

  @override
  String get twoStepQrLabel => 'QR code for the authenticator app';

  @override
  String get twoStepKeyCopied => 'Setup key copied';

  @override
  String get twoStepType => '3. Type the 6 digits the app shows.';

  @override
  String get twoStepTurnOn => 'Turn on';

  @override
  String get twoStepOtherDevices => 'Your other devices will be signed out and changes they have not sent yet will be lost. If one of them was offline, let it send its changes first.';

  @override
  String get twoStepIsOn => 'Two-step sign-in is on';

  @override
  String get twoStepYours => 'Your sign-in';

  @override
  String twoStepAuthenticator(Object date) {
    return 'Authenticator added on $date';
  }

  @override
  String get twoStepAddAnother => 'Add a second phone';

  @override
  String get twoStepAddAnotherHelp => 'With a second phone you can still sign in if you lose the first one. If you are the only owner, always have one.';

  @override
  String get twoStepRemoveQuestion => 'Remove this authenticator?';

  @override
  String get twoStepRemoveLast => 'After this, your password alone will open patient records.';

  @override
  String get twoStepRemoveOne => 'Codes from that phone will stop working.';

  @override
  String get twoStepCannotRemove => 'Your clinic requires two-step sign-in, so add another phone before removing this one.';

  @override
  String get twoStepEveryone => 'Everyone at the clinic';

  @override
  String get twoStepRequire => 'Require it for all staff';

  @override
  String get twoStepRequireHelp => 'Staff who have not set it up are asked to do so before they can continue.';

  @override
  String get twoStepYourselfFirst => 'Set it up for yourself first.';

  @override
  String get twoStepRequireQuestion => 'Require two-step sign-in?';

  @override
  String twoStepRequireNow(Object names) {
    return 'These people will be stopped until they set it up, so pick a quiet time: $names.';
  }

  @override
  String get twoStepRequireReady => 'Everyone has already set it up.';

  @override
  String get twoStepRequireAction => 'Require it';

  @override
  String get twoStepStaffOn => 'On';

  @override
  String get twoStepStaffOff => 'Not set up';

  @override
  String get twoStepReset => 'Reset';

  @override
  String twoStepResetQuestion(Object name) {
    return 'Reset two-step sign-in for $name?';
  }

  @override
  String get twoStepResetHelp => 'Do this only if you have spoken to them and they lost their phone. They are signed out everywhere, and their password alone works until they set it up again. Changes their devices have not sent will be lost.';

  @override
  String twoStepResetDone(Object name) {
    return '$name can now sign in with the password and set it up again.';
  }

  @override
  String get moreActions => 'More';

  @override
  String get recordARequest => 'Record a request';

  @override
  String get recordARequestHelp => 'When a patient asks for a copy of their records, a correction, deletion of their data, or makes a complaint, record it here so it is answered in time.';

  @override
  String get requestKindCopy => 'A copy of their records';

  @override
  String get requestKindCorrection => 'A correction';

  @override
  String get requestKindWithdrawConsent => 'Withdrawal of consent';

  @override
  String get requestKindDeletion => 'Deletion of their data';

  @override
  String get requestKindComplaint => 'A complaint';

  @override
  String get requestKindOther => 'Something else';

  @override
  String get whatDidTheyAskFor => 'What did they ask for?';

  @override
  String get requestDetails => 'Details (optional)';

  @override
  String receivedOn(Object date) {
    return 'Received on $date';
  }

  @override
  String get changeDate => 'Change date';

  @override
  String requestDueBy(Object date) {
    return 'To be answered by $date';
  }

  @override
  String requestRecorded(Object date) {
    return 'Request recorded. To be answered by $date.';
  }

  @override
  String get patientRequests => 'Patients\' requests';

  @override
  String get patientRequestsHelp => 'Requests for records, corrections and deletion, and complaints, with the date each is due';

  @override
  String get noRequestsYet => 'No requests recorded. Record one from the patient\'s page, under More.';

  @override
  String dueOn(Object date) {
    return 'Due $date';
  }

  @override
  String get requestDueToday => 'Due today';

  @override
  String overdueSince(Object date) {
    return 'Overdue since $date';
  }

  @override
  String get requestDone => 'Done';

  @override
  String get requestRefused => 'Refused';

  @override
  String requestReceivedBy(Object date, Object name) {
    return 'Received $date · recorded by $name';
  }

  @override
  String requestClosedBy(Object status, Object date, Object name) {
    return '$status on $date by $name';
  }

  @override
  String get closeRequest => 'Close request';

  @override
  String get whatWasDone => 'What was done, or why it was refused';

  @override
  String get sayWhatWasDone => 'Say what was done.';

  @override
  String get deletionNotYetHelp => 'Dantara does not delete records yet. Medical and tax records usually have to be kept for some years: agree the period with your lawyer, then ask the Dantara administrator. Until then, tell the patient what will be kept and why.';

  @override
  String get copyRequestHelp => 'Use Export patient\'s data on the patient\'s page to make the copy.';

  @override
  String get exportPatientData => 'Export patient\'s data';

  @override
  String exportPatientDataTitle(Object name) {
    return 'Export $name\'s data?';
  }

  @override
  String get exportPatientDataBody => 'This makes one ZIP file with everything the clinic holds about this patient: details, visit notes, prescriptions, plans, bills, X-rays and other files. Give it only to the patient, or to someone they have authorised in writing. The export is recorded in the audit log.';

  @override
  String get export => 'Export';

  @override
  String get preparingExport => 'Preparing the export…';

  @override
  String get exportFailed => 'The export could not be made. Check the connection and try again.';

  @override
  String get accountsTitle => 'WhatsApp, SMS and payment accounts';

  @override
  String get accountsTileHelp => 'This clinic\'s own WhatsApp number, SMS sender and Razorpay account';

  @override
  String get accountsIntro => 'Messages go out from this clinic\'s own WhatsApp number, and online payments go into its own Razorpay account. Keys are stored encrypted and nobody can read them back, not even an owner. To change a key, type the new one.';

  @override
  String get accountsOnlyOwner => 'Only an owner can change these.';

  @override
  String get whatsappAccount => 'WhatsApp';

  @override
  String get smsAccount => 'SMS (MSG91)';

  @override
  String get razorpayAccount => 'Razorpay online payments';

  @override
  String get accountSetUp => 'Set up';

  @override
  String get accountNotSetUp => 'Not set up';

  @override
  String accountKeysChanged(Object date) {
    return 'Keys last changed $date';
  }

  @override
  String get whatsappAccountHelp => 'Reminders, links to patients\' pages and one-time codes. From Meta: WhatsApp → API Setup for the phone number ID and token, and App settings → Basic for the app secret.';

  @override
  String get smsAccountHelp => 'Used when WhatsApp cannot reach a patient. Optional.';

  @override
  String get razorpayAccountHelp => 'Payment links for bills, paid into this clinic\'s bank account. From Razorpay: Account & Settings → API keys. Optional.';

  @override
  String get phoneNumberId => 'Phone number ID';

  @override
  String get codeTemplateName => 'One-time code template name';

  @override
  String get accessToken => 'Access token';

  @override
  String get appSecret => 'App secret';

  @override
  String get smsAuthKey => 'MSG91 auth key';

  @override
  String get smsCodeTemplateId => 'MSG91 template ID for one-time codes (optional)';

  @override
  String get razorpayKeyId => 'Key ID';

  @override
  String get razorpayKeySecret => 'Key secret';

  @override
  String get razorpayWebhookSecret => 'Webhook secret';

  @override
  String get keySavedLeaveEmpty => 'Saved. Leave empty to keep it.';

  @override
  String get codeLanguagesApproved => 'Languages Meta has approved the code template in';

  @override
  String get codeLanguagesHelp => 'Tick a language only after Meta approves it. Patients in any other language get the code in English.';

  @override
  String get webhookAddress => 'Webhook address';

  @override
  String get webhookVerifyToken => 'Verify token';

  @override
  String get whatsappWebhookHelp => 'In Meta, add this address and verify token under WhatsApp → Configuration, and subscribe to messages. Without it, delivery updates and replies such as STOP are not received.';

  @override
  String get razorpayWebhookHelp => 'In Razorpay, add a webhook with this address and the webhook secret above, for payment_link.paid, payment_link.expired and payment_link.cancelled. Without it, online payments are not recorded.';

  @override
  String copiedText(Object what) {
    return '$what copied';
  }

  @override
  String accountSaved(Object name) {
    return '$name saved';
  }

  @override
  String accountRemoved(Object name) {
    return '$name removed';
  }

  @override
  String removeAccountTitle(Object name) {
    return 'Remove the $name account?';
  }

  @override
  String get removeAccountBody => 'Its keys are deleted. Nothing is sent or received through it until it is added again.';
}
