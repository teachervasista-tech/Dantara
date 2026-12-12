import 'package:meta/meta.dart';

/// The outside services a clinic connects with its own account.
enum AccountProvider {
  whatsapp('whatsapp', 'WhatsApp', webhook: 'whatsapp-webhook'),
  sms('sms', 'SMS (MSG91)'),
  razorpay('razorpay', 'Razorpay', webhook: 'payment-webhook');

  const AccountProvider(this.key, this.label, {this.webhook});

  /// The value stored in the database.
  final String key;

  /// English name, for the audit log.
  final String label;

  /// The server function the service calls back, if it does.
  final String? webhook;

  /// The keys an owner types in. They are never read back.
  List<String> get keyNames => switch (this) {
    whatsapp => const ['token', 'app_secret'],
    sms => const ['auth_key'],
    razorpay => const ['key_secret', 'webhook_secret'],
  };

  static AccountProvider fromKey(String key) => values.firstWhere((p) => p.key == key);

  /// The address to give the service for its updates. Each clinic has its own,
  /// so that its keys check what arrives and nothing reaches another clinic.
  String? webhookAddress({required String supabaseUrl, required String orgId}) {
    if (webhook == null) return null;
    final base = supabaseUrl.endsWith('/') ? supabaseUrl.substring(0, supabaseUrl.length - 1) : supabaseUrl;
    return '$base/functions/v1/$webhook/$orgId';
  }
}

/// A clinic's account with one service, as staff see it: the settings, never
/// the keys.
@immutable
class ClinicAccount {
  const ClinicAccount({required this.provider, required this.settings, required this.keysChangedAt, this.updatedBy});

  final AccountProvider provider;

  /// WhatsApp: phone_number_id, otp_template, otp_languages, verify_token.
  /// SMS: otp_template_id. Razorpay: key_id.
  final Map<String, Object?> settings;

  final DateTime keysChangedAt;
  final String? updatedBy;

  String text(String key) => settings[key] is String ? settings[key]! as String : '';

  /// Languages Meta has approved the code template in; English always.
  List<String> get codeLanguages {
    final listed = settings['otp_languages'];
    return listed is List ? listed.whereType<String>().toList() : const ['en'];
  }
}
