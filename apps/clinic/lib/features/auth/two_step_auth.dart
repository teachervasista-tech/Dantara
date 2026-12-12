import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/l10n.dart';

/// An authenticator app this person has set up.
@immutable
class Authenticator {
  const Authenticator({required this.id, required this.addedAt});
  final String id;
  final DateTime addedAt;
}

/// A new authenticator, which counts only once a code from it was entered.
@immutable
class NewAuthenticator {
  const NewAuthenticator({required this.id, required this.secret, required this.uri});
  final String id;

  /// Typed into the authenticator app when the QR code cannot be scanned.
  final String secret;

  /// What the QR code holds.
  final String uri;
}

/// What the two-step screens need from the auth service, so they can be tested
/// without Supabase. Failures are [AuthException]s; see [twoStepProblem].
abstract interface class TwoStepAuth {
  Future<List<Authenticator>> authenticators();

  /// Starts setting up an authenticator.
  Future<NewAuthenticator> begin();

  /// Turns the new authenticator on with a code from it.
  Future<void> finish(String id, String code);

  /// The second step of signing in, with a code from any of the authenticators.
  Future<void> enterCode(String code);

  Future<void> remove(String id);
}

class SupabaseTwoStepAuth implements TwoStepAuth {
  SupabaseTwoStepAuth(this._auth);
  final GoTrueClient _auth;

  Future<List<Factor>> _factors() async => [
    for (final f in (await _auth.getUser()).user?.factors ?? const <Factor>[])
      if (f.factorType == FactorType.totp) f,
  ];

  Future<List<Factor>> _verified() async =>
      [for (final f in await _factors()) if (f.status == FactorStatus.verified) f];

  @override
  Future<List<Authenticator>> authenticators() async => [
    for (final f in await _verified()) Authenticator(id: f.id, addedAt: f.createdAt.toLocal()),
  ];

  @override
  Future<NewAuthenticator> begin() async {
    // Set-ups that were started and left count towards Supabase's limit.
    for (final f in await _factors()) {
      if (f.status == FactorStatus.unverified) await _auth.mfa.unenroll(f.id);
    }
    final r = await _auth.mfa.enroll(
      issuer: 'Dantara',
      // Never shown, but has to differ between one person's authenticators.
      friendlyName: 'dantara-${DateTime.now().millisecondsSinceEpoch}',
    );
    return NewAuthenticator(id: r.id, secret: r.totp!.secret, uri: r.totp!.uri);
  }

  @override
  Future<void> finish(String id, String code) => _auth.mfa.challengeAndVerify(factorId: id, code: code);

  @override
  Future<void> enterCode(String code) async {
    final all = await _verified();
    if (all.isEmpty) throw const AuthException('no authenticator', code: 'session_not_found');
    for (final f in all) {
      try {
        await _auth.mfa.challengeAndVerify(factorId: f.id, code: code);
        return;
      } on AuthException catch (e) {
        // The code may come from the person's other phone.
        if (e.code != 'mfa_verification_failed' || f == all.last) rethrow;
      }
    }
  }

  @override
  Future<void> remove(String id) async {
    await _auth.mfa.unenroll(id);
    // The token still names the old sign-in level until it is renewed.
    await _auth.refreshSession();
  }
}

/// A refusal from the two-step screens in words staff can act on.
String twoStepProblem(Object e) {
  if (e is! AuthException || e is AuthRetryableFetchException) return tr.couldNotReachTheServerCheck;
  return switch (e.code) {
    'mfa_verification_failed' || 'mfa_challenge_expired' || 'mfa_verification_rejected' => tr.twoStepWrongCode,
    'over_request_rate_limit' => tr.tooManyAttemptsWaitAFew,
    'session_not_found' || 'session_expired' || 'insufficient_aal' => tr.twoStepSessionEnded,
    _ => e.message,
  };
}
