import 'package:dantara_core/dantara_core.dart';
import 'package:test/test.dart';

void main() {
  test('webhook addresses name the clinic', () {
    expect(
      AccountProvider.razorpay.webhookAddress(supabaseUrl: 'https://abc.supabase.co/', orgId: 'o1'),
      'https://abc.supabase.co/functions/v1/payment-webhook/o1',
    );
    expect(
      AccountProvider.whatsapp.webhookAddress(supabaseUrl: 'https://abc.supabase.co', orgId: 'o1'),
      'https://abc.supabase.co/functions/v1/whatsapp-webhook/o1',
    );
    expect(AccountProvider.sms.webhookAddress(supabaseUrl: 'https://abc.supabase.co', orgId: 'o1'), isNull);
  });

  test('settings, never keys', () {
    final a = ClinicAccount(
      provider: AccountProvider.fromKey('whatsapp'),
      settings: const {'phone_number_id': '123', 'otp_languages': ['en', 'te']},
      keysChangedAt: DateTime(2027),
    );
    expect(a.text('phone_number_id'), '123');
    expect(a.text('missing'), '');
    expect(a.codeLanguages, ['en', 'te']);
    expect(AccountProvider.razorpay.keyNames, ['key_secret', 'webhook_secret']);
  });
}
