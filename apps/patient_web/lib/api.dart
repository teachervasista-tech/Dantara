import 'dart:convert';

import 'package:dantara_core/dantara_core.dart';
import 'package:http/http.dart' as http;

import 'unlock_store.dart';

/// A message from the server the patient can read (expired link, wrong code…).
class LinkException implements Exception {
  const LinkException(this.message, {this.status = 400});
  final String message;
  final int status;

  /// The link itself is no good; nothing on the page can fix that.
  bool get isFatal => status == 410;

  /// The code was entered too long ago, or in another browser: ask for it again.
  bool get needsCode => status == 401;

  @override
  String toString() => message;
}

/// Everything the patient page can do. The token is the credential; plans and
/// documents also need a one-time code, entered in this browser.
abstract interface class PatientLinkApi {
  Future<PatientLinkView> view(String token);
  /// Sends the one-time code; answers how it went: 'whatsapp' or 'sms'.
  Future<String> sendOtp(String token);
  Future<PatientLinkView> verifyOtp(String token, String code);

  /// [action] is confirm, cancel or reschedule.
  Future<PatientLinkView> appointmentAction(String token, String action);

  /// [consentVersion] is the wording the patient read, which depends on their language.
  Future<PatientLinkView> decidePlan(
    String token,
    PlanDecision decision, {
    required String signedName,
    String consentVersion = 'v1',
  });

  /// A Razorpay page for what is due on [invoiceNumber].
  Future<Uri> pay(String token, {String? invoiceNumber});
}

/// Calls the `patient-link` edge function.
class HttpPatientLinkApi implements PatientLinkApi {
  HttpPatientLinkApi({required this.supabaseUrl, required this.publishableKey, http.Client? client, UnlockStore? unlocks})
      : _client = client ?? http.Client(),
        _unlocks = unlocks ?? UnlockStore();

  final String supabaseUrl;
  /// Identifies the project to the Supabase gateway; it grants nothing by itself.
  final String publishableKey;
  final http.Client _client;
  final UnlockStore _unlocks;

  Future<Map<String, Object?>> _post(String token, String action, [Map<String, Object?> args = const {}]) async {
    final unlock = await _unlocks.read(token);
    final http.Response res;
    try {
      res = await _client.post(
        Uri.parse('$supabaseUrl/functions/v1/patient-link'),
        headers: {'content-type': 'application/json', 'apikey': publishableKey},
        body: jsonEncode({'token': token, 'unlock': ?unlock, 'action': action, ...args}),
      );
    } on Exception {
      throw const LinkException('No internet connection. Please try again.', status: 0);
    }
    final body = res.body.isEmpty ? const <String, Object?>{} : (jsonDecode(res.body) as Map).cast<String, Object?>();
    if (res.statusCode >= 400) {
      if (res.statusCode == 401) await _unlocks.forget(token);
      throw LinkException(body['error'] as String? ?? 'Something went wrong. Please try again.', status: res.statusCode);
    }
    return body;
  }

  @override
  Future<PatientLinkView> view(String token) async => PatientLinkView.fromJson(await _post(token, 'view'));

  @override
  Future<String> sendOtp(String token) async => (await _post(token, 'send_otp'))['channel'] as String? ?? 'whatsapp';

  @override
  Future<PatientLinkView> verifyOtp(String token, String code) async {
    final body = await _post(token, 'verify_otp', {'code': code});
    if (body['unlock_key'] case final String key) await _unlocks.write(token, key);
    return PatientLinkView.fromJson(body);
  }

  @override
  Future<PatientLinkView> appointmentAction(String token, String action) async =>
      PatientLinkView.fromJson(await _post(token, action));

  @override
  Future<PatientLinkView> decidePlan(
    String token,
    PlanDecision decision, {
    required String signedName,
    String consentVersion = 'v1',
  }) async =>
      PatientLinkView.fromJson(await _post(token, 'decide_plan', {
        'version': decision.version,
        'selection': decision.selection,
        'accepted': decision.acceptedItemIds.toList(),
        'signed_name': decision.isAcceptance ? signedName.trim() : null,
        'consent_version': decision.isAcceptance ? consentVersion : null,
      }));

  @override
  Future<Uri> pay(String token, {String? invoiceNumber}) async =>
      Uri.parse((await _post(token, 'pay', {'invoice': ?invoiceNumber}))['url']! as String);
}
