import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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

Color statusColor(AppointmentStatus s, ColorScheme c) => switch (s) {
  AppointmentStatus.booked => c.outline,
  AppointmentStatus.confirmed => c.primary,
  AppointmentStatus.arrived => Colors.orange.shade700,
  AppointmentStatus.inChair => Colors.purple,
  AppointmentStatus.completed => Colors.green.shade700,
  AppointmentStatus.noShow => c.error,
  AppointmentStatus.cancelled => c.outline,
};

/// Renders loading and error states consistently.
Widget asyncView<T>(AsyncValue<T> value, Widget Function(T data) builder) => switch (value) {
  AsyncData(:final value) => builder(value),
  AsyncError(:final error) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text('Something went wrong: $error', textAlign: TextAlign.center),
    ),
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
