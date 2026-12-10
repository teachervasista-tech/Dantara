import 'package:dantara_core/dantara_core.dart';
import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, PostgrestException;

final timeFormat = DateFormat('h:mm a');
final dayFormat = DateFormat('EEEE, d MMMM');

String inr(Money m) => formatInr(m, showPaise: m.paise % 100 != 0);

String statusLabel(AppointmentStatus s) => switch (s) {
  AppointmentStatus.booked => 'Booked',
  AppointmentStatus.confirmed => 'Confirmed',
  AppointmentStatus.arrived => 'Waiting',
  AppointmentStatus.inChair => 'In chair',
  AppointmentStatus.completed => 'Done',
  AppointmentStatus.noShow => 'No-show',
  AppointmentStatus.cancelled => 'Cancelled',
};

/// The button label for moving an appointment to [s].
String actionLabel(AppointmentStatus s) => switch (s) {
  AppointmentStatus.confirmed => 'Confirm',
  AppointmentStatus.arrived => 'Arrived',
  AppointmentStatus.inChair => 'Seat',
  AppointmentStatus.completed => 'Complete',
  AppointmentStatus.noShow => 'No-show',
  AppointmentStatus.cancelled => 'Cancel',
  AppointmentStatus.booked => 'Book',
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
      return message;
    case StateError(:final message):
      return message;
    case SlotConflictException():
      return '$e';
    // Postgres's own refusals are technical; say what they mean.
    case PostgrestException(code: '42501', :final message)
        when message.contains('row-level security') || message.contains('permission denied'):
      return 'You do not have permission to do this. Ask the clinic owner.';
    // The codes our migrations raise with wording meant for staff.
    case PostgrestException(code: 'P0001' || '22000' || '42501', :final message):
      return message;
    case PostgrestException() || FunctionException():
      debugPrint('Server refused: $e');
      return 'The server could not do this. Try again, or ask the clinic owner if it keeps happening.';
    default:
      debugPrint('Unexpected error: $e');
      return 'Something went wrong. Check the internet connection and try again.';
  }
}

void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Renders loading and error states consistently.
Widget asyncView<T>(AsyncValue<T> value, Widget Function(T data) builder, {VoidCallback? onRetry}) => switch (value) {
  AsyncData(:final value) => builder(value),
  AsyncError(:final error) => ErrorState(message: friendlyError(error), onRetry: onRetry),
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

String methodLabel(PaymentMethod m) => switch (m) {
  PaymentMethod.cash => 'Cash',
  PaymentMethod.card => 'Card',
  PaymentMethod.upi => 'UPI',
  PaymentMethod.paymentLink => 'Payment link',
  PaymentMethod.bankTransfer => 'Bank transfer',
};

String messageStatusLabel(MessageStatus s) => switch (s) {
  MessageStatus.queued => 'Queued',
  MessageStatus.sent => 'Sent',
  MessageStatus.delivered => 'Delivered',
  MessageStatus.read => 'Read',
  MessageStatus.failed => 'Failed',
  MessageStatus.skippedNoConsent => 'Not sent (no WhatsApp consent)',
};

/// What to tell staff after queuing a WhatsApp message.
String queuedText(MessageStatus s, String what) => s == MessageStatus.skippedNoConsent
    ? 'Not sent: the patient has not agreed to WhatsApp messages or replied STOP'
    : '$what queued on WhatsApp';
