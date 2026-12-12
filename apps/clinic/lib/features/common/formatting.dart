import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, PostgrestException;

import '../../data/second_step.dart';
import '../../l10n/l10n.dart';

DateFormat get timeFormat => DateFormat('h:mm a');
DateFormat get dayFormat => DateFormat('EEEE, d MMMM');

String inr(Money m) => formatInr(m, showPaise: m.paise % 100 != 0);

String statusLabel(AppointmentStatus s) => switch (s) {
  AppointmentStatus.booked => tr.booked,
  AppointmentStatus.confirmed => tr.confirmed,
  AppointmentStatus.arrived => tr.waiting,
  AppointmentStatus.inChair => tr.inChair,
  AppointmentStatus.completed => tr.statusDone,
  AppointmentStatus.noShow => tr.noShow,
  AppointmentStatus.cancelled => tr.cancelled,
};

String genderLabel(Gender g) => switch (g) {
  Gender.female => tr.genderFemale,
  Gender.male => tr.genderMale,
  Gender.other => tr.genderOther,
  Gender.undisclosed => tr.genderUndisclosed,
};

/// The button label for moving an appointment to [s].
String actionLabel(AppointmentStatus s) => switch (s) {
  AppointmentStatus.confirmed => tr.confirm,
  AppointmentStatus.arrived => tr.arrived,
  AppointmentStatus.inChair => tr.seat,
  AppointmentStatus.completed => tr.complete,
  AppointmentStatus.noShow => tr.noShow,
  AppointmentStatus.cancelled => tr.cancel,
  AppointmentStatus.booked => tr.book,
};

/// Text and tint for an appointment status in the current theme.
ToneColors statusColors(BuildContext context, AppointmentStatus s) =>
    DantaraStatusColors.of(context)[DantaraStatusColors.toneFor(s)];

class AppointmentStatusPill extends StatelessWidget {
  const AppointmentStatusPill(this.status, {super.key});
  final AppointmentStatus status;

  @override
  Widget build(BuildContext context) =>
      StatusPill(label: statusLabel(status), tone: DantaraStatusColors.toneFor(status), icon: statusIcon(status));
}

/// An error in words staff can act on. Messages written by Dantara (domain
/// rules and the database's own checks) are shown as they are; anything
/// technical goes to the debug console instead of the screen.
String friendlyError(Object e) {
  switch (e) {
    case ArgumentError(:final String message):
      return trCore(message);
    case StateError(:final message):
      return trCore(message);
    case SlotConflictException():
      return trCore('$e');
    case final e when isSecondStepError(e):
      return tr.twoStepNeeded;
    // Postgres's own refusals are technical; say what they mean.
    case PostgrestException(code: '42501', :final message)
        when message.contains('row-level security') || message.contains('permission denied'):
      return tr.youDoNotHavePermissionTo;
    // The codes our migrations raise with wording meant for staff.
    case PostgrestException(code: 'P0001' || '22000' || '42501', :final message):
      return trCore(message);
    case PostgrestException() || FunctionException():
      debugPrint('Server refused: $e');
      return tr.theServerCouldNotDoThis;
    default:
      debugPrint('Unexpected error: $e');
      return tr.somethingWentWrongCheckTheInternet;
  }
}

void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Renders loading and error states consistently.
Widget asyncView<T>(AsyncValue<T> value, Widget Function(T data) builder, {VoidCallback? onRetry}) => switch (value) {
  AsyncData(:final value) => builder(value),
  AsyncError(:final error) => ErrorState(
    title: tr.couldNotLoad,
    retryLabel: tr.tryAgain,
    message: friendlyError(error),
    onRetry: onRetry,
  ),
  _ => const Center(child: CircularProgressIndicator()),
};

/// "1,500" or "₹1,500.50" typed by staff; null when it is not an amount.
Money? parseRupees(String text) {
  final cleaned = text.replaceAll(RegExp(r'[₹,\s]'), '');
  if (cleaned.isEmpty) return null;
  final value = double.tryParse(cleaned);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return Money((value * 100).round());
}

/// Rupees for an input field: "1500" or "1500.50".
String rupeesText(Money m) => m.paise % 100 == 0 ? '${m.paise ~/ 100}' : (m.paise / 100).toStringAsFixed(2);

/// [l] is for printed documents, which stay in English.
String methodLabel(PaymentMethod m, [L10n? l]) => switch (m) {
  PaymentMethod.cash => (l ?? tr).cash,
  PaymentMethod.card => (l ?? tr).card,
  PaymentMethod.upi => 'UPI',
  PaymentMethod.paymentLink => (l ?? tr).paymentLink,
  PaymentMethod.bankTransfer => (l ?? tr).bankTransfer,
};

String messageStatusLabel(MessageStatus s) => switch (s) {
  MessageStatus.queued => tr.queued,
  MessageStatus.sent => tr.sent,
  MessageStatus.delivered => tr.delivered,
  MessageStatus.read => tr.read,
  MessageStatus.failed => tr.failed,
  MessageStatus.skippedNoConsent => tr.notSentNoWhatsappConsent,
};

/// What to tell staff after queuing a WhatsApp message.
String queuedText(MessageStatus s, String what) =>
    s == MessageStatus.skippedNoConsent ? tr.notSentThePatientHasNot : tr.queuedOnWhatsapp(what);
