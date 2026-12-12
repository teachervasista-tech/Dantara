import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// What is left of signing in, as the database sees it.
enum SignInStep {
  ready,

  /// Enter the code from the authenticator app.
  code,

  /// The clinic requires two-step sign-in and this person has not set it up.
  setup,
}

/// Raised by private.second_step_done() in the database.
const secondStepCode = 'DT2SV';

/// True when the server refused because the second step of signing in is
/// missing. Nothing is wrong with the request itself: it can be sent again.
bool isSecondStepError(Object e) =>
    e is PostgrestException && e.code == secondStepCode || _mentionsStep(e.toString());

// File storage passes on the database's message, not always its code.
bool _mentionsStep(String s) => s.contains(secondStepCode) || s.contains('two-step sign-in is needed');

/// Tells the sign-in gate that the second step is needed while the app is open
/// (the clinic began to require it, or it was set up on another device), and
/// tells the screens when it is done.
class SecondStep {
  final needed = Ping();
  final done = Ping();
}

class Ping extends ChangeNotifier {
  void call() => notifyListeners();
}

final secondStep = SecondStep();

/// Watches every answer from the server, so that no screen has to.
class SecondStepClient extends http.BaseClient {
  SecondStepClient(this._inner, this._needed);
  final http.Client _inner;
  final void Function() _needed;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final r = await _inner.send(request);
    if (r.statusCode < 400) return r;
    final Uint8List body = await r.stream.toBytes();
    if (_mentionsStep(String.fromCharCodes(body))) _needed();
    return http.StreamedResponse(
      http.ByteStream.fromBytes(body),
      r.statusCode,
      contentLength: body.length,
      request: r.request,
      headers: r.headers,
      isRedirect: r.isRedirect,
      persistentConnection: r.persistentConnection,
      reasonPhrase: r.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
