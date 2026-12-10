import 'package:meta/meta.dart';

import '../records/languages.dart';
import '../records/records.dart';
import '../scheduling/appointments.dart';

/// Messages the clinic can send, on WhatsApp or (as a fallback) by SMS.
/// Keys match `message_templates.key`.
enum MessageKind {
  appointmentConfirmation('appointment_confirmation', 'Appointment booked'),
  appointmentReminder('appointment_reminder', 'Appointment reminder'),
  planShare('plan_share', 'Treatment plan'),
  postOp('post_op', 'After-care instructions'),
  paymentLink('payment_link', 'Payment link'),
  receipt('receipt', 'Receipt'),
  reviewRequest('review_request', 'Review request'),
  recall('recall', 'Recall');

  const MessageKind(this.key, this.label);
  final String key;
  final String label;

  static MessageKind fromKey(String key) => values.firstWhere((k) => k.key == key);
}

enum MessageStatus { queued, sent, delivered, read, failed, skippedNoConsent }

/// WhatsApp first; SMS when WhatsApp fails and the patient's consent covers SMS.
enum MessageChannel { whatsapp, sms }

@immutable
class MessageTemplate {
  const MessageTemplate({
    required this.kind,
    required this.waTemplateName,
    required this.body,
    this.id = '',
    this.language = 'en',
    this.active = true,
    this.smsTemplateId,
    this.smsBody,
  });
  final String id;
  final MessageKind kind;

  /// The template name approved in WhatsApp Business Manager.
  final String waTemplateName;
  final String language;

  /// The approved wording with {{variables}}; used for previews and SMS fallback.
  final String body;
  final bool active;

  /// The MSG91 template id of the DLT-approved SMS; null: never sent by SMS.
  final String? smsTemplateId;

  /// The SMS wording with {{variables}}, exactly as registered on DLT.
  final String? smsBody;

  List<String> get variables => templateVariables(body);

  /// Whether a failed WhatsApp message of this kind can go out by SMS.
  bool get smsReady => smsTemplateId != null && smsBody != null;

  /// An empty [smsTemplateId] or [smsBody] clears it (no SMS for this message).
  MessageTemplate copyWith({String? waTemplateName, String? body, bool? active, String? smsTemplateId, String? smsBody}) {
    String? blankToNull(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    return MessageTemplate(
      id: id,
      kind: kind,
      language: language,
      waTemplateName: waTemplateName ?? this.waTemplateName,
      body: body ?? this.body,
      active: active ?? this.active,
      smsTemplateId: smsTemplateId == null ? this.smsTemplateId : blankToNull(smsTemplateId),
      smsBody: smsBody == null ? this.smsBody : blankToNull(smsBody),
    );
  }
}

/// English first, then other languages; within one, in the order of [MessageKind].
int compareTemplates(MessageTemplate a, MessageTemplate b) {
  final order = patientLanguages.keys.toList();
  final byLanguage = order.indexOf(a.language).compareTo(order.indexOf(b.language));
  return byLanguage != 0 ? byLanguage : a.kind.index.compareTo(b.kind.index);
}

@immutable
class MessageLogEntry {
  const MessageLogEntry({
    required this.id,
    required this.kind,
    required this.status,
    required this.toPhone,
    required this.createdAt,
    this.patientId,
    this.error,
    this.channel = MessageChannel.whatsapp,
    this.fallbackFor,
  });
  final String id;
  final String? patientId;
  final MessageKind kind;
  final MessageStatus status;
  final String toPhone;
  final DateTime createdAt;
  final String? error;
  final MessageChannel channel;

