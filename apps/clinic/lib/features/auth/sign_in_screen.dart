import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What the sign-in screen needs from the auth service, so it can be tested
/// without Supabase.
abstract interface class PasswordAuth {
  Future<void> signIn(String email, String password);

  /// Returns true when the new account is signed in straight away, false when
  /// the email has to be confirmed first.
  Future<bool> createAccount(String email, String password);

  /// Emails a code for choosing a new password.
  Future<void> sendResetCode(String email);

  /// Checks the emailed code and sets the new password (and signs in).
  Future<void> resetPassword(String email, String code, String newPassword);
}

class SupabasePasswordAuth implements PasswordAuth {
  SupabasePasswordAuth(this._auth);
  final GoTrueClient _auth;

  @override
  Future<void> signIn(String email, String password) => _auth.signInWithPassword(email: email, password: password);

  @override
  Future<bool> createAccount(String email, String password) async {
    final res = await _auth.signUp(email: email, password: password);
    return res.session != null;
  }

  @override
  Future<void> sendResetCode(String email) => _auth.resetPasswordForEmail(email);

  @override
  Future<void> resetPassword(String email, String code, String newPassword) async {
    await _auth.verifyOTP(email: email, token: code, type: OtpType.recovery);
    await _auth.updateUser(UserAttributes(password: newPassword));
  }
}

enum _Mode { signIn, create, forgot, reset }

/// Email and password sign-in, with account creation and password reset.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.auth});
  final PasswordAuth auth;

  static const minPasswordLength = 8;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _code = TextEditingController();
  var _mode = _Mode.signIn;
  var _busy = false;
  var _hidePassword = true;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    for (final c in [_email, _password, _confirm, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  void _switchTo(_Mode mode, {String? notice}) => setState(() {
    _mode = mode;
    _error = null;
    _notice = notice;
    _password.clear();
    _confirm.clear();
    _code.clear();
  });

  /// Supabase's wording for the common cases is technical; say it plainly.
  static String friendly(AuthException e) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login credentials')) return 'Wrong email or password.';
    if (m.contains('email not confirmed')) {
      return 'Confirm your email first: open the link in the email we sent you, then sign in.';
    }
    if (m.contains('already registered') || m.contains('already been registered')) {
      return 'There is already an account for this email. Sign in, or use "Forgot password?".';
    }
    if (m.contains('expired') || (m.contains('invalid') && m.contains('token'))) {
      return 'That code is wrong or has expired. Ask for a new one.';
    }
    if (m.contains('rate limit') || m.contains('too many')) {
      return 'Too many attempts. Wait a few minutes and try again.';
    }
    return e.message;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    final email = _email.text.trim().toLowerCase();
    try {
      switch (_mode) {
        case _Mode.signIn:
          await widget.auth.signIn(email, _password.text);
        case _Mode.create:
          final signedIn = await widget.auth.createAccount(email, _password.text);
          if (!signedIn && mounted) {
            _switchTo(
              _Mode.signIn,
              notice: 'Account created. Open the confirmation link we emailed to $email, then sign in here.',
            );
          }
        case _Mode.forgot:
          await widget.auth.sendResetCode(email);
          if (mounted) _switchTo(_Mode.reset, notice: 'If $email has an account, a reset code is on its way.');
        case _Mode.reset:
          await widget.auth.resetPassword(email, _code.text.trim(), _password.text);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = friendly(e));
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not reach the server. Check the internet connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validateEmail(String? v) {
    final s = v!.trim();
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : 'Enter your work email';
  }

  String? _validateNewPassword(String? v) =>
      v!.length < SignInScreen.minPasswordLength ? 'At least ${SignInScreen.minPasswordLength} characters' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final newPassword = _mode == _Mode.create || _mode == _Mode.reset;
    final (title, button) = switch (_mode) {
      _Mode.signIn => ('Sign in', 'Sign in'),
      _Mode.create => ('Create your account', 'Create account'),
      _Mode.forgot => ('Forgot password', 'Send reset code'),
      _Mode.reset => ('Choose a new password', 'Save password and sign in'),
    };
    final wide = ScreenSize.of(context) == ScreenSize.expanded;
    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!wide) ...[
                    Center(child: Image.asset('assets/logo.png', width: 72, height: 72, semanticLabel: 'Dantara logo')),
                    const SizedBox(height: 12),
                    Text('Dantara', style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    title,
                    style: theme.textTheme.headlineMedium,
                    textAlign: wide ? TextAlign.start : TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (_notice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(_notice!, style: TextStyle(color: theme.colorScheme.primary)),
                    ),
                  TextFormField(
                    key: const Key('email'),
                    controller: _email,
                    enabled: _mode != _Mode.reset,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Work email'),
                    validator: _validateEmail,
                  ),
                  if (_mode == _Mode.reset) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('code'),
                      controller: _code,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      decoration: const InputDecoration(labelText: 'Code from the email'),
                      validator: (v) =>
                          RegExp(r'^\d{6,10}$').hasMatch(v!.trim()) ? null : 'Enter the code from the email',
                    ),
                  ],
                  if (_mode != _Mode.forgot) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('password'),
                      controller: _password,
                      obscureText: _hidePassword,
                      autofillHints: [newPassword ? AutofillHints.newPassword : AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: newPassword ? 'New password' : 'Password',
                        helperText: newPassword ? 'At least ${SignInScreen.minPasswordLength} characters' : null,
                        suffixIcon: IconButton(
                          tooltip: _hidePassword ? 'Show password' : 'Hide password',
                          icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                        ),
                      ),
                      validator: newPassword ? _validateNewPassword : (v) => v!.isEmpty ? 'Enter your password' : null,
                      onFieldSubmitted: newPassword || _busy ? null : (_) => _submit(),
                    ),
                  ],
                  if (newPassword) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('confirm'),
                      controller: _confirm,
                      obscureText: _hidePassword,
                      autofillHints: const [AutofillHints.newPassword],
                      decoration: const InputDecoration(labelText: 'Type the new password again'),
                      validator: (v) => v != _password.text ? 'The passwords do not match' : null,
                      onFieldSubmitted: _busy ? null : (_) => _submit(),
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(button),
                  ),
                  const SizedBox(height: 8),
                  if (_mode == _Mode.signIn) ...[
                    TextButton(onPressed: () => _switchTo(_Mode.forgot), child: const Text('Forgot password?')),
                    TextButton(
                      onPressed: () => _switchTo(_Mode.create),
                      child: const Text('New here? Create an account'),
                    ),
                  ] else
                    TextButton(onPressed: () => _switchTo(_Mode.signIn), child: const Text('Back to sign in')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      body: wide
          ? Row(
              children: [
                const Expanded(child: _BrandPanel()),
                Expanded(child: form),
              ],
            )
          : form,
    );
  }
}

/// The left half of the sign-in screen on desktops. The same in light and dark.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [DantaraColors.seed, Color(0xFF0A4F4A)],
        ),
      ),
      padding: const EdgeInsets.all(56),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset('assets/logo.png', width: 80, height: 80, semanticLabel: 'Dantara logo'),
          const SizedBox(height: 24),
          Text('Dantara', style: text.displaySmall?.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          Text(
            'Run your dental clinic, grow your practice.',
            style: text.titleLarge?.copyWith(color: const Color(0xFFD6EFEA), fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}
