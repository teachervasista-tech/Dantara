import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'patient_requests_test.dart' show pumpAs;
import 'preview_test.dart' show tapKey;

Future<void> openAccounts(WidgetTester tester) async {
  await tester.tap(find.text('Settings').first);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('open-accounts')));
  await tapKey(tester, 'open-accounts');
}

Finder get accountsList =>
    find.descendant(of: find.byKey(const Key('accounts-list')), matching: find.byType(Scrollable)).first;

Future<void> fill(WidgetTester tester, String key, String text) async {
  final field = find.byKey(Key(key));
  await tester.scrollUntilVisible(field, 200, scrollable: accountsList);
  await tester.enterText(field, text);
}

/// The status shown on one account's card: "Set up" or "Not set up".
Future<String> status(WidgetTester tester, String provider) async {
  final chip = find.byKey(Key('account-status-$provider'));
  await tester.scrollUntilVisible(chip, 200, scrollable: accountsList);
  final label = find.descendant(of: chip, matching: find.byType(Text));
  return tester.widget<Text>(label.first).data!;
}

Future<void> save(WidgetTester tester, String provider) async {
  final button = find.byKey(Key('save-account-$provider'));
  await tester.scrollUntilVisible(button, 200, scrollable: accountsList);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an owner adds the clinic\'s WhatsApp account; keys are never shown again', (tester) async {
    final app = await pumpAs(tester, 'owner');
    await openAccounts(tester);
    for (final p in ['razorpay', 'sms', 'whatsapp']) {
      expect(await status(tester, p), 'Not set up');
    }

    await fill(tester, 'account-whatsapp-phone_number_id', '1234567890');
    await fill(tester, 'account-whatsapp-token', 'EAAsecret-token');
    await save(tester, 'whatsapp');
    expect(find.text('Enter every key the first time.'), findsOneWidget, reason: 'the app secret is missing');

    await fill(tester, 'account-whatsapp-app_secret', 'app-secret-123');
    await tester.ensureVisible(find.byKey(const Key('account-code-language-te')));
    await tester.tap(find.byKey(const Key('account-code-language-te')));
    await tester.pump();
    await save(tester, 'whatsapp');
    expect(find.text('WhatsApp saved'), findsOneWidget);
    expect(await status(tester, 'whatsapp'), 'Set up');

    final saved = (await app.repo.clinicAccounts()).single;
    expect(saved.provider, AccountProvider.whatsapp);
    expect(saved.text('phone_number_id'), '1234567890');
    expect(saved.codeLanguages, ['en', 'te']);
    expect(saved.settings.values.join(), isNot(contains('EAAsecret')), reason: 'keys are not in the settings');

    // The keys are cleared from the screen and never filled back in.
    expect(find.text('EAAsecret-token'), findsNothing);
    expect(find.text('Saved. Leave empty to keep it.'), findsNWidgets(2));
    expect(find.byKey(const Key('verify-token')), findsOneWidget);
    expect(find.textContaining('/functions/v1/whatsapp-webhook/'), findsOneWidget);

    // A later save with empty keys keeps them.
    await fill(tester, 'account-whatsapp-otp_template', 'clinic_code');
    await save(tester, 'whatsapp');
    expect((await app.repo.clinicAccounts()).single.text('otp_template'), 'clinic_code');

    final remove = find.byKey(const Key('remove-account-whatsapp'));
    await tester.scrollUntilVisible(remove, 200, scrollable: accountsList);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    await tapKey(tester, 'remove-account-confirm');
    expect(await app.repo.clinicAccounts(), isEmpty);
    expect(await status(tester, 'whatsapp'), 'Not set up');
  });

  testWidgets('a manager sees which accounts are set up, but cannot change them', (tester) async {
    final app = await pumpAs(tester, 'manager');
    app.repo.role = 'owner';
    await app.repo.saveClinicAccount(
      AccountProvider.razorpay,
      settings: {'key_id': 'rzp_test_ABC123'},
      keys: {'key_secret': 'secret-1234', 'webhook_secret': 'hook-1234'},
    );
    app.repo.role = 'manager';
    await openAccounts(tester);
    expect(find.text('Only an owner can change these.'), findsOneWidget);
    expect(await status(tester, 'whatsapp'), 'Not set up');
    expect(await status(tester, 'razorpay'), 'Set up');
    expect(find.byKey(const Key('save-account-razorpay')), findsNothing);
    expect(find.byKey(const Key('account-razorpay-key_secret')), findsNothing, reason: 'no key fields at all');
    expect(find.text('rzp_test_ABC123'), findsOneWidget);
    expect(
      () => app.repo.saveClinicAccount(AccountProvider.sms, settings: const {}, keys: const {'auth_key': 'k1234567'}),
      throwsStateError,
    );
  });

  testWidgets('the front desk does not see the accounts', (tester) async {
    await pumpAs(tester, 'front_desk');
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('open-accounts')), findsNothing);
  });
}