  /// The failed WhatsApp message this SMS replaces.
  final String? fallbackFor;
}

final _variable = RegExp(r'\{\{\s*([a-z_]+)\s*\}\}');

/// Variable names in [body], in order of first use.
List<String> templateVariables(String body) =>
    {for (final m in _variable.allMatches(body)) m.group(1)!}.toList();

/// Fills {{variables}}; every variable must be supplied.
String renderTemplate(String body, Map<String, String> vars) {
  final missing = templateVariables(body).where((v) => !vars.containsKey(v)).toList();
  if (missing.isNotEmpty) throw ArgumentError('Missing template values: ${missing.join(', ')}');
  return body.replaceAllMapped(_variable, (m) => vars[m.group(1)!]!);
}

/// Checks an edited template; returns a message or null. Only variables the
/// sender knows how to fill are allowed.
String? templateProblem(MessageTemplate t) {
  if (!RegExp(r'^[a-z0-9_]{1,512}$').hasMatch(t.waTemplateName)) {
    return 'WhatsApp template names use lower-case letters, digits and underscores';
  }
  if (t.body.trim().isEmpty) return 'The message cannot be empty';
  final unknown = t.variables.where((v) => !knownVariables.contains(v)).toList();
  if (unknown.isNotEmpty) return 'Unknown placeholders: ${unknown.map((v) => '{{$v}}').join(', ')}';
  final smsId = t.smsTemplateId;
  if (smsId != null) {
    if (!RegExp(r'^[A-Za-z0-9_-]{4,64}$').hasMatch(smsId)) {
      return 'Use the SMS template id exactly as MSG91 shows it';
    }
    if (t.smsBody == null) return 'Add the SMS wording, exactly as registered on DLT';
  }
  final sms = t.smsBody;
  if (sms != null) {
    if (sms.length > 1000) return 'The SMS wording is too long';
    final unknownSms = templateVariables(sms).where((v) => !knownVariables.contains(v)).toList();
    if (unknownSms.isNotEmpty) return 'Unknown placeholders in the SMS: ${unknownSms.map((v) => '{{$v}}').join(', ')}';
  }
  return null;
}

/// Characters of the basic SMS alphabet (GSM 03.38); the second set counts twice.
const _gsm7 = '@£\$¥èéùìòÇ\nØø\rÅåΔ_ΦΓΛΩΠΨΣΘΞÆæßÉ !"#¤%&\'()*+,-./0123456789:;<=>?¡'
    'ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÑÜ§¿abcdefghijklmnopqrstuvwxyzäöñüà';
const _gsm7Extended = '^{}\\[~]|€';

/// How many SMS parts [text] takes, which is what it costs: up to 160
/// characters in one part (153 each when longer), or 70 (67) once it has a
/// character outside the basic SMS alphabet, such as Hindi or ₹.
int smsParts(String text) {
  var gsm = true;
  var length = 0;
  for (final c in text.split('')) {
    if (_gsm7.contains(c)) {
      length += 1;
    } else if (_gsm7Extended.contains(c)) {
      length += 2;
    } else {
      gsm = false;
      break;
    }
  }
  if (!gsm) length = text.runes.length;
  final single = gsm ? 160 : 70;
  final part = gsm ? 153 : 67;
  return length <= single ? 1 : (length / part).ceil();
}

/// Placeholders the WhatsApp sender fills in.
const knownVariables = {'name', 'clinic', 'datetime', 'dentist', 'link', 'procedure', 'phone', 'amount', 'reason'};

/// Why a WhatsApp message must not be sent, or null when it may be. (SMS,
/// as a fallback, also needs [Patient.smsConsent].)
String? whatsappBlock(Patient patient, {bool optedOut = false}) {
  if (optedOut) return '${patient.fullName} replied STOP to WhatsApp messages';
  if (!patient.whatsappConsent) return '${patient.fullName} has not agreed to WhatsApp messages';
  return null;
}

enum ReminderKind { dayBefore, twoHours }

/// Reminders to queue now: a day-before reminder within 24 hours of the
/// appointment, and a 2-hour reminder within 2 hours. Each goes out once
/// ([sent] holds what already went), and only for booked or confirmed visits.
List<(Appointment, ReminderKind)> dueReminders(
  Iterable<Appointment> appointments,
  DateTime now, {
  Set<(String, ReminderKind)> sent = const {},
}) {
  final due = <(Appointment, ReminderKind)>[];
  for (final a in appointments) {
    if (a.status != AppointmentStatus.booked && a.status != AppointmentStatus.confirmed) continue;
    if (!a.startsAt.isAfter(now)) continue;
    final lead = a.startsAt.difference(now);
    if (lead <= const Duration(hours: 2)) {
      if (!sent.contains((a.id, ReminderKind.twoHours))) due.add((a, ReminderKind.twoHours));
    } else if (lead <= const Duration(hours: 24)) {
      if (!sent.contains((a.id, ReminderKind.dayBefore))) due.add((a, ReminderKind.dayBefore));
    }
  }
  return due;
}

/// "******3210": shows only the last four digits of a phone number.
String maskPhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length <= 4) return digits;
  return '${'*' * (digits.length - 4)}${digits.substring(digits.length - 4)}';
}
