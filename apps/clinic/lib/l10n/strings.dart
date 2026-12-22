import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'strings_en.dart';
import 'strings_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/strings.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('te')
  ];

  /// No description provided for @cashCountShort.
  ///
  /// In en, this message translates to:
  /// **'The count is short by {amount}. Add a note saying why before closing.'**
  String cashCountShort(String amount);

  /// No description provided for @cashCountOver.
  ///
  /// In en, this message translates to:
  /// **'The count is over by {amount}. Add a note saying why before closing.'**
  String cashCountOver(String amount);

  /// No description provided for @paymentCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment.} other{{count} payments.}}'**
  String paymentCount(int count);

  /// No description provided for @paymentAndRefundCount.
  ///
  /// In en, this message translates to:
  /// **'{payments, plural, =1{1 payment} other{{payments} payments}}, {refunds, plural, =1{1 refund} other{{refunds} refunds}}.'**
  String paymentAndRefundCount(int payments, int refunds);

  /// No description provided for @onlyCashIsCountedHere.
  ///
  /// In en, this message translates to:
  /// **'Card, UPI and payment-link totals are checked against the bank and Razorpay settlements; only cash is counted here.'**
  String get onlyCashIsCountedHere;

  /// No description provided for @addendumCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 addendum} other{{count} addenda}}'**
  String addendumCount(int count);

  /// No description provided for @billDoneTreatments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Bill 1 done treatment} other{Bill {count} done treatments}}'**
  String billDoneTreatments(int count);

  /// No description provided for @chairFreeAt.
  ///
  /// In en, this message translates to:
  /// **'{chair} is free at {time}.'**
  String chairFreeAt(String chair, String time);

  /// No description provided for @chairFreeAtIn.
  ///
  /// In en, this message translates to:
  /// **'{chair} is free at {time} (in {minutes} min).'**
  String chairFreeAtIn(String chair, String time, int minutes);

  /// No description provided for @noFreeSlot.
  ///
  /// In en, this message translates to:
  /// **'No free slot in {chair} for {minutes} min.'**
  String noFreeSlot(String chair, int minutes);

  /// No description provided for @thisChair.
  ///
  /// In en, this message translates to:
  /// **'this chair'**
  String get thisChair;

  /// No description provided for @smsPartsBeforePlaceholders.
  ///
  /// In en, this message translates to:
  /// **'{parts, plural, =1{1 SMS} other{{parts} SMS parts}} before placeholders are filled in; links and names make it longer.'**
  String smsPartsBeforePlaceholders(int parts);

  /// No description provided for @placeholders.
  ///
  /// In en, this message translates to:
  /// **'Placeholders'**
  String get placeholders;

  /// No description provided for @unsentChangesWillBeLost.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change made offline has} other{{count} changes made offline have}} not been sent yet and will be lost. Reconnect and wait for the banner to clear first if you can.'**
  String unsentChangesWillBeLost(int count);

  /// No description provided for @offlineChangesNotSaved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change made offline could not be saved.} other{{count} changes made offline could not be saved.}}'**
  String offlineChangesNotSaved(int count);

  /// No description provided for @changesSentOnReconnect.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change will be sent when you reconnect.} other{{count} changes will be sent when you reconnect.}}'**
  String changesSentOnReconnect(int count);

  /// No description provided for @sendingSavedChanges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Sending 1 saved change…} other{Sending {count} saved changes…}}'**
  String sendingSavedChanges(int count);

  /// No description provided for @setUpYourClinic.
  ///
  /// In en, this message translates to:
  /// **'Set up your clinic'**
  String get setUpYourClinic;

  /// No description provided for @tellUsAboutYourClinic.
  ///
  /// In en, this message translates to:
  /// **'Tell us about your clinic'**
  String get tellUsAboutYourClinic;

  /// No description provided for @thisTakesAMinuteChairsOpening.
  ///
  /// In en, this message translates to:
  /// **'This takes a minute. Chairs, opening hours and prices can be changed later in Settings.'**
  String get thisTakesAMinuteChairsOpening;

  /// No description provided for @yourNameEGDrKavya.
  ///
  /// In en, this message translates to:
  /// **'Your name (e.g. Dr. Kavya Rao)'**
  String get yourNameEGDrKavya;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @clinicName.
  ///
  /// In en, this message translates to:
  /// **'Clinic name'**
  String get clinicName;

  /// No description provided for @branchAreaEGIndiranagar.
  ///
  /// In en, this message translates to:
  /// **'Branch / area (e.g. Indiranagar)'**
  String get branchAreaEGIndiranagar;

  /// No description provided for @stateForGst.
  ///
  /// In en, this message translates to:
  /// **'State (for GST)'**
  String get stateForGst;

  /// No description provided for @invoicePrefix14LettersE.
  ///
  /// In en, this message translates to:
  /// **'Invoice prefix (1–4 letters, e.g. IND)'**
  String get invoicePrefix14LettersE;

  /// No description provided for @n14LettersOrDigits.
  ///
  /// In en, this message translates to:
  /// **'1–4 letters or digits'**
  String get n14LettersOrDigits;

  /// No description provided for @createClinic.
  ///
  /// In en, this message translates to:
  /// **'Create clinic'**
  String get createClinic;

  /// No description provided for @wrongEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong email or password.'**
  String get wrongEmailOrPassword;

  /// No description provided for @confirmYourEmailFirstOpenThe.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email first: open the link in the email we sent you, then sign in.'**
  String get confirmYourEmailFirstOpenThe;

  /// No description provided for @thereIsAlreadyAnAccountFor.
  ///
  /// In en, this message translates to:
  /// **'There is already an account for this email. Sign in, or use \"Forgot password?\".'**
  String get thereIsAlreadyAnAccountFor;

  /// No description provided for @thatCodeIsWrongOrHas.
  ///
  /// In en, this message translates to:
  /// **'That code is wrong or has expired. Ask for a new one.'**
  String get thatCodeIsWrongOrHas;

  /// No description provided for @tooManyAttemptsWaitAFew.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes and try again.'**
  String get tooManyAttemptsWaitAFew;

  /// No description provided for @yourAccessHasBeenSwitchedOff.
  ///
  /// In en, this message translates to:
  /// **'Your access has been switched off'**
  String get yourAccessHasBeenSwitchedOff;

  /// No description provided for @theClinicSwitchedOffYourAccess.
  ///
  /// In en, this message translates to:
  /// **'Your clinic has switched off your access to Dantara. Ask the clinic\'s owner if this is a mistake.'**
  String get theClinicSwitchedOffYourAccess;

  /// No description provided for @accountCreatedOpenTheConfirmationLink.
  ///
  /// In en, this message translates to:
  /// **'We emailed a confirmation link to {email} if it has no account yet. Open it, then sign in here. Already have an account? Sign in, or use \"Forgot password?\".'**
  String accountCreatedOpenTheConfirmationLink(Object email);

  /// No description provided for @ifHasAnAccountAReset.
  ///
  /// In en, this message translates to:
  /// **'If {email} has an account, a reset code is on its way.'**
  String ifHasAnAccountAReset(Object email);

  /// No description provided for @couldNotReachTheServerCheck.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check the internet connection and try again.'**
  String get couldNotReachTheServerCheck;

  /// No description provided for @enterYourWorkEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your work email'**
  String get enterYourWorkEmail;

  /// No description provided for @atLeastCharacters.
  ///
  /// In en, this message translates to:
  /// **'At least {minPasswordLength} characters'**
  String atLeastCharacters(Object minPasswordLength);

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @createYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get createYourAccount;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password'**
  String get forgotPassword;

  /// No description provided for @sendResetCode.
  ///
  /// In en, this message translates to:
  /// **'Send reset code'**
  String get sendResetCode;

  /// No description provided for @chooseANewPassword.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get chooseANewPassword;

  /// No description provided for @savePasswordAndSignIn.
  ///
  /// In en, this message translates to:
  /// **'Save password and sign in'**
  String get savePasswordAndSignIn;

  /// No description provided for @dantaraLogo.
  ///
  /// In en, this message translates to:
  /// **'Dantara logo'**
  String get dantaraLogo;

  /// No description provided for @workEmail.
  ///
  /// In en, this message translates to:
  /// **'Work email'**
  String get workEmail;

  /// No description provided for @codeFromTheEmail.
  ///
  /// In en, this message translates to:
  /// **'Code from the email'**
  String get codeFromTheEmail;

  /// No description provided for @enterTheCodeFromTheEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from the email'**
  String get enterTheCodeFromTheEmail;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @enterYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterYourPassword;

  /// No description provided for @typeTheNewPasswordAgain.
  ///
  /// In en, this message translates to:
  /// **'Type the new password again'**
  String get typeTheNewPasswordAgain;

  /// No description provided for @thePasswordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'The passwords do not match'**
  String get thePasswordsDoNotMatch;

  /// No description provided for @forgotPasswordQuestion.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPasswordQuestion;

  /// No description provided for @newHereCreateAnAccount.
  ///
  /// In en, this message translates to:
  /// **'New here? Create an account'**
  String get newHereCreateAnAccount;

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backToSignIn;

  /// No description provided for @runYourDentalClinicGrowYour.
  ///
  /// In en, this message translates to:
  /// **'Run your dental clinic, grow your practice.'**
  String get runYourDentalClinicGrowYour;

  /// No description provided for @billing.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get billing;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @cashUp.
  ///
  /// In en, this message translates to:
  /// **'Cash-up'**
  String get cashUp;

  /// No description provided for @newInvoice.
  ///
  /// In en, this message translates to:
  /// **'New invoice'**
  String get newInvoice;

  /// No description provided for @noInvoicesYet.
  ///
  /// In en, this message translates to:
  /// **'No invoices yet'**
  String get noInvoicesYet;

  /// No description provided for @billCompletedTreatmentFromAPatients.
  ///
  /// In en, this message translates to:
  /// **'Bill completed treatment from a patient\'s plan, or start a new invoice.'**
  String get billCompletedTreatmentFromAPatients;

  /// No description provided for @outstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get outstanding;

  /// No description provided for @collectedToday.
  ///
  /// In en, this message translates to:
  /// **'Collected today'**
  String get collectedToday;

  /// No description provided for @billed.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get billed;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @due.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get due;

  /// No description provided for @paid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get paid;

  /// No description provided for @nothingIsDue.
  ///
  /// In en, this message translates to:
  /// **'Nothing is due'**
  String get nothingIsDue;

  /// No description provided for @noPaidInvoicesYet.
  ///
  /// In en, this message translates to:
  /// **'No paid invoices yet'**
  String get noPaidInvoicesYet;

  /// No description provided for @amountDue.
  ///
  /// In en, this message translates to:
  /// **'{amount} due'**
  String amountDue(Object amount);

  /// No description provided for @unpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get unpaid;

  /// No description provided for @credited.
  ///
  /// In en, this message translates to:
  /// **'credited {amount}'**
  String credited(Object amount);

  /// No description provided for @invoiceActions.
  ///
  /// In en, this message translates to:
  /// **'Invoice actions'**
  String get invoiceActions;

  /// No description provided for @recordPayment.
  ///
  /// In en, this message translates to:
  /// **'Record payment'**
  String get recordPayment;

  /// No description provided for @paymentLinkQr.
  ///
  /// In en, this message translates to:
  /// **'Payment link / QR'**
  String get paymentLinkQr;

  /// No description provided for @creditNote.
  ///
  /// In en, this message translates to:
  /// **'Credit note'**
  String get creditNote;

  /// No description provided for @printInvoice.
  ///
  /// In en, this message translates to:
  /// **'Print invoice'**
  String get printInvoice;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @nothingDue.
  ///
  /// In en, this message translates to:
  /// **'Nothing due'**
  String get nothingDue;

  /// No description provided for @advanceHeld.
  ///
  /// In en, this message translates to:
  /// **'Advance held {amount}'**
  String advanceHeld(Object amount);

  /// No description provided for @noCompletedTreatmentWaitingToBe.
  ///
  /// In en, this message translates to:
  /// **'No completed treatment waiting to be billed.'**
  String get noCompletedTreatmentWaitingToBe;

  /// No description provided for @doneNotYetBilled.
  ///
  /// In en, this message translates to:
  /// **'{count} done, not yet billed'**
  String doneNotYetBilled(Object count);

  /// No description provided for @noInvoicesYetSentence.
  ///
  /// In en, this message translates to:
  /// **'No invoices yet.'**
  String get noInvoicesYetSentence;

  /// No description provided for @invoices.
  ///
  /// In en, this message translates to:
  /// **'Invoices'**
  String get invoices;

  /// No description provided for @payments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get payments;

  /// No description provided for @creditNotes.
  ///
  /// In en, this message translates to:
  /// **'Credit notes'**
  String get creditNotes;

  /// No description provided for @advance.
  ///
  /// In en, this message translates to:
  /// **'Advance'**
  String get advance;

  /// No description provided for @invoice.
  ///
  /// In en, this message translates to:
  /// **'Invoice'**
  String get invoice;

  /// No description provided for @linkSentNotPaidYet.
  ///
  /// In en, this message translates to:
  /// **'Link sent, not paid yet'**
  String get linkSentNotPaidYet;

  /// No description provided for @linkCancelledOrExpired.
  ///
  /// In en, this message translates to:
  /// **'Link cancelled or expired'**
  String get linkCancelledOrExpired;

  /// No description provided for @refunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded {amount}'**
  String refunded(Object amount);

  /// No description provided for @paymentReference.
  ///
  /// In en, this message translates to:
  /// **'ref {reference}'**
  String paymentReference(Object reference);

  /// No description provided for @paymentActions.
  ///
  /// In en, this message translates to:
  /// **'Payment actions'**
  String get paymentActions;

  /// No description provided for @scanToPay.
  ///
  /// In en, this message translates to:
  /// **'Scan to pay {amount}'**
  String scanToPay(Object amount);

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @paymentLink.
  ///
  /// In en, this message translates to:
  /// **'Payment link'**
  String get paymentLink;

  /// No description provided for @printReceipt.
  ///
  /// In en, this message translates to:
  /// **'Print receipt'**
  String get printReceipt;

  /// No description provided for @refund.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get refund;

  /// No description provided for @showQr.
  ///
  /// In en, this message translates to:
  /// **'Show QR'**
  String get showQr;

  /// No description provided for @sendAgainOnWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Send again on WhatsApp'**
  String get sendAgainOnWhatsapp;

  /// No description provided for @cancelLink.
  ///
  /// In en, this message translates to:
  /// **'Cancel link'**
  String get cancelLink;

  /// No description provided for @enterTheCashCountedInThe.
  ///
  /// In en, this message translates to:
  /// **'Enter the cash counted in the drawer'**
  String get enterTheCashCountedInThe;

  /// No description provided for @collectionsSoFar.
  ///
  /// In en, this message translates to:
  /// **'Collections so far'**
  String get collectionsSoFar;

  /// No description provided for @closedAt.
  ///
  /// In en, this message translates to:
  /// **'Closed at {date}'**
  String closedAt(Object date);

  /// No description provided for @nothingReceivedOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing received on this day'**
  String get nothingReceivedOnThisDay;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @cashCounted.
  ///
  /// In en, this message translates to:
  /// **'Cash counted'**
  String get cashCounted;

  /// No description provided for @difference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get difference;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note: {note}'**
  String note(Object note);

  /// No description provided for @expectedCashInTheDrawer.
  ///
  /// In en, this message translates to:
  /// **'Expected cash in the drawer: {amount}'**
  String expectedCashInTheDrawer(Object amount);

  /// No description provided for @cashCountedRupees.
  ///
  /// In en, this message translates to:
  /// **'Cash counted (₹)'**
  String get cashCountedRupees;

  /// No description provided for @noteNeededIfTheCountDoes.
  ///
  /// In en, this message translates to:
  /// **'Note (needed if the count does not match)'**
  String get noteNeededIfTheCountDoes;

  /// No description provided for @closeTheDay.
  ///
  /// In en, this message translates to:
  /// **'Close the day'**
  String get closeTheDay;

  /// No description provided for @aGstinHas15Characters.
  ///
  /// In en, this message translates to:
  /// **'A GSTIN has 15 characters.'**
  String get aGstinHas15Characters;

  /// No description provided for @completedTreatment.
  ///
  /// In en, this message translates to:
  /// **'Completed treatment'**
  String get completedTreatment;

  /// No description provided for @nothingDoneIsWaitingToBe.
  ///
  /// In en, this message translates to:
  /// **'Nothing done is waiting to be billed.'**
  String get nothingDoneIsWaitingToBe;

  /// No description provided for @otherItems.
  ///
  /// In en, this message translates to:
  /// **'Other items'**
  String get otherItems;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @addToInvoice.
  ///
  /// In en, this message translates to:
  /// **'Add to invoice'**
  String get addToInvoice;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addItem;

  /// No description provided for @businessCustomerGstin.
  ///
  /// In en, this message translates to:
  /// **'Business customer (GSTIN)'**
  String get businessCustomerGstin;

  /// No description provided for @customerGstinOptional.
  ///
  /// In en, this message translates to:
  /// **'Customer GSTIN (optional)'**
  String get customerGstinOptional;

  /// No description provided for @placeOfSupply.
  ///
  /// In en, this message translates to:
  /// **'Place of supply {stateLabel}'**
  String placeOfSupply(Object stateLabel);

  /// No description provided for @discounts.
  ///
  /// In en, this message translates to:
  /// **'Discounts'**
  String get discounts;

  /// No description provided for @taxableValue.
  ///
  /// In en, this message translates to:
  /// **'Taxable value'**
  String get taxableValue;

  /// No description provided for @exemptFromGst.
  ///
  /// In en, this message translates to:
  /// **'Exempt from GST'**
  String get exemptFromGst;

  /// No description provided for @issueDocument.
  ///
  /// In en, this message translates to:
  /// **'Issue {title}'**
  String issueDocument(Object title);

  /// No description provided for @issueThis.
  ///
  /// In en, this message translates to:
  /// **'Issue this {title}?'**
  String issueThis(Object title);

  /// No description provided for @forIssuedInvoicesCannotBeEdited.
  ///
  /// In en, this message translates to:
  /// **'{amount} for {patientName}. Issued invoices cannot be edited or deleted; mistakes are corrected with a credit note.'**
  String forIssuedInvoicesCannotBeEdited(Object amount, Object patientName);

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @issueAction.
  ///
  /// In en, this message translates to:
  /// **'Issue'**
  String get issueAction;

  /// No description provided for @issued.
  ///
  /// In en, this message translates to:
  /// **'{number} issued'**
  String issued(Object number);

  /// No description provided for @billedTo.
  ///
  /// In en, this message translates to:
  /// **'{amount} billed to {patientName}.'**
  String billedTo(Object amount, Object patientName);

  /// No description provided for @doneAction.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get doneAction;

  /// No description provided for @enterTheAmountReceived.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount received'**
  String get enterTheAmountReceived;

  /// No description provided for @towards.
  ///
  /// In en, this message translates to:
  /// **'Towards'**
  String get towards;

  /// No description provided for @invoiceAmountDue.
  ///
  /// In en, this message translates to:
  /// **'{number} · {amount} due'**
  String invoiceAmountDue(Object number, Object amount);

  /// No description provided for @advanceNotAgainstAnInvoice.
  ///
  /// In en, this message translates to:
  /// **'Advance (not against an invoice)'**
  String get advanceNotAgainstAnInvoice;

  /// No description provided for @amount.
  ///
  /// In en, this message translates to:
  /// **'Amount (₹)'**
  String get amount;

  /// No description provided for @upiReferenceUtrOptional.
  ///
  /// In en, this message translates to:
  /// **'UPI reference (UTR), optional'**
  String get upiReferenceUtrOptional;

  /// No description provided for @referenceOptional.
  ///
  /// In en, this message translates to:
  /// **'Reference, optional'**
  String get referenceOptional;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @record.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get record;

  /// No description provided for @enterAnAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get enterAnAmount;

  /// No description provided for @paymentLinkFor.
  ///
  /// In en, this message translates to:
  /// **'Payment link · {number}'**
  String paymentLinkFor(Object number);

  /// No description provided for @isDueThePatientPaysBy.
  ///
  /// In en, this message translates to:
  /// **'{amount} is due. The patient pays by UPI or card; the payment is recorded automatically.'**
  String isDueThePatientPaysBy(Object amount);

  /// No description provided for @sendItOnWhatsappToo.
  ///
  /// In en, this message translates to:
  /// **'Send it on WhatsApp too'**
  String get sendItOnWhatsappToo;

  /// No description provided for @createLink.
  ///
  /// In en, this message translates to:
  /// **'Create link'**
  String get createLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @enterTheAmountToRefund.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount to refund'**
  String get enterTheAmountToRefund;

  /// No description provided for @refundPayment.
  ///
  /// In en, this message translates to:
  /// **'Refund {methodLabel} payment'**
  String refundPayment(Object methodLabel);

  /// No description provided for @upToCanBeRefunded.
  ///
  /// In en, this message translates to:
  /// **'Up to {amount} can be refunded.'**
  String upToCanBeRefunded(Object amount);

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @enterTheAmountToCredit.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount to credit'**
  String get enterTheAmountToCredit;

  /// No description provided for @creditNoteIssued.
  ///
  /// In en, this message translates to:
  /// **'Credit note {number} issued'**
  String creditNoteIssued(Object number);

  /// No description provided for @creditNoteFor.
  ///
  /// In en, this message translates to:
  /// **'Credit note · {number}'**
  String creditNoteFor(Object number);

  /// No description provided for @invoicesCannotBeEditedACredit.
  ///
  /// In en, this message translates to:
  /// **'Invoices cannot be edited. A credit note reduces what the patient owes and is numbered in its own series. If the patient has already paid, refund the money as well.'**
  String get invoicesCannotBeEditedACredit;

  /// No description provided for @forReferenceUseYourImagingSoftware.
  ///
  /// In en, this message translates to:
  /// **'For reference. Use your imaging software for diagnosis.'**
  String get forReferenceUseYourImagingSoftware;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @positionOf.
  ///
  /// In en, this message translates to:
  /// **'{index} of {count}'**
  String positionOf(Object index, Object count);

  /// No description provided for @thisFileCannotBeShownHere.
  ///
  /// In en, this message translates to:
  /// **'This file cannot be shown here'**
  String get thisFileCannotBeShownHere;

  /// No description provided for @thisDeviceCannotReadTheImage.
  ///
  /// In en, this message translates to:
  /// **'This device cannot read the image format. Download it to open it in another app.'**
  String get thisDeviceCannotReadTheImage;

  /// No description provided for @downloadItAndOpenItIn.
  ///
  /// In en, this message translates to:
  /// **'Download it and open it in your imaging software.'**
  String get downloadItAndOpenItIn;

  /// No description provided for @before.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get before;

  /// No description provided for @after.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get after;

  /// No description provided for @compare.
  ///
  /// In en, this message translates to:
  /// **'Compare'**
  String get compare;

  /// No description provided for @moveEachImageOnItsOwn.
  ///
  /// In en, this message translates to:
  /// **'Move each image on its own'**
  String get moveEachImageOnItsOwn;

  /// No description provided for @moveBothImagesTogether.
  ///
  /// In en, this message translates to:
  /// **'Move both images together'**
  String get moveBothImagesTogether;

  /// No description provided for @visitNoteSigned.
  ///
  /// In en, this message translates to:
  /// **'Visit note signed.'**
  String get visitNoteSigned;

  /// No description provided for @draftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved.'**
  String get draftSaved;

  /// No description provided for @signVisitNote.
  ///
  /// In en, this message translates to:
  /// **'Sign visit note?'**
  String get signVisitNote;

  /// No description provided for @aSignedNoteBecomesPartOf.
  ///
  /// In en, this message translates to:
  /// **'A signed note becomes part of the medical record and cannot be edited. Later corrections are added as addenda.'**
  String get aSignedNoteBecomesPartOf;

  /// No description provided for @sign.
  ///
  /// In en, this message translates to:
  /// **'Sign'**
  String get sign;

  /// No description provided for @addAddendum.
  ///
  /// In en, this message translates to:
  /// **'Add addendum'**
  String get addAddendum;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @saveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get saveDraft;

  /// No description provided for @addendum.
  ///
  /// In en, this message translates to:
  /// **'Addendum'**
  String get addendum;

  /// No description provided for @signedBy.
  ///
  /// In en, this message translates to:
  /// **'Signed by {dentistName}'**
  String signedBy(Object dentistName);

  /// No description provided for @alerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts: {map}'**
  String alerts(Object map);

  /// No description provided for @treatingDentist.
  ///
  /// In en, this message translates to:
  /// **'Treating dentist'**
  String get treatingDentist;

  /// No description provided for @bpMmhg.
  ///
  /// In en, this message translates to:
  /// **'BP (mmHg)'**
  String get bpMmhg;

  /// No description provided for @chiefComplaint.
  ///
  /// In en, this message translates to:
  /// **'Chief complaint'**
  String get chiefComplaint;

  /// No description provided for @diagnosis.
  ///
  /// In en, this message translates to:
  /// **'Diagnosis'**
  String get diagnosis;

  /// No description provided for @clinicalNotesFindings.
  ///
  /// In en, this message translates to:
  /// **'Clinical notes / findings'**
  String get clinicalNotesFindings;

  /// No description provided for @treatmentDone.
  ///
  /// In en, this message translates to:
  /// **'Treatment done'**
  String get treatmentDone;

  /// No description provided for @tickPlannedItemsCompletedInThis.
  ///
  /// In en, this message translates to:
  /// **'Tick planned items completed in this visit:'**
  String get tickPlannedItemsCompletedInThis;

  /// No description provided for @treatmentPerformed.
  ///
  /// In en, this message translates to:
  /// **'Treatment performed'**
  String get treatmentPerformed;

  /// No description provided for @materialsUsed.
  ///
  /// In en, this message translates to:
  /// **'Materials used'**
  String get materialsUsed;

  /// No description provided for @nextVisitPlan.
  ///
  /// In en, this message translates to:
  /// **'Next visit plan'**
  String get nextVisitPlan;

  /// No description provided for @prescriptions.
  ///
  /// In en, this message translates to:
  /// **'Prescriptions'**
  String get prescriptions;

  /// No description provided for @writePrescription.
  ///
  /// In en, this message translates to:
  /// **'Write prescription'**
  String get writePrescription;

  /// No description provided for @photosAndXRays.
  ///
  /// In en, this message translates to:
  /// **'Photos and X-rays'**
  String get photosAndXRays;

  /// No description provided for @attach.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get attach;

  /// No description provided for @addenda.
  ///
  /// In en, this message translates to:
  /// **'Addenda'**
  String get addenda;

  /// No description provided for @onlyPhotosAndXRayImages.
  ///
  /// In en, this message translates to:
  /// **'Only photos and X-ray images can be compared.'**
  String get onlyPhotosAndXRayImages;

  /// No description provided for @compareSelected.
  ///
  /// In en, this message translates to:
  /// **'Compare {count}/2'**
  String compareSelected(Object count);

  /// No description provided for @upload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get upload;

  /// No description provided for @noFilesYet.
  ///
  /// In en, this message translates to:
  /// **'No files yet'**
  String get noFilesYet;

  /// No description provided for @photosXRaysScansAndLab.
  ///
  /// In en, this message translates to:
  /// **'Photos, X-rays, scans and lab reports for this patient will be here.'**
  String get photosXRaysScansAndLab;

  /// No description provided for @anyTooth.
  ///
  /// In en, this message translates to:
  /// **'Any tooth'**
  String get anyTooth;

  /// No description provided for @tooth.
  ///
  /// In en, this message translates to:
  /// **'Tooth {fdi}'**
  String tooth(Object fdi);

  /// No description provided for @noFilesMatch.
  ///
  /// In en, this message translates to:
  /// **'No files match'**
  String get noFilesMatch;

  /// No description provided for @chooseAllOrAnotherTooth.
  ///
  /// In en, this message translates to:
  /// **'Choose All or another tooth.'**
  String get chooseAllOrAnotherTooth;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @contrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get contrast;

  /// No description provided for @zoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOut;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @brightnessAndContrast.
  ///
  /// In en, this message translates to:
  /// **'Brightness and contrast'**
  String get brightnessAndContrast;

  /// No description provided for @swapBlackAndWhite.
  ///
  /// In en, this message translates to:
  /// **'Swap black and white'**
  String get swapBlackAndWhite;

  /// No description provided for @rotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get rotate;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @prescriptionFor.
  ///
  /// In en, this message translates to:
  /// **'Prescription for {fullName}'**
  String prescriptionFor(Object fullName);

  /// No description provided for @quickAdd.
  ///
  /// In en, this message translates to:
  /// **'Quick add'**
  String get quickAdd;

  /// No description provided for @otherMedicine.
  ///
  /// In en, this message translates to:
  /// **'Other medicine'**
  String get otherMedicine;

  /// No description provided for @medicine.
  ///
  /// In en, this message translates to:
  /// **'Medicine {value}'**
  String medicine(Object value);

  /// No description provided for @dose.
  ///
  /// In en, this message translates to:
  /// **'Dose'**
  String get dose;

  /// No description provided for @howOften.
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get howOften;

  /// No description provided for @forLabel.
  ///
  /// In en, this message translates to:
  /// **'For'**
  String get forLabel;

  /// No description provided for @instructions.
  ///
  /// In en, this message translates to:
  /// **'Instructions'**
  String get instructions;

  /// No description provided for @iHaveReviewedTheseWarningsAnd.
  ///
  /// In en, this message translates to:
  /// **'I have reviewed these warnings and want to prescribe anyway'**
  String get iHaveReviewedTheseWarningsAnd;

  /// No description provided for @adviceOptional.
  ///
  /// In en, this message translates to:
  /// **'Advice (optional)'**
  String get adviceOptional;

  /// No description provided for @issuePrescription.
  ///
  /// In en, this message translates to:
  /// **'Issue prescription'**
  String get issuePrescription;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get chooseFile;

  /// No description provided for @addFile.
  ///
  /// In en, this message translates to:
  /// **'Add file'**
  String get addFile;

  /// No description provided for @addFileFor.
  ///
  /// In en, this message translates to:
  /// **'Add file for {fullName}'**
  String addFileFor(Object fullName);

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @teethFdiLabel.
  ///
  /// In en, this message translates to:
  /// **'Teeth (FDI, e.g. 36, 37)'**
  String get teethFdiLabel;

  /// No description provided for @hideTeeth.
  ///
  /// In en, this message translates to:
  /// **'Hide teeth'**
  String get hideTeeth;

  /// No description provided for @pickTeeth.
  ///
  /// In en, this message translates to:
  /// **'Pick teeth'**
  String get pickTeeth;

  /// No description provided for @caption.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get caption;

  /// No description provided for @notUploaded.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded. {error}'**
  String notUploaded(Object error);

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading…'**
  String get uploading;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @noPreviewForThisFormatCheck.
  ///
  /// In en, this message translates to:
  /// **'No preview for this format. Check the file name.'**
  String get noPreviewForThisFormatCheck;

  /// No description provided for @thePickedImage.
  ///
  /// In en, this message translates to:
  /// **'The picked image'**
  String get thePickedImage;

  /// No description provided for @firstPageOfThePickedPdf.
  ///
  /// In en, this message translates to:
  /// **'First page of the picked PDF'**
  String get firstPageOfThePickedPdf;

  /// No description provided for @upper.
  ///
  /// In en, this message translates to:
  /// **'Upper'**
  String get upper;

  /// No description provided for @lower.
  ///
  /// In en, this message translates to:
  /// **'Lower'**
  String get lower;

  /// No description provided for @forMilkTeethTypeTheNumbers.
  ///
  /// In en, this message translates to:
  /// **'For milk teeth, type the numbers (51 to 85).'**
  String get forMilkTeethTypeTheNumbers;

  /// No description provided for @newVisitNote.
  ///
  /// In en, this message translates to:
  /// **'New visit note'**
  String get newVisitNote;

  /// No description provided for @noVisitNotesYet.
  ///
  /// In en, this message translates to:
  /// **'No visit notes yet.'**
  String get noVisitNotesYet;

  /// No description provided for @startANoteToRecordThe.
  ///
  /// In en, this message translates to:
  /// **'Start a note to record the complaint, findings and treatment.'**
  String get startANoteToRecordThe;

  /// No description provided for @visit.
  ///
  /// In en, this message translates to:
  /// **'Visit'**
  String get visit;

  /// No description provided for @prescriptionIssued.
  ///
  /// In en, this message translates to:
  /// **'prescription issued'**
  String get prescriptionIssued;

  /// No description provided for @signed.
  ///
  /// In en, this message translates to:
  /// **'Signed'**
  String get signed;

  /// No description provided for @draft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get draft;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved {safeFileName}'**
  String saved(Object safeFileName);

  /// No description provided for @theFileCouldNotBeSaved.
  ///
  /// In en, this message translates to:
  /// **'The file could not be saved. Try again.'**
  String get theFileCouldNotBeSaved;

  /// No description provided for @thePrinterCouldNotBeOpened.
  ///
  /// In en, this message translates to:
  /// **'The printer could not be opened. Save the file and print it from there.'**
  String get thePrinterCouldNotBeOpened;

  /// No description provided for @booked.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get booked;

  /// No description provided for @confirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get confirmed;

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get waiting;

  /// No description provided for @inChair.
  ///
  /// In en, this message translates to:
  /// **'In chair'**
  String get inChair;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @noShow.
  ///
  /// In en, this message translates to:
  /// **'No-show'**
  String get noShow;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @arrived.
  ///
  /// In en, this message translates to:
  /// **'Arrived'**
  String get arrived;

  /// No description provided for @seat.
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get seat;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @youDoNotHavePermissionTo.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to do this. Ask the clinic owner.'**
  String get youDoNotHavePermissionTo;

  /// No description provided for @theServerCouldNotDoThis.
  ///
  /// In en, this message translates to:
  /// **'The server could not do this. Try again, or ask the clinic owner if it keeps happening.'**
  String get theServerCouldNotDoThis;

  /// No description provided for @somethingWentWrongCheckTheInternet.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Check the internet connection and try again.'**
  String get somethingWentWrongCheckTheInternet;

  /// No description provided for @cash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get cash;

  /// No description provided for @card.
  ///
  /// In en, this message translates to:
  /// **'Card'**
  String get card;

  /// No description provided for @bankTransfer.
  ///
  /// In en, this message translates to:
  /// **'Bank transfer'**
  String get bankTransfer;

  /// No description provided for @queued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get queued;

  /// No description provided for @sent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get sent;

  /// No description provided for @delivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get delivered;

  /// No description provided for @read.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get read;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @notSentNoWhatsappConsent.
  ///
  /// In en, this message translates to:
  /// **'Not sent (no WhatsApp consent)'**
  String get notSentNoWhatsappConsent;

  /// No description provided for @notSentThePatientHasNot.
  ///
  /// In en, this message translates to:
  /// **'Not sent: the patient has not agreed to WhatsApp messages or replied STOP'**
  String get notSentThePatientHasNot;

  /// No description provided for @queuedOnWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'{what} queued on WhatsApp'**
  String queuedOnWhatsapp(Object what);

  /// No description provided for @thisPdfCannotBeShownHere.
  ///
  /// In en, this message translates to:
  /// **'This PDF cannot be shown here'**
  String get thisPdfCannotBeShownHere;

  /// No description provided for @itMayBeDamagedOrLocked.
  ///
  /// In en, this message translates to:
  /// **'It may be damaged or locked with a password. You can still print it or save it.'**
  String get itMayBeDamagedOrLocked;

  /// No description provided for @n1Page.
  ///
  /// In en, this message translates to:
  /// **'1 page'**
  String get n1Page;

  /// No description provided for @pageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {count}'**
  String pageOf(Object current, Object count);

  /// No description provided for @thisPageCouldNotBeDrawn.
  ///
  /// In en, this message translates to:
  /// **'This page could not be drawn.'**
  String get thisPageCouldNotBeDrawn;

  /// No description provided for @removeNamed.
  ///
  /// In en, this message translates to:
  /// **'Remove {label}?'**
  String removeNamed(Object label);

  /// No description provided for @theFindingIsHiddenFromThe.
  ///
  /// In en, this message translates to:
  /// **'The finding is hidden from the chart but kept in the record history.'**
  String get theFindingIsHiddenFromThe;

  /// No description provided for @adult.
  ///
  /// In en, this message translates to:
  /// **'Adult'**
  String get adult;

  /// No description provided for @mixed.
  ///
  /// In en, this message translates to:
  /// **'Mixed'**
  String get mixed;

  /// No description provided for @primary.
  ///
  /// In en, this message translates to:
  /// **'Primary'**
  String get primary;

  /// No description provided for @swipeTheChartToSeeAll.
  ///
  /// In en, this message translates to:
  /// **'Swipe the chart to see all teeth.'**
  String get swipeTheChartToSeeAll;

  /// No description provided for @findings.
  ///
  /// In en, this message translates to:
  /// **'Findings'**
  String get findings;

  /// No description provided for @tapAToothSurfaceToChart.
  ///
  /// In en, this message translates to:
  /// **'Tap a tooth surface to chart.'**
  String get tapAToothSurfaceToChart;

  /// No description provided for @removeChartedInError.
  ///
  /// In en, this message translates to:
  /// **'Remove (charted in error)'**
  String get removeChartedInError;

  /// No description provided for @treatmentPlanned.
  ///
  /// In en, this message translates to:
  /// **'treatment planned'**
  String get treatmentPlanned;

  /// No description provided for @caries.
  ///
  /// In en, this message translates to:
  /// **'Caries'**
  String get caries;

  /// No description provided for @existingWork.
  ///
  /// In en, this message translates to:
  /// **'Existing work'**
  String get existingWork;

  /// No description provided for @planned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get planned;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @missing.
  ///
  /// In en, this message translates to:
  /// **'Missing'**
  String get missing;

  /// No description provided for @condition.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get condition;

  /// No description provided for @surfaces.
  ///
  /// In en, this message translates to:
  /// **'Surfaces'**
  String get surfaces;

  /// No description provided for @found.
  ///
  /// In en, this message translates to:
  /// **'Found'**
  String get found;

  /// No description provided for @planTreatment.
  ///
  /// In en, this message translates to:
  /// **'Plan treatment'**
  String get planTreatment;

  /// No description provided for @doneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get doneToday;

  /// No description provided for @addToTreatmentPlan.
  ///
  /// In en, this message translates to:
  /// **'Add to treatment plan'**
  String get addToTreatmentPlan;

  /// No description provided for @procedure.
  ///
  /// In en, this message translates to:
  /// **'Procedure'**
  String get procedure;

  /// No description provided for @visitNumber.
  ///
  /// In en, this message translates to:
  /// **'Visit {value}'**
  String visitNumber(Object value);

  /// No description provided for @xRaysAndPhotos.
  ///
  /// In en, this message translates to:
  /// **'X-rays and photos'**
  String get xRaysAndPhotos;

  /// No description provided for @medicalAlert.
  ///
  /// In en, this message translates to:
  /// **'Medical alert'**
  String get medicalAlert;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @pleaseUseEnglishLettersBillsAnd.
  ///
  /// In en, this message translates to:
  /// **'Please use English letters: bills and prescriptions cannot print these.'**
  String get pleaseUseEnglishLettersBillsAnd;

  /// No description provided for @inEnglishLettersThisNamePrints.
  ///
  /// In en, this message translates to:
  /// **'In English letters. This name prints on bills and prescriptions.'**
  String get inEnglishLettersThisNamePrints;

  /// No description provided for @enterThePatientsName.
  ///
  /// In en, this message translates to:
  /// **'Enter the patient\'s name'**
  String get enterThePatientsName;

  /// No description provided for @patientsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Patient\'s language'**
  String get patientsLanguage;

  /// No description provided for @forMessagesAndPatientPagesBills.
  ///
  /// In en, this message translates to:
  /// **'For messages and patient pages. Bills and prescriptions stay in English.'**
  String get forMessagesAndPatientPagesBills;

  /// No description provided for @languageForMessagesAndPatientPages.
  ///
  /// In en, this message translates to:
  /// **'Language for messages and patient pages'**
  String get languageForMessagesAndPatientPages;

  /// No description provided for @nameOrMobile.
  ///
  /// In en, this message translates to:
  /// **'Name or mobile'**
  String get nameOrMobile;

  /// No description provided for @newLabel.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newLabel;

  /// No description provided for @noMatchUseNewToRegister.
  ///
  /// In en, this message translates to:
  /// **'No match. Use \"New\" to register.'**
  String get noMatchUseNewToRegister;

  /// No description provided for @newPatient.
  ///
  /// In en, this message translates to:
  /// **'New patient'**
  String get newPatient;

  /// No description provided for @mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get mobile;

  /// No description provided for @n10DigitMobile.
  ///
  /// In en, this message translates to:
  /// **'10-digit mobile'**
  String get n10DigitMobile;

  /// No description provided for @patientConsentsToDataProcessing.
  ///
  /// In en, this message translates to:
  /// **'Patient consents to data processing'**
  String get patientConsentsToDataProcessing;

  /// No description provided for @whatsappOrSmsMessages.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp or SMS messages'**
  String get whatsappOrSmsMessages;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// No description provided for @chart.
  ///
  /// In en, this message translates to:
  /// **'Chart'**
  String get chart;

  /// No description provided for @visits.
  ///
  /// In en, this message translates to:
  /// **'Visits'**
  String get visits;

  /// No description provided for @treatmentPlan.
  ///
  /// In en, this message translates to:
  /// **'Treatment plan'**
  String get treatmentPlan;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @bookVisit.
  ///
  /// In en, this message translates to:
  /// **'Book visit'**
  String get bookVisit;

  /// No description provided for @agreedToWhatsappSms.
  ///
  /// In en, this message translates to:
  /// **'Agreed to WhatsApp + SMS'**
  String get agreedToWhatsappSms;

  /// No description provided for @agreedToWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Agreed to WhatsApp'**
  String get agreedToWhatsapp;

  /// No description provided for @noConsentToMessages.
  ///
  /// In en, this message translates to:
  /// **'No consent to messages'**
  String get noConsentToMessages;

  /// No description provided for @patients.
  ///
  /// In en, this message translates to:
  /// **'Patients'**
  String get patients;

  /// No description provided for @searchByNamePhoneOrPatient.
  ///
  /// In en, this message translates to:
  /// **'Search by name, phone or patient ID'**
  String get searchByNamePhoneOrPatient;

  /// No description provided for @noPatientsFound.
  ///
  /// In en, this message translates to:
  /// **'No patients found.'**
  String get noPatientsFound;

  /// No description provided for @registerYourFirstPatientToGet.
  ///
  /// In en, this message translates to:
  /// **'Register your first patient to get started.'**
  String get registerYourFirstPatientToGet;

  /// No description provided for @checkTheSpellingOrTheLast.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling or the last digits of the mobile number, or register them as new.'**
  String get checkTheSpellingOrTheLast;

  /// No description provided for @thePatientMustConsentToData.
  ///
  /// In en, this message translates to:
  /// **'The patient must consent to data processing before registration.'**
  String get thePatientMustConsentToData;

  /// No description provided for @registerPatient.
  ///
  /// In en, this message translates to:
  /// **'Register patient'**
  String get registerPatient;

  /// No description provided for @fullNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Full name *'**
  String get fullNameRequired;

  /// No description provided for @mobileWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Mobile (WhatsApp) *'**
  String get mobileWhatsapp;

  /// No description provided for @enterA10DigitIndianMobile.
  ///
  /// In en, this message translates to:
  /// **'Enter a 10-digit Indian mobile number'**
  String get enterA10DigitIndianMobile;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @invalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid'**
  String get invalid;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @otherLabel.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherLabel;

  /// No description provided for @medicalAlertsAllergies.
  ///
  /// In en, this message translates to:
  /// **'Medical alerts / allergies'**
  String get medicalAlertsAllergies;

  /// No description provided for @eGPenicillinAllergyDiabetesBlood.
  ///
  /// In en, this message translates to:
  /// **'e.g. Penicillin allergy, diabetes, blood thinners (comma separated)'**
  String get eGPenicillinAllergyDiabetesBlood;

  /// No description provided for @consent.
  ///
  /// In en, this message translates to:
  /// **'Consent'**
  String get consent;

  /// No description provided for @dataProcessingRequired.
  ///
  /// In en, this message translates to:
  /// **'Data processing (required)'**
  String get dataProcessingRequired;

  /// No description provided for @whatsappOrSmsMessagesOptional.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp or SMS messages (optional)'**
  String get whatsappOrSmsMessagesOptional;

  /// No description provided for @addProcedure.
  ///
  /// In en, this message translates to:
  /// **'Add procedure'**
  String get addProcedure;

  /// No description provided for @nameOrCode.
  ///
  /// In en, this message translates to:
  /// **'Name or code'**
  String get nameOrCode;

  /// No description provided for @minutesCount.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String minutesCount(Object minutes);

  /// No description provided for @enterAnAmountInRupees.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount in rupees'**
  String get enterAnAmountInRupees;

  /// No description provided for @enterTheDiscountInRupees.
  ///
  /// In en, this message translates to:
  /// **'Enter the discount in rupees'**
  String get enterTheDiscountInRupees;

  /// No description provided for @priceAndMinutes.
  ///
  /// In en, this message translates to:
  /// **'{amount} · {chairMinutes} min'**
  String priceAndMinutes(Object amount, Object chairMinutes);

  /// No description provided for @discount.
  ///
  /// In en, this message translates to:
  /// **'Discount'**
  String get discount;

  /// No description provided for @offerAsAnAlternative.
  ///
  /// In en, this message translates to:
  /// **'Offer as an alternative'**
  String get offerAsAnAlternative;

  /// No description provided for @thePatientChoosesOneOptionIn.
  ///
  /// In en, this message translates to:
  /// **'The patient chooses one option in each set, e.g. root canal + crown or implant.'**
  String get thePatientChoosesOneOptionIn;

  /// No description provided for @setOfAlternatives.
  ///
  /// In en, this message translates to:
  /// **'Set of alternatives'**
  String get setOfAlternatives;

  /// No description provided for @itemsInTheSameSetAre.
  ///
  /// In en, this message translates to:
  /// **'Items in the same set are alternatives'**
  String get itemsInTheSameSetAre;

  /// No description provided for @option.
  ///
  /// In en, this message translates to:
  /// **'Option {value}'**
  String option(Object value);

  /// No description provided for @optionNameShownToThePatient.
  ///
  /// In en, this message translates to:
  /// **'Option name shown to the patient'**
  String get optionNameShownToThePatient;

  /// No description provided for @eGSaveTheTooth.
  ///
  /// In en, this message translates to:
  /// **'e.g. Save the tooth'**
  String get eGSaveTheTooth;

  /// No description provided for @noPlannedTreatmentYet.
  ///
  /// In en, this message translates to:
  /// **'No planned treatment yet.'**
  String get noPlannedTreatmentYet;

  /// No description provided for @onTheChartTabTapA.
  ///
  /// In en, this message translates to:
  /// **'On the Chart tab, tap a tooth and choose \"Plan treatment\", or add a procedure here.'**
  String get onTheChartTabTapA;

  /// No description provided for @startANewPlan.
  ///
  /// In en, this message translates to:
  /// **'Start a new plan'**
  String get startANewPlan;

  /// No description provided for @discountOnTheWholePlan.
  ///
  /// In en, this message translates to:
  /// **'Discount on the whole plan'**
  String get discountOnTheWholePlan;

  /// No description provided for @sharedAcrossTheTreatmentsInProportion.
  ///
  /// In en, this message translates to:
  /// **'Shared across the treatments in proportion to their price'**
  String get sharedAcrossTheTreatmentsInProportion;

  /// No description provided for @changedSinceVersionWasShownPresent.
  ///
  /// In en, this message translates to:
  /// **'Changed since version {version} was shown. Present it again before the patient signs.'**
  String changedSinceVersionWasShownPresent(Object version);

  /// No description provided for @discountOf.
  ///
  /// In en, this message translates to:
  /// **'discount {amount}'**
  String discountOf(Object amount);

  /// No description provided for @notAccepted.
  ///
  /// In en, this message translates to:
  /// **'Not accepted'**
  String get notAccepted;

  /// No description provided for @totalsUseTheFirstOptionIn.
  ///
  /// In en, this message translates to:
  /// **'Totals use the first option in each set of alternatives.'**
  String get totalsUseTheFirstOptionIn;

  /// No description provided for @subtotal.
  ///
  /// In en, this message translates to:
  /// **'Subtotal'**
  String get subtotal;

  /// No description provided for @itemDiscounts.
  ///
  /// In en, this message translates to:
  /// **'Item discounts'**
  String get itemDiscounts;

  /// No description provided for @planDiscount.
  ///
  /// In en, this message translates to:
  /// **'Plan discount'**
  String get planDiscount;

  /// No description provided for @estimatedTotal.
  ///
  /// In en, this message translates to:
  /// **'Estimated total'**
  String get estimatedTotal;

  /// No description provided for @acceptedTotal.
  ///
  /// In en, this message translates to:
  /// **'Accepted total'**
  String get acceptedTotal;

  /// No description provided for @visitsChairTime.
  ///
  /// In en, this message translates to:
  /// **'Visits · chair time'**
  String get visitsChairTime;

  /// No description provided for @presentSign.
  ///
  /// In en, this message translates to:
  /// **'Present & sign'**
  String get presentSign;

  /// No description provided for @printEstimate.
  ///
  /// In en, this message translates to:
  /// **'Print estimate'**
  String get printEstimate;

  /// No description provided for @printPlan.
  ///
  /// In en, this message translates to:
  /// **'Print plan'**
  String get printPlan;

  /// No description provided for @printSignedPlan.
  ///
  /// In en, this message translates to:
  /// **'Print signed plan'**
  String get printSignedPlan;

  /// No description provided for @sendOnWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Send on WhatsApp'**
  String get sendOnWhatsapp;

  /// No description provided for @noWhatsappConsent.
  ///
  /// In en, this message translates to:
  /// **'No WhatsApp consent'**
  String get noWhatsappConsent;

  /// No description provided for @shownToPatientV.
  ///
  /// In en, this message translates to:
  /// **'Shown to patient · v{version}'**
  String shownToPatientV(Object version);

  /// No description provided for @acceptedV.
  ///
  /// In en, this message translates to:
  /// **'Accepted · v{version}'**
  String acceptedV(Object version);

  /// No description provided for @acceptedInPartV.
  ///
  /// In en, this message translates to:
  /// **'Accepted in part · v{version}'**
  String acceptedInPartV(Object version);

  /// No description provided for @declinedV.
  ///
  /// In en, this message translates to:
  /// **'Declined · v{version}'**
  String declinedV(Object version);

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @recordedThePatientDeclinedThePlan.
  ///
  /// In en, this message translates to:
  /// **'Recorded: the patient declined the plan.'**
  String get recordedThePatientDeclinedThePlan;

  /// No description provided for @planAcceptedInPartAndSigned.
  ///
  /// In en, this message translates to:
  /// **'Plan accepted in part and signed.'**
  String get planAcceptedInPartAndSigned;

  /// No description provided for @planAcceptedAndSigned.
  ///
  /// In en, this message translates to:
  /// **'Plan accepted and signed.'**
  String get planAcceptedAndSigned;

  /// No description provided for @patientDeclinesThePlan.
  ///
  /// In en, this message translates to:
  /// **'Patient declines the plan?'**
  String get patientDeclinesThePlan;

  /// No description provided for @thePlanIsClosedAsDeclined.
  ///
  /// In en, this message translates to:
  /// **'The plan is closed as declined. You can start a new plan later.'**
  String get thePlanIsClosedAsDeclined;

  /// No description provided for @recordDecline.
  ///
  /// In en, this message translates to:
  /// **'Record decline'**
  String get recordDecline;

  /// No description provided for @treatmentPlanFor.
  ///
  /// In en, this message translates to:
  /// **'Treatment plan for {fullName}'**
  String treatmentPlanFor(Object fullName);

  /// No description provided for @patientDeclines.
  ///
  /// In en, this message translates to:
  /// **'Patient declines'**
  String get patientDeclines;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'{title} · version {version}'**
  String version(Object title, Object version);

  /// No description provided for @alreadyDone.
  ///
  /// In en, this message translates to:
  /// **'Already done'**
  String get alreadyDone;

  /// No description provided for @chooseOne.
  ///
  /// In en, this message translates to:
  /// **'Choose one: {group}'**
  String chooseOne(Object group);

  /// No description provided for @treatmentYouAreAccepting.
  ///
  /// In en, this message translates to:
  /// **'Treatment you are accepting'**
  String get treatmentYouAreAccepting;

  /// No description provided for @thePlanDiscountIsMoreThan.
  ///
  /// In en, this message translates to:
  /// **'The plan discount is more than the treatment selected. Ask the dentist to adjust the plan.'**
  String get thePlanDiscountIsMoreThan;

  /// No description provided for @nameOfPatientOrGuardian.
  ///
  /// In en, this message translates to:
  /// **'Name of patient or guardian'**
  String get nameOfPatientOrGuardian;

  /// No description provided for @clearSignature.
  ///
  /// In en, this message translates to:
  /// **'Clear signature'**
  String get clearSignature;

  /// No description provided for @tickAtLeastOneTreatmentOr.
  ///
  /// In en, this message translates to:
  /// **'Tick at least one treatment, or use \"Patient declines\".'**
  String get tickAtLeastOneTreatmentOr;

  /// No description provided for @stillNeededNameAndSignature.
  ///
  /// In en, this message translates to:
  /// **'Still needed: name and signature.'**
  String get stillNeededNameAndSignature;

  /// No description provided for @stillNeededName.
  ///
  /// In en, this message translates to:
  /// **'Still needed: name.'**
  String get stillNeededName;

  /// No description provided for @stillNeededSignature.
  ///
  /// In en, this message translates to:
  /// **'Still needed: signature.'**
  String get stillNeededSignature;

  /// No description provided for @acceptAndSign.
  ///
  /// In en, this message translates to:
  /// **'Accept and sign'**
  String get acceptAndSign;

  /// No description provided for @acceptSelectedAndSign.
  ///
  /// In en, this message translates to:
  /// **'Accept selected and sign'**
  String get acceptSelectedAndSign;

  /// No description provided for @recommended.
  ///
  /// In en, this message translates to:
  /// **'{label} · recommended'**
  String recommended(Object label);

  /// No description provided for @itemVisit.
  ///
  /// In en, this message translates to:
  /// **'{displayName} · visit {phase}'**
  String itemVisit(Object displayName, Object phase);

  /// No description provided for @reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get reports;

  /// No description provided for @copyAsCsvForExcelOr.
  ///
  /// In en, this message translates to:
  /// **'Copy as CSV (for Excel or your CA)'**
  String get copyAsCsvForExcelOr;

  /// No description provided for @reportCopiedAsCsvPasteIt.
  ///
  /// In en, this message translates to:
  /// **'Report copied as CSV. Paste it into a spreadsheet.'**
  String get reportCopiedAsCsvPasteIt;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @thisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get thisMonth;

  /// No description provided for @last30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get last30Days;

  /// No description provided for @pickDates.
  ///
  /// In en, this message translates to:
  /// **'Pick dates'**
  String get pickDates;

  /// No description provided for @collected.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get collected;

  /// No description provided for @netOfRefunds.
  ///
  /// In en, this message translates to:
  /// **'net of refunds'**
  String get netOfRefunds;

  /// No description provided for @inThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'in this period'**
  String get inThisPeriod;

  /// No description provided for @allUnpaidBillsAnyDate.
  ///
  /// In en, this message translates to:
  /// **'all unpaid bills, any date'**
  String get allUnpaidBillsAnyDate;

  /// No description provided for @planAcceptance.
  ///
  /// In en, this message translates to:
  /// **'Plan acceptance'**
  String get planAcceptance;

  /// No description provided for @ofDecided.
  ///
  /// In en, this message translates to:
  /// **'{accepted} of {decided} decided'**
  String ofDecided(Object accepted, Object decided);

  /// No description provided for @appointments.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get appointments;

  /// No description provided for @seenWalkIns.
  ///
  /// In en, this message translates to:
  /// **'{completed} seen · {walkIns} walk-ins'**
  String seenWalkIns(Object completed, Object walkIns);

  /// No description provided for @noShowRate.
  ///
  /// In en, this message translates to:
  /// **'No-show rate'**
  String get noShowRate;

  /// No description provided for @missedCancelled.
  ///
  /// In en, this message translates to:
  /// **'{noShows} missed · {cancelled} cancelled'**
  String missedCancelled(Object noShows, Object cancelled);

  /// No description provided for @chairUtilisation.
  ///
  /// In en, this message translates to:
  /// **'Chair utilisation'**
  String get chairUtilisation;

  /// No description provided for @bookedOpenChairTime.
  ///
  /// In en, this message translates to:
  /// **'booked ÷ open chair time'**
  String get bookedOpenChairTime;

  /// No description provided for @recallConversion.
  ///
  /// In en, this message translates to:
  /// **'Recall conversion'**
  String get recallConversion;

  /// No description provided for @ofBooked.
  ///
  /// In en, this message translates to:
  /// **'{booked} of {due} booked'**
  String ofBooked(Object booked, Object due);

  /// No description provided for @revenueByProcedure.
  ///
  /// In en, this message translates to:
  /// **'Revenue by procedure'**
  String get revenueByProcedure;

  /// No description provided for @nothingBilledInThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'Nothing billed in this period.'**
  String get nothingBilledInThisPeriod;

  /// No description provided for @andMoreInTheCsv.
  ///
  /// In en, this message translates to:
  /// **'and {count} more in the CSV'**
  String andMoreInTheCsv(Object count);

  /// No description provided for @collectedByMethod.
  ///
  /// In en, this message translates to:
  /// **'Collected by method'**
  String get collectedByMethod;

  /// No description provided for @nothingReceivedInThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'Nothing received in this period.'**
  String get nothingReceivedInThisPeriod;

  /// No description provided for @chairUtilisationByDay.
  ///
  /// In en, this message translates to:
  /// **'Chair utilisation by day'**
  String get chairUtilisationByDay;

  /// No description provided for @theClinicWasClosedAllPeriod.
  ///
  /// In en, this message translates to:
  /// **'The clinic was closed all period.'**
  String get theClinicWasClosedAllPeriod;

  /// No description provided for @outstandingByAge.
  ///
  /// In en, this message translates to:
  /// **'Outstanding by age'**
  String get outstandingByAge;

  /// No description provided for @upTo30Days.
  ///
  /// In en, this message translates to:
  /// **'Up to 30 days'**
  String get upTo30Days;

  /// No description provided for @n3160Days.
  ///
  /// In en, this message translates to:
  /// **'31–60 days'**
  String get n3160Days;

  /// No description provided for @n6190Days.
  ///
  /// In en, this message translates to:
  /// **'61–90 days'**
  String get n6190Days;

  /// No description provided for @over90Days.
  ///
  /// In en, this message translates to:
  /// **'Over 90 days'**
  String get over90Days;

  /// No description provided for @oldestUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Oldest unpaid'**
  String get oldestUnpaid;

  /// No description provided for @treatmentPlans.
  ///
  /// In en, this message translates to:
  /// **'Treatment plans'**
  String get treatmentPlans;

  /// No description provided for @presented.
  ///
  /// In en, this message translates to:
  /// **'Presented'**
  String get presented;

  /// No description provided for @acceptedFullyOrInPart.
  ///
  /// In en, this message translates to:
  /// **'Accepted (fully or in part)'**
  String get acceptedFullyOrInPart;

  /// No description provided for @declined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get declined;

  /// No description provided for @waitingForThePatient.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the patient'**
  String get waitingForThePatient;

  /// No description provided for @recallsDueInThisPeriod.
  ///
  /// In en, this message translates to:
  /// **'Recalls due in this period'**
  String get recallsDueInThisPeriod;

  /// No description provided for @recallsDueCount.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get recallsDueCount;

  /// No description provided for @contacted.
  ///
  /// In en, this message translates to:
  /// **'Contacted'**
  String get contacted;

  /// No description provided for @bookedOrSeen.
  ///
  /// In en, this message translates to:
  /// **'Booked or seen'**
  String get bookedOrSeen;

  /// No description provided for @dismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed'**
  String get dismissed;

  /// No description provided for @tipLongPressAnAppointmentOn.
  ///
  /// In en, this message translates to:
  /// **'Tip: long-press an appointment on the grid and drag it to move it.'**
  String get tipLongPressAnAppointmentOn;

  /// No description provided for @sendAfterCareOnWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Send after-care on WhatsApp'**
  String get sendAfterCareOnWhatsapp;

  /// No description provided for @afterCareLink.
  ///
  /// In en, this message translates to:
  /// **'After-care link'**
  String get afterCareLink;

  /// No description provided for @openPatient.
  ///
  /// In en, this message translates to:
  /// **'Open patient'**
  String get openPatient;

  /// No description provided for @cancelAppointment.
  ///
  /// In en, this message translates to:
  /// **'Cancel appointment'**
  String get cancelAppointment;

  /// No description provided for @markNoShow.
  ///
  /// In en, this message translates to:
  /// **'Mark no-show'**
  String get markNoShow;

  /// No description provided for @pickAnotherTime.
  ///
  /// In en, this message translates to:
  /// **'{value} Pick another time.'**
  String pickAnotherTime(Object value);

  /// No description provided for @addToWaitlist.
  ///
  /// In en, this message translates to:
  /// **'Add to waitlist'**
  String get addToWaitlist;

  /// No description provided for @walkIn.
  ///
  /// In en, this message translates to:
  /// **'Walk-in'**
  String get walkIn;

  /// No description provided for @bookRecall.
  ///
  /// In en, this message translates to:
  /// **'Book recall'**
  String get bookRecall;

  /// No description provided for @bookAppointment.
  ///
  /// In en, this message translates to:
  /// **'Book appointment'**
  String get bookAppointment;

  /// No description provided for @changePatient.
  ///
  /// In en, this message translates to:
  /// **'Change patient'**
  String get changePatient;

  /// No description provided for @notDecided.
  ///
  /// In en, this message translates to:
  /// **'Not decided'**
  String get notDecided;

  /// No description provided for @length.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get length;

  /// No description provided for @chair.
  ///
  /// In en, this message translates to:
  /// **'Chair'**
  String get chair;

  /// No description provided for @dentist.
  ///
  /// In en, this message translates to:
  /// **'Dentist'**
  String get dentist;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time · {date}'**
  String time(Object date);

  /// No description provided for @changeDay.
  ///
  /// In en, this message translates to:
  /// **'Change day'**
  String get changeDay;

  /// No description provided for @clinicClosedOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'Clinic closed on this day.'**
  String get clinicClosedOnThisDay;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @checkIn.
  ///
  /// In en, this message translates to:
  /// **'Check in'**
  String get checkIn;

  /// No description provided for @noChair.
  ///
  /// In en, this message translates to:
  /// **'No chair'**
  String get noChair;

  /// No description provided for @unassigned.
  ///
  /// In en, this message translates to:
  /// **'Unassigned'**
  String get unassigned;

  /// No description provided for @theClinicIsClosedAt.
  ///
  /// In en, this message translates to:
  /// **'The clinic is closed at {date}.'**
  String theClinicIsClosedAt(Object date);

  /// No description provided for @thatTimeHasPassedUseWalk.
  ///
  /// In en, this message translates to:
  /// **'That time has passed. Use Walk-in for patients who are here now.'**
  String get thatTimeHasPassedUseWalk;

  /// No description provided for @doesNotFitInsideClinicHours.
  ///
  /// In en, this message translates to:
  /// **'{patientName} does not fit inside clinic hours at {date}.'**
  String doesNotFitInsideClinicHours(Object patientName, Object date);

  /// No description provided for @movedTo.
  ///
  /// In en, this message translates to:
  /// **'Moved {patientName} to {name}, {date}.'**
  String movedTo(Object patientName, Object name, Object date);

  /// No description provided for @theClinicIsClosedOnThis.
  ///
  /// In en, this message translates to:
  /// **'The clinic is closed on this day.'**
  String get theClinicIsClosedOnThis;

  /// No description provided for @openingDaysAreInSettingsChairs.
  ///
  /// In en, this message translates to:
  /// **'Opening days are in Settings → Chairs and opening hours.'**
  String get openingDaysAreInSettingsChairs;

  /// No description provided for @preferenceEGEveningsSaturday.
  ///
  /// In en, this message translates to:
  /// **'Preference (e.g. evenings, Saturday)'**
  String get preferenceEGEveningsSaturday;

  /// No description provided for @nobodyIsWaiting.
  ///
  /// In en, this message translates to:
  /// **'Nobody is waiting.'**
  String get nobodyIsWaiting;

  /// No description provided for @addPatientsWhoWantAnEarlier.
  ///
  /// In en, this message translates to:
  /// **'Add patients who want an earlier slot, then book them when one opens.'**
  String get addPatientsWhoWantAnEarlier;

  /// No description provided for @since.
  ///
  /// In en, this message translates to:
  /// **'since {format}'**
  String since(Object format);

  /// No description provided for @noRecallsDue.
  ///
  /// In en, this message translates to:
  /// **'No recalls due.'**
  String get noRecallsDue;

  /// No description provided for @overdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get overdue;

  /// No description provided for @dueThisWeek.
  ///
  /// In en, this message translates to:
  /// **'Due this week'**
  String get dueThisWeek;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @patientsWhoAgreedToWhatsappGet.
  ///
  /// In en, this message translates to:
  /// **'Patients who agreed to WhatsApp get a recall message automatically a week before the due date. Send one now, or call and mark them contacted.'**
  String get patientsWhoAgreedToWhatsappGet;

  /// No description provided for @daysOverdue.
  ///
  /// In en, this message translates to:
  /// **'{days} days overdue'**
  String daysOverdue(Object days);

  /// No description provided for @dueToday.
  ///
  /// In en, this message translates to:
  /// **'due today'**
  String get dueToday;

  /// No description provided for @dueInDays.
  ///
  /// In en, this message translates to:
  /// **'due in {days} days'**
  String dueInDays(Object days);

  /// No description provided for @recall.
  ///
  /// In en, this message translates to:
  /// **'Recall'**
  String get recall;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @markContacted.
  ///
  /// In en, this message translates to:
  /// **'Mark contacted'**
  String get markContacted;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @day.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get day;

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get week;

  /// No description provided for @waitlist.
  ///
  /// In en, this message translates to:
  /// **'Waitlist{waiting}'**
  String waitlist(Object waiting);

  /// No description provided for @recalls.
  ///
  /// In en, this message translates to:
  /// **'Recalls{recallsDue}'**
  String recalls(Object recallsDue);

  /// No description provided for @weekOf.
  ///
  /// In en, this message translates to:
  /// **'Week of {date}'**
  String weekOf(Object date);

  /// No description provided for @todayDate.
  ///
  /// In en, this message translates to:
  /// **'Today, {date}'**
  String todayDate(Object date);

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @chairs.
  ///
  /// In en, this message translates to:
  /// **'Chairs'**
  String get chairs;

  /// No description provided for @dentists.
  ///
  /// In en, this message translates to:
  /// **'Dentists'**
  String get dentists;

  /// No description provided for @cancelThisAppointment.
  ///
  /// In en, this message translates to:
  /// **'Cancel this appointment?'**
  String get cancelThisAppointment;

  /// No description provided for @markAsNoShow.
  ///
  /// In en, this message translates to:
  /// **'Mark as no-show?'**
  String get markAsNoShow;

  /// No description provided for @onTheChairTimeIsFreed.
  ///
  /// In en, this message translates to:
  /// **'{patientName}, {date} on {date2}. The chair time is freed and this cannot be undone.'**
  String onTheChairTimeIsFreed(Object patientName, Object date, Object date2);

  /// No description provided for @keepAppointment.
  ///
  /// In en, this message translates to:
  /// **'Keep appointment'**
  String get keepAppointment;

  /// No description provided for @appointmentsThisWeek.
  ///
  /// In en, this message translates to:
  /// **'{totalLive} appointments this week'**
  String appointmentsThisWeek(Object totalLive);

  /// No description provided for @closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closed;

  /// No description provided for @bookedChairs.
  ///
  /// In en, this message translates to:
  /// **'{count} booked · {value}% chairs'**
  String bookedChairs(Object count, Object value);

  /// No description provided for @moreCount.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String moreCount(Object count);

  /// No description provided for @auditLog.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get auditLog;

  /// No description provided for @searchStaffPatientOrChange.
  ///
  /// In en, this message translates to:
  /// **'Search staff, patient or change'**
  String get searchStaffPatientOrChange;

  /// No description provided for @everything.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get everything;

  /// No description provided for @entriesCannotBeEditedOrDeleted.
  ///
  /// In en, this message translates to:
  /// **'Entries cannot be edited or deleted. Opening a patient record is logged too.'**
  String get entriesCannotBeEditedOrDeleted;

  /// No description provided for @nothingRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet.'**
  String get nothingRecordedYet;

  /// No description provided for @loadOlderEntries.
  ///
  /// In en, this message translates to:
  /// **'Load older entries'**
  String get loadOlderEntries;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @invoiceSeriesAndGstin.
  ///
  /// In en, this message translates to:
  /// **'Invoice series and GSTIN'**
  String get invoiceSeriesAndGstin;

  /// No description provided for @billingSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Billing settings saved'**
  String get billingSettingsSaved;

  /// No description provided for @dentalTreatmentIsExemptFromGst.
  ///
  /// In en, this message translates to:
  /// **'Dental treatment is exempt from GST, so many clinics are not registered. You need a GSTIN only to bill taxable items such as whitening or products. Confirm each procedure\'s GST setting with your CA.'**
  String get dentalTreatmentIsExemptFromGst;

  /// No description provided for @clinicGstin.
  ///
  /// In en, this message translates to:
  /// **'Clinic GSTIN'**
  String get clinicGstin;

  /// No description provided for @leaveEmptyIfNotRegistered.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if not registered'**
  String get leaveEmptyIfNotRegistered;

  /// No description provided for @stateOfTheClinic.
  ///
  /// In en, this message translates to:
  /// **'State of the clinic'**
  String get stateOfTheClinic;

  /// No description provided for @invoicePrefix.
  ///
  /// In en, this message translates to:
  /// **'Invoice prefix'**
  String get invoicePrefix;

  /// No description provided for @firstInvoiceThisYear.
  ///
  /// In en, this message translates to:
  /// **'First invoice this year: {example}'**
  String firstInvoiceThisYear(Object example);

  /// No description provided for @numbersRunInSequenceForEach.
  ///
  /// In en, this message translates to:
  /// **'Numbers run in sequence for each financial year (April–March) and are never reused. Change the prefix only at the start of a financial year.'**
  String get numbersRunInSequenceForEach;

  /// No description provided for @mon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get mon;

  /// No description provided for @tue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get tue;

  /// No description provided for @wed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get wed;

  /// No description provided for @thu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get thu;

  /// No description provided for @fri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get fri;

  /// No description provided for @sat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get sat;

  /// No description provided for @sun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get sun;

  /// No description provided for @chairsAndOpeningHours.
  ///
  /// In en, this message translates to:
  /// **'Chairs and opening hours'**
  String get chairsAndOpeningHours;

  /// No description provided for @onlyManagersChangeThese.
  ///
  /// In en, this message translates to:
  /// **'Only an owner or a manager can change these.'**
  String get onlyManagersChangeThese;

  /// No description provided for @addChair.
  ///
  /// In en, this message translates to:
  /// **'Add chair'**
  String get addChair;

  /// No description provided for @eachChairIsAColumnIn.
  ///
  /// In en, this message translates to:
  /// **'Each chair is a column in the schedule. Reports count open time per active chair.'**
  String get eachChairIsAColumnIn;

  /// No description provided for @retiredKeptForPastAppointments.
  ///
  /// In en, this message translates to:
  /// **'Retired: kept for past appointments'**
  String get retiredKeptForPastAppointments;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @retire.
  ///
  /// In en, this message translates to:
  /// **'Retire'**
  String get retire;

  /// No description provided for @bringBack.
  ///
  /// In en, this message translates to:
  /// **'Bring back'**
  String get bringBack;

  /// No description provided for @renameChair.
  ///
  /// In en, this message translates to:
  /// **'Rename chair'**
  String get renameChair;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @openingHoursSaved.
  ///
  /// In en, this message translates to:
  /// **'Opening hours saved.'**
  String get openingHoursSaved;

  /// No description provided for @openingHours.
  ///
  /// In en, this message translates to:
  /// **'Opening hours'**
  String get openingHours;

  /// No description provided for @bookingsMustFitInsideASession.
  ///
  /// In en, this message translates to:
  /// **'Bookings must fit inside a session. Changing hours does not move existing appointments.'**
  String get bookingsMustFitInsideASession;

  /// No description provided for @openOn.
  ///
  /// In en, this message translates to:
  /// **'Open on'**
  String get openOn;

  /// No description provided for @sessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get sessions;

  /// No description provided for @morning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get morning;

  /// No description provided for @evening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get evening;

  /// No description provided for @session.
  ///
  /// In en, this message translates to:
  /// **'Session {value}'**
  String session(Object value);

  /// No description provided for @removeSession.
  ///
  /// In en, this message translates to:
  /// **'Remove session'**
  String get removeSession;

  /// No description provided for @addSession.
  ///
  /// In en, this message translates to:
  /// **'Add session'**
  String get addSession;

  /// No description provided for @bookingSlots.
  ///
  /// In en, this message translates to:
  /// **'Booking slots'**
  String get bookingSlots;

  /// No description provided for @saveHours.
  ///
  /// In en, this message translates to:
  /// **'Save hours'**
  String get saveHours;

  /// No description provided for @undoChanges.
  ///
  /// In en, this message translates to:
  /// **'Undo changes'**
  String get undoChanges;

  /// No description provided for @whatsappAndSmsMessages.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp and SMS messages'**
  String get whatsappAndSmsMessages;

  /// No description provided for @patientsGetTheseOnlyIfThey.
  ///
  /// In en, this message translates to:
  /// **'Patients get these only if they agreed to messages and have not replied STOP. Reminders go out the day before and two hours before a visit; recalls go out a week before they are due. When WhatsApp cannot deliver a message, it goes by SMS instead if the message has an SMS template and the patient agreed to the newer wording that mentions SMS.'**
  String get patientsGetTheseOnlyIfThey;

  /// No description provided for @switchAMessageOnOnlyAfter.
  ///
  /// In en, this message translates to:
  /// **'Switch a message on only after WhatsApp has approved this wording in {language} under the same template name. Until then these patients get the English message. An SMS in this language has about 70 characters per part instead of 160, so it costs more.'**
  String switchAMessageOnOnlyAfter(Object language);

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @recentMessages.
  ///
  /// In en, this message translates to:
  /// **'Recent messages'**
  String get recentMessages;

  /// No description provided for @nothingSentYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing sent yet.'**
  String get nothingSentYet;

  /// No description provided for @smsAsWhatsappFailed.
  ///
  /// In en, this message translates to:
  /// **'SMS, as WhatsApp failed'**
  String get smsAsWhatsappFailed;

  /// No description provided for @approvedWhatsappTemplateName.
  ///
  /// In en, this message translates to:
  /// **'Approved WhatsApp template name'**
  String get approvedWhatsappTemplateName;

  /// No description provided for @whatsappWordingExactlyAsApproved.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp wording, exactly as approved'**
  String get whatsappWordingExactlyAsApproved;

  /// No description provided for @smsWhenWhatsappFails.
  ///
  /// In en, this message translates to:
  /// **'SMS when WhatsApp fails'**
  String get smsWhenWhatsappFails;

  /// No description provided for @registerThisWordingOnDltThrough.
  ///
  /// In en, this message translates to:
  /// **'Register this wording on DLT through MSG91 (write each placeholder as ##name##), then paste the template id MSG91 gives you. Leave the id empty to send no SMS for this message.'**
  String get registerThisWordingOnDltThrough;

  /// No description provided for @msg91TemplateId.
  ///
  /// In en, this message translates to:
  /// **'MSG91 template id'**
  String get msg91TemplateId;

  /// No description provided for @notSetUp.
  ///
  /// In en, this message translates to:
  /// **'not set up'**
  String get notSetUp;

  /// No description provided for @smsWordingExactlyAsRegistered.
  ///
  /// In en, this message translates to:
  /// **'SMS wording, exactly as registered'**
  String get smsWordingExactlyAsRegistered;

  /// No description provided for @procedureCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Procedure catalogue'**
  String get procedureCatalogue;

  /// No description provided for @gstExempt.
  ///
  /// In en, this message translates to:
  /// **'GST exempt'**
  String get gstExempt;

  /// No description provided for @recallAfterDays.
  ///
  /// In en, this message translates to:
  /// **'recall {followUpDays} d'**
  String recallAfterDays(Object followUpDays);

  /// No description provided for @newProcedure.
  ///
  /// In en, this message translates to:
  /// **'New procedure'**
  String get newProcedure;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @n28Letters.
  ///
  /// In en, this message translates to:
  /// **'2–8 letters'**
  String get n28Letters;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @enterAPrice.
  ///
  /// In en, this message translates to:
  /// **'Enter a price'**
  String get enterAPrice;

  /// No description provided for @chairTime.
  ///
  /// In en, this message translates to:
  /// **'Chair time'**
  String get chairTime;

  /// No description provided for @atLeast5.
  ///
  /// In en, this message translates to:
  /// **'At least 5'**
  String get atLeast5;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @recallAfter.
  ///
  /// In en, this message translates to:
  /// **'Recall after'**
  String get recallAfter;

  /// No description provided for @exemptHealthcare.
  ///
  /// In en, this message translates to:
  /// **'Exempt (healthcare)'**
  String get exemptHealthcare;

  /// No description provided for @sacHsn.
  ///
  /// In en, this message translates to:
  /// **'SAC / HSN'**
  String get sacHsn;

  /// No description provided for @n48Digits.
  ///
  /// In en, this message translates to:
  /// **'4–8 digits'**
  String get n48Digits;

  /// No description provided for @afterCareForThePatient.
  ///
  /// In en, this message translates to:
  /// **'After-care for the patient'**
  String get afterCareForThePatient;

  /// No description provided for @oneInstructionPerLine.
  ///
  /// In en, this message translates to:
  /// **'One instruction per line'**
  String get oneInstructionPerLine;

  /// No description provided for @shownOnThePatientDocumentsPage.
  ///
  /// In en, this message translates to:
  /// **'Shown on the patient documents page after a completed visit.'**
  String get shownOnThePatientDocumentsPage;

  /// No description provided for @teluguForPatients.
  ///
  /// In en, this message translates to:
  /// **'Telugu for patients'**
  String get teluguForPatients;

  /// No description provided for @notWrittenPatientsSeeEnglish.
  ///
  /// In en, this message translates to:
  /// **'Not written: patients see English'**
  String get notWrittenPatientsSeeEnglish;

  /// No description provided for @shownToPatientsWhoReadTelugu.
  ///
  /// In en, this message translates to:
  /// **'Shown to patients who read Telugu'**
  String get shownToPatientsWhoReadTelugu;

  /// No description provided for @draftPatientsSeeEnglishUntilIt.
  ///
  /// In en, this message translates to:
  /// **'Draft: patients see English until it is checked'**
  String get draftPatientsSeeEnglishUntilIt;

  /// No description provided for @nameInTelugu.
  ///
  /// In en, this message translates to:
  /// **'Name in Telugu'**
  String get nameInTelugu;

  /// No description provided for @theEnglishNameIsShownBeneath.
  ///
  /// In en, this message translates to:
  /// **'The English name is shown beneath it. Bills stay in English.'**
  String get theEnglishNameIsShownBeneath;

  /// No description provided for @afterCareInTelugu.
  ///
  /// In en, this message translates to:
  /// **'After-care in Telugu'**
  String get afterCareInTelugu;

  /// No description provided for @checkedShowToPatients.
  ///
  /// In en, this message translates to:
  /// **'Checked: show to patients'**
  String get checkedShowToPatients;

  /// No description provided for @turnsOffWhenTheEnglishName.
  ///
  /// In en, this message translates to:
  /// **'Turns off when the English name or after-care changes.'**
  String get turnsOffWhenTheEnglishName;

  /// No description provided for @doneOnASpecificTooth.
  ///
  /// In en, this message translates to:
  /// **'Done on a specific tooth'**
  String get doneOnASpecificTooth;

  /// No description provided for @confirmGstTreatmentWithYourCa.
  ///
  /// In en, this message translates to:
  /// **'Confirm GST treatment with your CA. Clinical dental treatment is usually exempt; cosmetic work is usually taxable.'**
  String get confirmGstTreatmentWithYourCa;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @pricesChairTimeGstAndRecall.
  ///
  /// In en, this message translates to:
  /// **'Prices, chair time, GST and recall intervals'**
  String get pricesChairTimeGstAndRecall;

  /// No description provided for @staffAndRoles.
  ///
  /// In en, this message translates to:
  /// **'Staff and roles'**
  String get staffAndRoles;

  /// No description provided for @invitePeopleAndChooseWhatThey.
  ///
  /// In en, this message translates to:
  /// **'Invite people and choose what they can do'**
  String get invitePeopleAndChooseWhatThey;

  /// No description provided for @chairsSessionsSlotLengthAndClosed.
  ///
  /// In en, this message translates to:
  /// **'Chairs, sessions, slot length and closed days'**
  String get chairsSessionsSlotLengthAndClosed;

  /// No description provided for @templatesSmsFallbackRemindersAndWhat.
  ///
  /// In en, this message translates to:
  /// **'Templates, SMS fallback, reminders and what was sent'**
  String get templatesSmsFallbackRemindersAndWhat;

  /// No description provided for @gstRegistrationStateAndInvoiceNumbering.
  ///
  /// In en, this message translates to:
  /// **'GST registration, state and invoice numbering'**
  String get gstRegistrationStateAndInvoiceNumbering;

  /// No description provided for @whoChangedOrOpenedWhatAnd.
  ///
  /// In en, this message translates to:
  /// **'Who changed or opened what, and when'**
  String get whoChangedOrOpenedWhatAnd;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @removesClinicDataSavedOnThis.
  ///
  /// In en, this message translates to:
  /// **'Removes clinic data saved on this device'**
  String get removesClinicDataSavedOnThis;

  /// No description provided for @nameRemovesClinicData.
  ///
  /// In en, this message translates to:
  /// **'{name} · removes clinic data saved on this device'**
  String nameRemovesClinicData(Object name);

  /// No description provided for @signOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutQuestion;

  /// No description provided for @patientDataSavedOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Patient data saved on this device for offline use will be removed.'**
  String get patientDataSavedOnThisDevice;

  /// No description provided for @staySignedIn.
  ///
  /// In en, this message translates to:
  /// **'Stay signed in'**
  String get staySignedIn;

  /// No description provided for @signOutAndDiscard.
  ///
  /// In en, this message translates to:
  /// **'Sign out and discard'**
  String get signOutAndDiscard;

  /// No description provided for @invitationReady.
  ///
  /// In en, this message translates to:
  /// **'Invitation ready'**
  String get invitationReady;

  /// No description provided for @askToInstallDantaraOrOpen.
  ///
  /// In en, this message translates to:
  /// **'Ask {name} to install Dantara or open it in a browser and sign in with {email}. They join as {roleLabel} the first time they sign in. The invitation lasts until {format}.'**
  String askToInstallDantaraOrOpen(Object name, Object email, Object roleLabel, Object format);

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @cancelInvitationQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel invitation?'**
  String get cancelInvitationQuestion;

  /// No description provided for @willNoLongerBeAbleTo.
  ///
  /// In en, this message translates to:
  /// **'{email} will no longer be able to join by signing in.'**
  String willNoLongerBeAbleTo(Object email);

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @cancelInvitation.
  ///
  /// In en, this message translates to:
  /// **'Cancel invitation'**
  String get cancelInvitation;

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @registrationShort.
  ///
  /// In en, this message translates to:
  /// **'Reg. {registrationNumber}'**
  String registrationShort(Object registrationNumber);

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @onlyManagersChangeStaff.
  ///
  /// In en, this message translates to:
  /// **'Only an owner or a manager can change staff.'**
  String get onlyManagersChangeStaff;

  /// No description provided for @team.
  ///
  /// In en, this message translates to:
  /// **'Team ({count})'**
  String team(Object count);

  /// No description provided for @waitingToJoin.
  ///
  /// In en, this message translates to:
  /// **'Waiting to join'**
  String get waitingToJoin;

  /// No description provided for @expiredInviteAgain.
  ///
  /// In en, this message translates to:
  /// **'expired, invite again'**
  String get expiredInviteAgain;

  /// No description provided for @until.
  ///
  /// In en, this message translates to:
  /// **'until {format}'**
  String until(Object format);

  /// No description provided for @switchedOff.
  ///
  /// In en, this message translates to:
  /// **'Switched off'**
  String get switchedOff;

  /// No description provided for @theyCannotSignInTheirNotes.
  ///
  /// In en, this message translates to:
  /// **'They cannot sign in. Their notes, bills and history stay.'**
  String get theyCannotSignInTheirNotes;

  /// No description provided for @role.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get role;

  /// No description provided for @inviteToTheClinic.
  ///
  /// In en, this message translates to:
  /// **'Invite to the clinic'**
  String get inviteToTheClinic;

  /// No description provided for @emailTheySignInWith.
  ///
  /// In en, this message translates to:
  /// **'Email they sign in with'**
  String get emailTheySignInWith;

  /// No description provided for @nameShownInTheApp.
  ///
  /// In en, this message translates to:
  /// **'Name shown in the app'**
  String get nameShownInTheApp;

  /// No description provided for @eGDrAnuVarghese.
  ///
  /// In en, this message translates to:
  /// **'e.g. Dr. Anu Varghese'**
  String get eGDrAnuVarghese;

  /// No description provided for @dentalCouncilRegistrationNoOptional.
  ///
  /// In en, this message translates to:
  /// **'Dental Council registration no. (optional)'**
  String get dentalCouncilRegistrationNoOptional;

  /// No description provided for @printedOnPrescriptions.
  ///
  /// In en, this message translates to:
  /// **'Printed on prescriptions'**
  String get printedOnPrescriptions;

  /// No description provided for @yourDetails.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get yourDetails;

  /// No description provided for @dentalCouncilRegistrationNo.
  ///
  /// In en, this message translates to:
  /// **'Dental Council registration no.'**
  String get dentalCouncilRegistrationNo;

  /// No description provided for @canSignIn.
  ///
  /// In en, this message translates to:
  /// **'Can sign in'**
  String get canSignIn;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @switchedOffTheirRecordsStay.
  ///
  /// In en, this message translates to:
  /// **'Switched off: their records stay'**
  String get switchedOffTheirRecordsStay;

  /// No description provided for @youCannotChangeYourOwnRole.
  ///
  /// In en, this message translates to:
  /// **'You cannot change your own role or switch yourself off.'**
  String get youCannotChangeYourOwnRole;

  /// No description provided for @onlyAnOwnerCanChangeAn.
  ///
  /// In en, this message translates to:
  /// **'Only an owner can change an owner.'**
  String get onlyAnOwnerCanChangeAn;

  /// No description provided for @findPatient.
  ///
  /// In en, this message translates to:
  /// **'Find patient'**
  String get findPatient;

  /// No description provided for @demoModeSampleDataOnlyNothing.
  ///
  /// In en, this message translates to:
  /// **'Demo mode: sample data only, nothing is saved.'**
  String get demoModeSampleDataOnlyNothing;

  /// No description provided for @notSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get notSaved;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @offlineShowingSavedCopies.
  ///
  /// In en, this message translates to:
  /// **'Offline: showing saved copies.{waiting}'**
  String offlineShowingSavedCopies(Object waiting);

  /// No description provided for @tryNow.
  ///
  /// In en, this message translates to:
  /// **'Try now'**
  String get tryNow;

  /// No description provided for @comingUp.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get comingUp;

  /// No description provided for @now.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get now;

  /// No description provided for @finished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get finished;

  /// No description provided for @showAllVisits.
  ///
  /// In en, this message translates to:
  /// **'Show all visits'**
  String get showAllVisits;

  /// No description provided for @noAppointmentsToday.
  ///
  /// In en, this message translates to:
  /// **'No appointments today'**
  String get noAppointmentsToday;

  /// No description provided for @nobodyHereRightNow.
  ///
  /// In en, this message translates to:
  /// **'Nobody here right now'**
  String get nobodyHereRightNow;

  /// No description provided for @bookAVisitOrCheckIn.
  ///
  /// In en, this message translates to:
  /// **'Book a visit, or check in a patient who walks in.'**
  String get bookAVisitOrCheckIn;

  /// No description provided for @minLate.
  ///
  /// In en, this message translates to:
  /// **'{late} min late'**
  String minLate(Object late);

  /// No description provided for @bill.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get bill;

  /// No description provided for @findingFound.
  ///
  /// In en, this message translates to:
  /// **'found'**
  String get findingFound;

  /// No description provided for @findingDone.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get findingDone;

  /// No description provided for @toTime.
  ///
  /// In en, this message translates to:
  /// **'to'**
  String get toTime;

  /// No description provided for @couldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load this'**
  String get couldNotLoad;

  /// No description provided for @aDentist.
  ///
  /// In en, this message translates to:
  /// **'dentist'**
  String get aDentist;

  /// No description provided for @billedTag.
  ///
  /// In en, this message translates to:
  /// **'billed'**
  String get billedTag;

  /// No description provided for @noSms.
  ///
  /// In en, this message translates to:
  /// **'no SMS'**
  String get noSms;

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get minutesShort;

  /// No description provided for @daysWord.
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get daysWord;

  /// No description provided for @noneWord.
  ///
  /// In en, this message translates to:
  /// **'none'**
  String get noneWord;

  /// No description provided for @itemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String itemCount(int count);

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get appLanguage;

  /// No description provided for @appLanguageHelp.
  ///
  /// In en, this message translates to:
  /// **'For the staff app on this device. Bills and prescriptions stay in English.'**
  String get appLanguageHelp;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @appearanceHelp.
  ///
  /// In en, this message translates to:
  /// **'Light or dark screens on this device. Printed documents stay white.'**
  String get appearanceHelp;

  /// No description provided for @appearanceDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get appearanceDevice;

  /// No description provided for @appearanceLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// No description provided for @appearanceDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// No description provided for @onlyDentistCanSign.
  ///
  /// In en, this message translates to:
  /// **'Only {dentistName} can sign this note. Save it as a draft for them.'**
  String onlyDentistCanSign(String dentistName);

  /// No description provided for @chooseDentistToSign.
  ///
  /// In en, this message translates to:
  /// **'Choose the treating dentist. Only they can sign this note.'**
  String get chooseDentistToSign;

  /// No description provided for @clinicalRecordsNotForRole.
  ///
  /// In en, this message translates to:
  /// **'Your role cannot open visit notes. Ask the dentist or the clinic owner.'**
  String get clinicalRecordsNotForRole;

  /// No description provided for @consentSee.
  ///
  /// In en, this message translates to:
  /// **'See or change consent'**
  String get consentSee;

  /// No description provided for @consentDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Use of health information'**
  String get consentDataTitle;

  /// No description provided for @consentMessagesTitle.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp and SMS messages'**
  String get consentMessagesTitle;

  /// No description provided for @consentPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Treatment plan'**
  String get consentPlanTitle;

  /// No description provided for @consentAgreedOn.
  ///
  /// In en, this message translates to:
  /// **'Agreed on {date}'**
  String consentAgreedOn(String date);

  /// No description provided for @consentWithdrawnOn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn on {date}'**
  String consentWithdrawnOn(String date);

  /// No description provided for @consentNotGiven.
  ///
  /// In en, this message translates to:
  /// **'Not agreed'**
  String get consentNotGiven;

  /// No description provided for @consentWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw consent'**
  String get consentWithdraw;

  /// No description provided for @consentWithdrawQuestion.
  ///
  /// In en, this message translates to:
  /// **'Withdraw consent?'**
  String get consentWithdrawQuestion;

  /// No description provided for @consentWithdrawMessagesEffect.
  ///
  /// In en, this message translates to:
  /// **'Reminders, bills and other messages to this patient stop now.'**
  String get consentWithdrawMessagesEffect;

  /// No description provided for @consentWithdrawDataEffect.
  ///
  /// In en, this message translates to:
  /// **'Messages stop too. Existing records are kept, because the clinic may have to keep them by law. Do not add new health information unless the patient agrees again.'**
  String get consentWithdrawDataEffect;

  /// No description provided for @consentRecord.
  ///
  /// In en, this message translates to:
  /// **'Record consent'**
  String get consentRecord;

  /// No description provided for @consentReadToPatient.
  ///
  /// In en, this message translates to:
  /// **'Ask the patient to read this, or read it to them.'**
  String get consentReadToPatient;

  /// No description provided for @consentPatientAgrees.
  ///
  /// In en, this message translates to:
  /// **'The patient agrees'**
  String get consentPatientAgrees;

  /// No description provided for @consentHistory.
  ///
  /// In en, this message translates to:
  /// **'Earlier records'**
  String get consentHistory;

  /// No description provided for @consentWithdrawnBanner.
  ///
  /// In en, this message translates to:
  /// **'This patient has withdrawn consent. Do not add new health information until they agree again.'**
  String get consentWithdrawnBanner;

  /// No description provided for @keepThisTabOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep this tab open until then.'**
  String get keepThisTabOpen;

  /// No description provided for @pageNotFound.
  ///
  /// In en, this message translates to:
  /// **'Page not found: {address}'**
  String pageNotFound(String address);

  /// No description provided for @newVisit.
  ///
  /// In en, this message translates to:
  /// **'New visit'**
  String get newVisit;

  /// No description provided for @ageYears.
  ///
  /// In en, this message translates to:
  /// **'{age} y'**
  String ageYears(Object age);

  /// No description provided for @genderFemale.
  ///
  /// In en, this message translates to:
  /// **'female'**
  String get genderFemale;

  /// No description provided for @genderMale.
  ///
  /// In en, this message translates to:
  /// **'male'**
  String get genderMale;

  /// No description provided for @genderOther.
  ///
  /// In en, this message translates to:
  /// **'other'**
  String get genderOther;

  /// No description provided for @genderUndisclosed.
  ///
  /// In en, this message translates to:
  /// **'undisclosed'**
  String get genderUndisclosed;

  /// No description provided for @signHere.
  ///
  /// In en, this message translates to:
  /// **'Sign here'**
  String get signHere;

  /// No description provided for @clinicDetails.
  ///
  /// In en, this message translates to:
  /// **'Clinic details'**
  String get clinicDetails;

  /// No description provided for @clinicDetailsHelp.
  ///
  /// In en, this message translates to:
  /// **'Name, address and phone printed on bills and prescriptions'**
  String get clinicDetailsHelp;

  /// No description provided for @clinicDetailsMissing.
  ///
  /// In en, this message translates to:
  /// **'Add the address and phone number. Bills print without them until you do.'**
  String get clinicDetailsMissing;

  /// No description provided for @clinicDetailsIntro.
  ///
  /// In en, this message translates to:
  /// **'These print at the top of bills, receipts, plans and prescriptions. Patients see the name and phone number in messages and on their pages. Use English letters.'**
  String get clinicDetailsIntro;

  /// No description provided for @branchOrArea.
  ///
  /// In en, this message translates to:
  /// **'Branch or area'**
  String get branchOrArea;

  /// No description provided for @clinicAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get clinicAddress;

  /// No description provided for @clinicPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get clinicPhone;

  /// No description provided for @clinicPhoneHelp.
  ///
  /// In en, this message translates to:
  /// **'Patients call this number. Include the area code for a landline.'**
  String get clinicPhoneHelp;

  /// No description provided for @onlyOwnerRenamesClinic.
  ///
  /// In en, this message translates to:
  /// **'Only an owner can change this.'**
  String get onlyOwnerRenamesClinic;

  /// No description provided for @clinicDetailsSaved.
  ///
  /// In en, this message translates to:
  /// **'Clinic details saved'**
  String get clinicDetailsSaved;

  /// No description provided for @clinicDetailsOldBills.
  ///
  /// In en, this message translates to:
  /// **'Bills and prescriptions you print again will also show the new details.'**
  String get clinicDetailsOldBills;

  /// No description provided for @twoStep.
  ///
  /// In en, this message translates to:
  /// **'Two-step sign-in'**
  String get twoStep;

  /// No description provided for @twoStepOnHelp.
  ///
  /// In en, this message translates to:
  /// **'On. Your phone\'s code is needed each time you sign in.'**
  String get twoStepOnHelp;

  /// No description provided for @twoStepOffHelp.
  ///
  /// In en, this message translates to:
  /// **'Off. A stolen password is enough to open patient records.'**
  String get twoStepOffHelp;

  /// No description provided for @twoStepCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your phone'**
  String get twoStepCodeTitle;

  /// No description provided for @twoStepCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Open your authenticator app and type the 6 digits shown for Dantara.'**
  String get twoStepCodeHelp;

  /// No description provided for @twoStepCodeSavesPassword.
  ///
  /// In en, this message translates to:
  /// **'This also saves your new password.'**
  String get twoStepCodeSavesPassword;

  /// No description provided for @twoStepCode.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get twoStepCode;

  /// No description provided for @twoStepEnterSix.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6 digits'**
  String get twoStepEnterSix;

  /// No description provided for @twoStepWrongCode.
  ///
  /// In en, this message translates to:
  /// **'That code did not work. Wait for the next one and check that your phone\'s time is set automatically.'**
  String get twoStepWrongCode;

  /// No description provided for @twoStepLostPhone.
  ///
  /// In en, this message translates to:
  /// **'Lost your phone? Ask an owner of the clinic to reset two-step sign-in for you.'**
  String get twoStepLostPhone;

  /// No description provided for @twoStepContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get twoStepContinue;

  /// No description provided for @twoStepSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'This sign-in has ended. Sign out, then sign in again.'**
  String get twoStepSessionEnded;

  /// No description provided for @twoStepNeeded.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in with the code from your phone, then try again.'**
  String get twoStepNeeded;

  /// No description provided for @twoStepSetUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up two-step sign-in'**
  String get twoStepSetUpTitle;

  /// No description provided for @twoStepRequiredIntro.
  ///
  /// In en, this message translates to:
  /// **'Your clinic asks everyone to use two-step sign-in. It takes about two minutes and you need your phone.'**
  String get twoStepRequiredIntro;

  /// No description provided for @twoStepInstall.
  ///
  /// In en, this message translates to:
  /// **'1. On your phone, install an authenticator app, such as Google Authenticator or Microsoft Authenticator.'**
  String get twoStepInstall;

  /// No description provided for @twoStepScan.
  ///
  /// In en, this message translates to:
  /// **'2. In that app, add an account and scan this code.'**
  String get twoStepScan;

  /// No description provided for @twoStepKeyHelp.
  ///
  /// In en, this message translates to:
  /// **'Using Dantara on the same phone? Choose to type a setup key in that app, and enter this one. Do not share it with anyone.'**
  String get twoStepKeyHelp;

  /// No description provided for @twoStepQrLabel.
  ///
  /// In en, this message translates to:
  /// **'QR code for the authenticator app'**
  String get twoStepQrLabel;

  /// No description provided for @twoStepKeyCopied.
  ///
  /// In en, this message translates to:
  /// **'Setup key copied'**
  String get twoStepKeyCopied;

  /// No description provided for @twoStepType.
  ///
  /// In en, this message translates to:
  /// **'3. Type the 6 digits the app shows.'**
  String get twoStepType;

  /// No description provided for @twoStepTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get twoStepTurnOn;

  /// No description provided for @twoStepOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'Your other devices will be signed out and changes they have not sent yet will be lost. If one of them was offline, let it send its changes first.'**
  String get twoStepOtherDevices;

  /// No description provided for @twoStepIsOn.
  ///
  /// In en, this message translates to:
  /// **'Two-step sign-in is on'**
  String get twoStepIsOn;

  /// No description provided for @twoStepYours.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in'**
  String get twoStepYours;

  /// No description provided for @twoStepAuthenticator.
  ///
  /// In en, this message translates to:
  /// **'Authenticator added on {date}'**
  String twoStepAuthenticator(Object date);

  /// No description provided for @twoStepAddAnother.
  ///
  /// In en, this message translates to:
  /// **'Add a second phone'**
  String get twoStepAddAnother;

  /// No description provided for @twoStepAddAnotherHelp.
  ///
  /// In en, this message translates to:
  /// **'With a second phone you can still sign in if you lose the first one. If you are the only owner, always have one.'**
  String get twoStepAddAnotherHelp;

  /// No description provided for @twoStepRemoveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove this authenticator?'**
  String get twoStepRemoveQuestion;

  /// No description provided for @twoStepRemoveLast.
  ///
  /// In en, this message translates to:
  /// **'After this, your password alone will open patient records.'**
  String get twoStepRemoveLast;

  /// No description provided for @twoStepRemoveOne.
  ///
  /// In en, this message translates to:
  /// **'Codes from that phone will stop working.'**
  String get twoStepRemoveOne;

  /// No description provided for @twoStepCannotRemove.
  ///
  /// In en, this message translates to:
  /// **'Your clinic requires two-step sign-in, so add another phone before removing this one.'**
  String get twoStepCannotRemove;

  /// No description provided for @twoStepEveryone.
  ///
  /// In en, this message translates to:
  /// **'Everyone at the clinic'**
  String get twoStepEveryone;

  /// No description provided for @twoStepRequire.
  ///
  /// In en, this message translates to:
  /// **'Require it for all staff'**
  String get twoStepRequire;

  /// No description provided for @twoStepRequireHelp.
  ///
  /// In en, this message translates to:
  /// **'Staff who have not set it up are asked to do so before they can continue.'**
  String get twoStepRequireHelp;

  /// No description provided for @twoStepYourselfFirst.
  ///
  /// In en, this message translates to:
  /// **'Set it up for yourself first.'**
  String get twoStepYourselfFirst;

  /// No description provided for @twoStepRequireQuestion.
  ///
  /// In en, this message translates to:
  /// **'Require two-step sign-in?'**
  String get twoStepRequireQuestion;

  /// No description provided for @twoStepRequireNow.
  ///
  /// In en, this message translates to:
  /// **'These people will be stopped until they set it up, so pick a quiet time: {names}.'**
  String twoStepRequireNow(Object names);

  /// No description provided for @twoStepRequireReady.
  ///
  /// In en, this message translates to:
  /// **'Everyone has already set it up.'**
  String get twoStepRequireReady;

  /// No description provided for @twoStepRequireAction.
  ///
  /// In en, this message translates to:
  /// **'Require it'**
  String get twoStepRequireAction;

  /// No description provided for @twoStepStaffOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get twoStepStaffOn;

  /// No description provided for @twoStepStaffOff.
  ///
  /// In en, this message translates to:
  /// **'Not set up'**
  String get twoStepStaffOff;

  /// No description provided for @twoStepReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get twoStepReset;

  /// No description provided for @twoStepResetQuestion.
  ///
  /// In en, this message translates to:
  /// **'Reset two-step sign-in for {name}?'**
  String twoStepResetQuestion(Object name);

  /// No description provided for @twoStepResetHelp.
  ///
  /// In en, this message translates to:
  /// **'Do this only if you have spoken to them and they lost their phone. They are signed out everywhere, and their password alone works until they set it up again. Changes their devices have not sent will be lost.'**
  String get twoStepResetHelp;

  /// No description provided for @twoStepResetDone.
  ///
  /// In en, this message translates to:
  /// **'{name} can now sign in with the password and set it up again.'**
  String twoStepResetDone(Object name);

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreActions;

  /// No description provided for @recordARequest.
  ///
  /// In en, this message translates to:
  /// **'Record a request'**
  String get recordARequest;

  /// No description provided for @recordARequestHelp.
  ///
  /// In en, this message translates to:
  /// **'When a patient asks for a copy of their records, a correction, deletion of their data, or makes a complaint, record it here so it is answered in time.'**
  String get recordARequestHelp;

  /// No description provided for @requestKindCopy.
  ///
  /// In en, this message translates to:
  /// **'A copy of their records'**
  String get requestKindCopy;

  /// No description provided for @requestKindCorrection.
  ///
  /// In en, this message translates to:
  /// **'A correction'**
  String get requestKindCorrection;

  /// No description provided for @requestKindWithdrawConsent.
  ///
  /// In en, this message translates to:
  /// **'Withdrawal of consent'**
  String get requestKindWithdrawConsent;

  /// No description provided for @requestKindDeletion.
  ///
  /// In en, this message translates to:
  /// **'Deletion of their data'**
  String get requestKindDeletion;

  /// No description provided for @requestKindComplaint.
  ///
  /// In en, this message translates to:
  /// **'A complaint'**
  String get requestKindComplaint;

  /// No description provided for @requestKindOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get requestKindOther;

  /// No description provided for @whatDidTheyAskFor.
  ///
  /// In en, this message translates to:
  /// **'What did they ask for?'**
  String get whatDidTheyAskFor;

  /// No description provided for @requestDetails.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get requestDetails;

  /// No description provided for @receivedOn.
  ///
  /// In en, this message translates to:
  /// **'Received on {date}'**
  String receivedOn(Object date);

  /// No description provided for @changeDate.
  ///
  /// In en, this message translates to:
  /// **'Change date'**
  String get changeDate;

  /// No description provided for @requestDueBy.
  ///
  /// In en, this message translates to:
  /// **'To be answered by {date}'**
  String requestDueBy(Object date);

  /// No description provided for @requestRecorded.
  ///
  /// In en, this message translates to:
  /// **'Request recorded. To be answered by {date}.'**
  String requestRecorded(Object date);

  /// No description provided for @patientRequests.
  ///
  /// In en, this message translates to:
  /// **'Patients\' requests'**
  String get patientRequests;

  /// No description provided for @patientRequestsHelp.
  ///
  /// In en, this message translates to:
  /// **'Requests for records, corrections and deletion, and complaints, with the date each is due'**
  String get patientRequestsHelp;

  /// No description provided for @noRequestsYet.
  ///
  /// In en, this message translates to:
  /// **'No requests recorded. Record one from the patient\'s page, under More.'**
  String get noRequestsYet;

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOn(Object date);

  /// No description provided for @requestDueToday.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get requestDueToday;

  /// No description provided for @overdueSince.
  ///
  /// In en, this message translates to:
  /// **'Overdue since {date}'**
  String overdueSince(Object date);

  /// No description provided for @requestDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get requestDone;

  /// No description provided for @requestRefused.
  ///
  /// In en, this message translates to:
  /// **'Refused'**
  String get requestRefused;

  /// No description provided for @requestReceivedBy.
  ///
  /// In en, this message translates to:
  /// **'Received {date} · recorded by {name}'**
  String requestReceivedBy(Object date, Object name);

  /// No description provided for @requestClosedBy.
  ///
  /// In en, this message translates to:
  /// **'{status} on {date} by {name}'**
  String requestClosedBy(Object status, Object date, Object name);

  /// No description provided for @closeRequest.
  ///
  /// In en, this message translates to:
  /// **'Close request'**
  String get closeRequest;

  /// No description provided for @whatWasDone.
  ///
  /// In en, this message translates to:
  /// **'What was done, or why it was refused'**
  String get whatWasDone;

  /// No description provided for @sayWhatWasDone.
  ///
  /// In en, this message translates to:
  /// **'Say what was done.'**
  String get sayWhatWasDone;

  /// No description provided for @deletionNotYetHelp.
  ///
  /// In en, this message translates to:
  /// **'Dantara does not delete records yet. Medical and tax records usually have to be kept for some years: agree the period with your lawyer, then ask the Dantara administrator. Until then, tell the patient what will be kept and why.'**
  String get deletionNotYetHelp;

  /// No description provided for @copyRequestHelp.
  ///
  /// In en, this message translates to:
  /// **'Use Export patient\'s data on the patient\'s page to make the copy.'**
  String get copyRequestHelp;

  /// No description provided for @exportPatientData.
  ///
  /// In en, this message translates to:
  /// **'Export patient\'s data'**
  String get exportPatientData;

  /// No description provided for @exportPatientDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Export {name}\'s data?'**
  String exportPatientDataTitle(Object name);

  /// No description provided for @exportPatientDataBody.
  ///
  /// In en, this message translates to:
  /// **'This makes one ZIP file with everything the clinic holds about this patient: details, visit notes, prescriptions, plans, bills, X-rays and other files. Give it only to the patient, or to someone they have authorised in writing. The export is recorded in the audit log.'**
  String get exportPatientDataBody;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @preparingExport.
  ///
  /// In en, this message translates to:
  /// **'Preparing the export…'**
  String get preparingExport;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'The export could not be made. Check the connection and try again.'**
  String get exportFailed;

  /// No description provided for @accountsTitle.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp, SMS and payment accounts'**
  String get accountsTitle;

  /// No description provided for @accountsTileHelp.
  ///
  /// In en, this message translates to:
  /// **'This clinic\'s own WhatsApp number, SMS sender and Razorpay account'**
  String get accountsTileHelp;

  /// No description provided for @accountsIntro.
  ///
  /// In en, this message translates to:
  /// **'Messages go out from this clinic\'s own WhatsApp number, and online payments go into its own Razorpay account. Keys are stored encrypted and nobody can read them back, not even an owner. To change a key, type the new one.'**
  String get accountsIntro;

  /// No description provided for @accountsOnlyOwner.
  ///
  /// In en, this message translates to:
  /// **'Only an owner can change these.'**
  String get accountsOnlyOwner;

  /// No description provided for @whatsappAccount.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp'**
  String get whatsappAccount;

  /// No description provided for @smsAccount.
  ///
  /// In en, this message translates to:
  /// **'SMS (MSG91)'**
  String get smsAccount;

  /// No description provided for @razorpayAccount.
  ///
  /// In en, this message translates to:
  /// **'Razorpay online payments'**
  String get razorpayAccount;

  /// No description provided for @accountSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up'**
  String get accountSetUp;

  /// No description provided for @accountNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Not set up'**
  String get accountNotSetUp;

  /// No description provided for @accountKeysChanged.
  ///
  /// In en, this message translates to:
  /// **'Keys last changed {date}'**
  String accountKeysChanged(Object date);

  /// No description provided for @whatsappAccountHelp.
  ///
  /// In en, this message translates to:
  /// **'Reminders, links to patients\' pages and one-time codes. From Meta: WhatsApp → API Setup for the phone number ID and token, and App settings → Basic for the app secret.'**
  String get whatsappAccountHelp;

  /// No description provided for @smsAccountHelp.
  ///
  /// In en, this message translates to:
  /// **'Used when WhatsApp cannot reach a patient. Optional.'**
  String get smsAccountHelp;

  /// No description provided for @razorpayAccountHelp.
  ///
  /// In en, this message translates to:
  /// **'Payment links for bills, paid into this clinic\'s bank account. From Razorpay: Account & Settings → API keys. Optional.'**
  String get razorpayAccountHelp;

  /// No description provided for @phoneNumberId.
  ///
  /// In en, this message translates to:
  /// **'Phone number ID'**
  String get phoneNumberId;

  /// No description provided for @codeTemplateName.
  ///
  /// In en, this message translates to:
  /// **'One-time code template name'**
  String get codeTemplateName;

  /// No description provided for @accessToken.
  ///
  /// In en, this message translates to:
  /// **'Access token'**
  String get accessToken;

  /// No description provided for @appSecret.
  ///
  /// In en, this message translates to:
  /// **'App secret'**
  String get appSecret;

  /// No description provided for @smsAuthKey.
  ///
  /// In en, this message translates to:
  /// **'MSG91 auth key'**
  String get smsAuthKey;

  /// No description provided for @smsCodeTemplateId.
  ///
  /// In en, this message translates to:
  /// **'MSG91 template ID for one-time codes (optional)'**
  String get smsCodeTemplateId;

  /// No description provided for @razorpayKeyId.
  ///
  /// In en, this message translates to:
  /// **'Key ID'**
  String get razorpayKeyId;

  /// No description provided for @razorpayKeySecret.
  ///
  /// In en, this message translates to:
  /// **'Key secret'**
  String get razorpayKeySecret;

  /// No description provided for @razorpayWebhookSecret.
  ///
  /// In en, this message translates to:
  /// **'Webhook secret'**
  String get razorpayWebhookSecret;

  /// No description provided for @keySavedLeaveEmpty.
  ///
  /// In en, this message translates to:
  /// **'Saved. Leave empty to keep it.'**
  String get keySavedLeaveEmpty;

  /// No description provided for @codeLanguagesApproved.
  ///
  /// In en, this message translates to:
  /// **'Languages Meta has approved the code template in'**
  String get codeLanguagesApproved;

  /// No description provided for @codeLanguagesHelp.
  ///
  /// In en, this message translates to:
  /// **'Tick a language only after Meta approves it. Patients in any other language get the code in English.'**
  String get codeLanguagesHelp;

  /// No description provided for @webhookAddress.
  ///
  /// In en, this message translates to:
  /// **'Webhook address'**
  String get webhookAddress;

  /// No description provided for @webhookVerifyToken.
  ///
  /// In en, this message translates to:
  /// **'Verify token'**
  String get webhookVerifyToken;

  /// No description provided for @whatsappWebhookHelp.
  ///
  /// In en, this message translates to:
  /// **'In Meta, add this address and verify token under WhatsApp → Configuration, and subscribe to messages. Without it, delivery updates and replies such as STOP are not received.'**
  String get whatsappWebhookHelp;

  /// No description provided for @razorpayWebhookHelp.
  ///
  /// In en, this message translates to:
  /// **'In Razorpay, add a webhook with this address and the webhook secret above, for payment_link.paid, payment_link.expired and payment_link.cancelled. Without it, online payments are not recorded.'**
  String get razorpayWebhookHelp;

  /// No description provided for @copiedText.
  ///
  /// In en, this message translates to:
  /// **'{what} copied'**
  String copiedText(Object what);

  /// No description provided for @accountSaved.
  ///
  /// In en, this message translates to:
  /// **'{name} saved'**
  String accountSaved(Object name);

  /// No description provided for @accountRemoved.
  ///
  /// In en, this message translates to:
  /// **'{name} removed'**
  String accountRemoved(Object name);

  /// No description provided for @removeAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the {name} account?'**
  String removeAccountTitle(Object name);

  /// No description provided for @removeAccountBody.
  ///
  /// In en, this message translates to:
  /// **'Its keys are deleted. Nothing is sent or received through it until it is added again.'**
  String get removeAccountBody;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'te'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en': return L10nEn();
    case 'te': return L10nTe();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
