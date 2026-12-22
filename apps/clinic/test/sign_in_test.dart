import 'package:dantara_clinic/features/auth/sign_in_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeAuth implements PasswordAuth {
  final calls = <String>[];
  AuthException? fail;
  var confirmFirst = true;

  Future<void> _maybeFail() async {
    if (fail != null) throw fail!;
  }

  @override
  Future<void> signIn(String email, String password) async {
    calls.add('signIn $email $password');
    await _maybeFail();
  }

  @override
  Future<bool> createAccount(String email, String password) async {
    calls.add('create $email $password');
    await _maybeFail();
    return !confirmFirst;
  }

  @override
  Future<void> sendResetCode(String email) async {
    calls.add('reset-code $email');
    await _maybeFail();
  }

  @override
  Future<void> resetPassword(String email, String code, String newPassword) async {
    calls.add('reset $email $code $newPassword');
    await _maybeFail();
  }
}

Future<FakeAuth> pump(WidgetTester tester) async {
  final auth = FakeAuth();
  await tester.pumpWidget(MaterialApp(home: SignInScreen(auth: auth)));
  return auth;
}

Future<void> type(WidgetTester tester, String key, String text) =>
    tester.enterText(find.byKey(Key(key)), text);

Future<void> submit(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
}

void main() {
  testWidgets('signs in with email and password', (tester) async {
    final auth = await pump(tester);
    await type(tester, 'email', ' Kavya@Clinic.in ');
    await type(tester, 'password', 'secret-pass');
    await submit(tester, 'Sign in');
    await tester.pumpAndSettle();
    expect(auth.calls, ['signIn kavya@clinic.in secret-pass']);
  });

  testWidgets('asks for an email and a password before calling the server', (tester) async {
    final auth = await pump(tester);
    await submit(tester, 'Sign in');
    await tester.pumpAndSettle();
    expect(find.text('Enter your work email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('wrong password shows a plain message', (tester) async {
    final auth = await pump(tester);
    auth.fail = const AuthException('Invalid login credentials');
    await type(tester, 'email', 'a@b.in');
    await type(tester, 'password', 'nope');
    await submit(tester, 'Sign in');
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  testWidgets('a new account needs 8 characters, a matching repeat, then email confirmation', (tester) async {
    final auth = await pump(tester);
    await tester.tap(find.text('New here? Create an account'));
    await tester.pumpAndSettle();

    await type(tester, 'email', 'new@clinic.in');
    await type(tester, 'password', 'short');
    await type(tester, 'confirm', 'other');
    await submit(tester, 'Create account');
    await tester.pumpAndSettle();
    expect(find.text('At least 8 characters'), findsWidgets);
    expect(find.text('The passwords do not match'), findsOneWidget);
    expect(auth.calls, isEmpty);

    await type(tester, 'password', 'long-enough');
    await type(tester, 'confirm', 'long-enough');
    await submit(tester, 'Create account');
    await tester.pumpAndSettle();
    expect(auth.calls, ['create new@clinic.in long-enough']);
    expect(find.textContaining('We emailed a confirmation link to new@clinic.in if it has no account yet'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('forgot password sends a code, then the code sets a new password', (tester) async {
    final auth = await pump(tester);
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('password')), findsNothing);

    await type(tester, 'email', 'desk@clinic.in');
    await submit(tester, 'Send reset code');
    await tester.pumpAndSettle();
    expect(find.textContaining('a reset code is on its way'), findsOneWidget);

    await type(tester, 'code', '123456');
    await type(tester, 'password', 'brand-new-pass');
    await type(tester, 'confirm', 'brand-new-pass');
    await submit(tester, 'Save password and sign in');
    await tester.pumpAndSettle();
    expect(auth.calls, ['reset-code desk@clinic.in', 'reset desk@clinic.in 123456 brand-new-pass']);
  });
}
