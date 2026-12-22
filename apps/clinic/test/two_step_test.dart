import 'dart:convert';

import 'package:dantara_clinic/data/demo_repository.dart';
import 'package:dantara_clinic/data/offline/offline_repository.dart';
import 'package:dantara_clinic/data/offline/offline_store.dart';
import 'package:dantara_clinic/data/providers.dart';
import 'package:dantara_clinic/data/second_step.dart';
import 'package:dantara_clinic/data/session_scope.dart';
import 'package:dantara_clinic/features/auth/auth_gate.dart';
import 'package:dantara_clinic/features/auth/two_step_auth.dart';
import 'package:dantara_clinic/main.dart';
import 'package:dantara_core/dantara_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'plans_billing_test.dart' show now, tapVisible;

const needsStep = PostgrestException(
  message: 'Finish signing in: two-step sign-in is needed.',
  code: secondStepCode,
);

class FakeTwoStep implements TwoStepAuth {
  FakeTwoStep([List<String> ids = const []])
    : mine = [for (final id in ids) Authenticator(id: id, addedAt: DateTime(2026, 12, 1))];
  final List<Authenticator> mine;

  @override
  Future<List<Authenticator>> authenticators() async => [...mine];
  @override
  Future<NewAuthenticator> begin() async =>
      const NewAuthenticator(id: 'new', secret: 'ABCDEFGHIJ', uri: 'otpauth://totp/Dantara:x?secret=ABCDEFGHIJ');
  @override
  Future<void> finish(String id, String code) async {
    if (code != '123456') throw const AuthException('Invalid TOTP code entered', code: 'mfa_verification_failed');
    mine.add(Authenticator(id: id, addedAt: DateTime(2026, 12, 11)));
  }

  @override
  Future<void> enterCode(String code) => throw UnimplementedError();
  @override
  Future<void> remove(String id) async => mine.removeWhere((a) => a.id == id);
}

/// Refuses, as the database does, until the second step is done.
class _Strict extends DemoRepository {
  _Strict() : super(today: now);
  var ready = false;
  void _check() => ready ? null : throw needsStep;

  @override
  Future<Appointment> setAppointmentStatus(Appointment a, AppointmentStatus next) {
    _check();
    return super.setAppointmentStatus(a, next);
  }

  @override
  Future<List<Procedure>> procedures() async {
    _check();
    return super.procedures();
  }
}

/// As much of Supabase as signing in needs.
class FakeSupabase {
  String step = 'ready';
  String password = 'old-password';
  var twoFactor = false;
  var noClinic = false; // signed in, but no clinic set up yet
  var switchedOff = false; // with noClinic: the clinic switched this person off
  var oldDatabase = false; // the database does not have my_staff_access_switched_off yet
  final codes = <String, String>{}; // authenticator id -> its current code
  final calls = <String>[];

  static const uid = '00000000-0000-0000-0000-000000000001';
  String _b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  Map<String, Object?> get user => {
    'id': uid,
    'aud': 'authenticated',
    'email': 'a@b.in',
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
    'created_at': '2026-12-01T00:00:00Z',
    'factors': [
      for (final id in codes.keys)
        {
          'id': id,
          'factor_type': 'totp',
          'status': 'verified',
          'created_at': '2026-12-01T00:00:00Z',
          'updated_at': '2026-12-01T00:00:00Z',
        },
    ],
  };
  Map<String, Object?> session(String aal) => {
    'access_token':
        '${_b64({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${_b64({'sub': uid, 'aal': aal, 'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600})}.${_b64('x')}',
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'r',
    'user': user,
  };

  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path;
    final body = r.body.isEmpty ? const {} : (jsonDecode(r.body) as Map?) ?? const {};
    calls.add('${r.method} $path');
    http.Response json(Object? o, [int status = 200]) =>
        http.Response(jsonEncode(o), status, headers: {'content-type': 'application/json'}, request: r);
    final aal = r.headers['Authorization']?.split('.').elementAtOrNull(1);
    final level = aal == null ? null : (jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(aal)))) as Map)['aal'];

    if (path.endsWith('/token')) return json(session('aal1'));
    if (path.endsWith('/recover')) return json({});
    if (path.endsWith('/auth/v1/verify')) return json(session('aal1'));
    if (path.endsWith('/logout')) return http.Response('', 204, request: r);
    if (path.endsWith('/user') && r.method == 'GET') return json(user);
    if (path.endsWith('/user')) {
      if (codes.isNotEmpty && level != 'aal2') return json({'error_code': 'insufficient_aal', 'message': 'AAL2 required'}, 401);
      password = body['password'] as String;
      return json(user);
    }
    if (path.endsWith('/challenge')) {
      return json({'id': 'c', 'type': 'totp', 'expires_at': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 300});
    }
    if (path.contains('/factors/') && path.endsWith('/verify')) {
      final id = path.split('/').reversed.elementAt(1);
      if (codes[id] != body['code']) return json({'error_code': 'mfa_verification_failed', 'message': 'Invalid TOTP code'}, 422);
      step = 'ready';
      return json(session('aal2'));
    }
    if (path.endsWith('/rpc/sign_in_step')) return json(step);
    if (step != 'ready') return json({'code': secondStepCode, 'message': needsStep.message}, 400);
    if (path.endsWith('/rpc/accept_staff_invites')) return json(0);
    if (path.endsWith('/rpc/my_staff_access_switched_off')) {
      return oldDatabase
          ? json({'code': 'PGRST202', 'message': 'Could not find the function public.my_staff_access_switched_off'}, 404)
          : json(switchedOff);
    }
    if (path.endsWith('/staff_members')) return json(noClinic ? [] : [{'id': 's1', 'org_id': 'o1', 'role': 'owner', 'branch_ids': null}]);
    if (path.endsWith('/branches')) return json({'id': 'b1', 'state_code': '29', 'opening_hours': null});
    return json({'message': 'unexpected $path'}, 500);
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    SharedPreferences.setMockInitialValues({}); // Supabase's own use of it.
  });

  test('only the missing second step counts as one', () {
    expect(isSecondStepError(needsStep), isTrue);
    expect(isSecondStepError(const StorageException('Finish signing in: two-step sign-in is needed.')), isTrue);
    expect(isSecondStepError(const PostgrestException(message: 'not allowed', code: '42501')), isFalse);
  });

  test('the connection notices a refusal and passes the answer on unchanged', () async {
    var needed = 0;
    final client = SecondStepClient(
      MockClient((r) async => switch (r.url.path) {
        '/step' => http.Response('{"code":"DT2SV","message":"x"}', 400),
        '/other' => http.Response('{"code":"42501"}', 403),
        _ => http.Response('mentions DT2SV', 200),
      }),
      () => needed++,
    );
    final r = await client.get(Uri.parse('https://x.in/step'));
    expect((r.statusCode, r.body, needed), (400, '{"code":"DT2SV","message":"x"}', 1));
    expect((await client.get(Uri.parse('https://x.in/other'))).body, '{"code":"42501"}');
    await client.get(Uri.parse('https://x.in/fine'));
    expect(needed, 1);
  });

  test('changes made before the code is entered wait and are not reported as refused', () async {
    final inner = _Strict();
    final repo = OfflineRepository(inner, MemoryOfflineStore(), retryEvery: null);
    addTearDown(repo.dispose);
    final a = (await inner.appointmentsOn(now)).firstWhere((a) => a.status == AppointmentStatus.booked);
    await repo.setAppointmentStatus(a, AppointmentStatus.confirmed);
    await repo.sync();
    final waiting = repo.status.value;
    expect((waiting.pending, waiting.conflicts.length, waiting.offline), (1, 0, false));
    inner.ready = true;
    await repo.sync();
    expect(repo.status.value.pending, 0);
    expect((await inner.appointmentsOn(now)).firstWhere((x) => x.id == a.id).status, AppointmentStatus.confirmed);
  });

  testWidgets('what was refused loads by itself once the code is entered', (tester) async {
    final repo = _Strict();
    await tester.pumpWidget(SessionScope(
      repository: repo,
      child: MaterialApp(
        home: Consumer(
          builder: (_, ref, _) => Text(switch (ref.watch(proceduresProvider)) {
            AsyncData(:final value) when value.isNotEmpty => 'loaded',
            _ => 'waiting',
          }),
        ),
      ),
    ));
    await tester.pump(const Duration(minutes: 5)); // Past any automatic retries.
    await tester.pump(const Duration(minutes: 5));
    expect(find.text('waiting'), findsOneWidget);
    repo.ready = true;
    secondStep.done();
    await tester.pump();
    await tester.pump();
    expect(find.text('loaded'), findsOneWidget);
  });

  group('Settings', () {
    Future<(DemoRepository, FakeTwoStep)> open(WidgetTester tester, FakeTwoStep auth) async {
      tester.view.physicalSize = const Size(1280, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = DemoRepository(today: now);
      await tester.pumpWidget(SessionScope(
        repository: repo,
        overrides: [clockProvider.overrideWithValue(() => now), twoStepAuthProvider.overrideWithValue(auth)],
        child: const DantaraApp(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      return (repo, auth);
    }

    testWidgets('warns while it is off, and sets it up', (tester) async {
      final (_, auth) = await open(tester, FakeTwoStep());
      expect(find.textContaining('A stolen password is enough'), findsOneWidget);
      await tapVisible(tester, find.byKey(const Key('open-two-step')));
      expect(tester.widget<SwitchListTile>(find.byKey(const Key('require-two-step'))).onChanged, isNull);
      await tapVisible(tester, find.byKey(const Key('add-authenticator')));
      expect(find.text('ABCD EFGH IJ'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('two-step-code')), '000000');
      await tester.pumpAndSettle();
      expect(find.textContaining('That code did not work'), findsOneWidget);
      expect(auth.mine, isEmpty);
      await tester.enterText(find.byKey(const Key('two-step-code')), '123456');
      await tester.pumpAndSettle();
      expect(auth.mine, hasLength(1));
      expect(find.text('Two-step sign-in is on'), findsOneWidget);
      expect(find.textContaining('11 Dec 2026'), findsOneWidget);
    });

    testWidgets('the owner requires it, then cannot remove their only phone', (tester) async {
      final (repo, auth) = await open(tester, FakeTwoStep(['a1']));
      await tapVisible(tester, find.byKey(const Key('open-two-step')));
      await tapVisible(tester, find.byKey(const Key('require-two-step')));
      expect(find.textContaining('Dr. Arjun Shetty, Lakshmi N'), findsOneWidget, reason: 'who will be stopped');
      await tapVisible(tester, find.byKey(const Key('confirm-two-step')));
      expect(await repo.twoStepRequired(), isTrue);
      await tapVisible(tester, find.widgetWithText(TextButton, 'Remove'));
      expect(find.textContaining('add another phone before removing'), findsOneWidget);
      expect(auth.mine, hasLength(1));
    });

    testWidgets('only others can be reset', (tester) async {
      final (repo, _) = await open(tester, FakeTwoStep(['a1']));
      await tapVisible(tester, find.byKey(const Key('open-two-step')));
      expect(await repo.staffWithTwoStep(), {'d1'});
      expect(find.widgetWithText(TextButton, 'Reset'), findsNothing);
    });
  });

  group('Signing in', () {
    late FakeSupabase server;
    late int opened;

    Future<void> start(WidgetTester tester, void Function(FakeSupabase s) set) async {
      server = FakeSupabase();
      set(server);
      opened = 0;
      await tester.runAsync(() => Supabase.initialize(
        url: 'https://x.supabase.co',
        publishableKey: 'k',
        httpClient: SecondStepClient(MockClient(server.answer), secondStep.needed.call),
        authOptions: const FlutterAuthClientOptions(
          localStorage: EmptyLocalStorage(),
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
          detectSessionInUri: false,
        ),
      ));
      addTearDown(() => tester.runAsync(Supabase.instance.dispose));
      await tester.pumpWidget(MaterialApp(home: AuthGate(child: _App(() => opened++))));
      await tester.pumpAndSettle();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    Future<void> signIn(WidgetTester tester) async {
      await tester.enterText(find.byKey(const Key('email')), 'a@b.in');
      await tester.enterText(find.byKey(const Key('password')), 'old-password');
      await tapNoSettle(tester, find.widgetWithText(FilledButton, 'Sign in'));
      await settle(tester);
    }

    testWidgets('without two-step sign-in the password opens the app', (tester) async {
      await start(tester, (_) {});
      await signIn(tester);
      expect(find.text('the app'), findsOneWidget);
    });

    testWidgets('before the clinic is set up, the person can still sign out', (tester) async {
      await start(tester, (s) => s.noClinic = true);
      await signIn(tester);
      expect(find.text('Set up your clinic'), findsOneWidget);
      await tapNoSettle(tester, find.byKey(const Key('gate-sign-out')));
      await settle(tester);
      await tapNoSettle(tester, find.byKey(const Key('confirm-sign-out')));
      await settle(tester);
      expect(server.calls, contains('POST /auth/v1/logout'));
      expect(find.byKey(const Key('email')), findsOneWidget);
    });

    testWidgets('someone the clinic switched off is told so, not offered a new clinic', (tester) async {
      await start(tester, (s) => s
        ..noClinic = true
        ..switchedOff = true);
      await signIn(tester);
      expect(find.text('Your access has been switched off'), findsOneWidget);
      expect(find.textContaining("Ask the clinic's owner"), findsOneWidget);
      expect(find.text('Set up your clinic'), findsNothing);
      await tapNoSettle(tester, find.widgetWithText(FilledButton, 'Sign out'));
      await settle(tester);
      await tapNoSettle(tester, find.byKey(const Key('confirm-sign-out')));
      await settle(tester);
      expect(server.calls, contains('POST /auth/v1/logout'));
      expect(find.byKey(const Key('email')), findsOneWidget);
    });

    testWidgets('before the database knows about switched-off staff, a new person still sets up a clinic', (tester) async {
      await start(tester, (s) => s
        ..noClinic = true
        ..oldDatabase = true);
      await signIn(tester);
      expect(find.text('Set up your clinic'), findsOneWidget);
    });

    testWidgets('a code from the second phone works too', (tester) async {
      await start(tester, (s) => s
        ..step = 'code'
        ..codes.addAll({'lost': '111111', 'spare': '222222'}));
      await signIn(tester);
      expect(find.text('Enter the code from your phone'), findsOneWidget);
      expect(find.text('the app'), findsNothing);
      expect(server.calls.where((c) => c.contains('/rest/') && !c.contains('sign_in_step')), isEmpty);
      await tester.enterText(find.byKey(const Key('two-step-code')), '999999');
      await settle(tester);
      expect(find.textContaining('That code did not work'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('two-step-code')), '222222');
      await settle(tester);
      expect(find.text('the app'), findsOneWidget);
    });

    testWidgets('a password reset is saved after the code', (tester) async {
      await start(tester, (s) => s
        ..step = 'code'
        ..codes['a'] = '111111');
      await tester.tap(find.text('Forgot password?'));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('email')), 'a@b.in');
      await tapNoSettle(tester, find.widgetWithText(FilledButton, 'Send reset code'));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('code')), '123456');
      await tester.enterText(find.byKey(const Key('password')), 'brand-new-pass');
      await tester.enterText(find.byKey(const Key('confirm')), 'brand-new-pass');
      await tapNoSettle(tester, find.widgetWithText(FilledButton, 'Save password and sign in'));
      await settle(tester);
      expect(find.text('This also saves your new password.'), findsOneWidget);
      expect(server.password, 'old-password');
      await tester.enterText(find.byKey(const Key('two-step-code')), '111111');
      await settle(tester);
      expect(server.password, 'brand-new-pass');
      expect(find.text('the app'), findsOneWidget);
    });

    testWidgets('asked in the middle of work, it covers the app and keeps what was typed', (tester) async {
      await start(tester, (_) {});
      await signIn(tester);
      await tester.enterText(find.byType(TextField), 'half a note');
      server
        ..step = 'code'
        ..codes['a'] = '111111';
      await tester.runAsync(() async {
        try {
          await Supabase.instance.client.from('patients').select();
        } on PostgrestException catch (_) {}
      });
      await settle(tester);
      expect(find.text('Enter the code from your phone'), findsOneWidget);
      expect(find.text('half a note'), findsNothing, reason: 'nothing of the app shows');
      await tester.enterText(find.byKey(const Key('two-step-code')), '111111');
      await settle(tester);
      expect(find.text('Enter the code from your phone'), findsNothing);
      expect(find.text('half a note'), findsOneWidget);
      expect(opened, 1, reason: 'the app was never closed');
    });

    testWidgets('renewing the sign-in every hour leaves the open app alone', (tester) async {
      await start(tester, (_) {});
      await signIn(tester);
      await tester.enterText(find.byType(TextField), 'half a note');
      await tester.runAsync(() => Supabase.instance.client.auth.refreshSession());
      await settle(tester);
      expect((find.text('half a note').evaluate().length, opened), (1, 1));
    });
  });
}

Future<void> tapNoSettle(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
}

class _App extends StatefulWidget {
  const _App(this.onOpen);
  final VoidCallback onOpen;
  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  @override
  void initState() {
    super.initState();
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Column(children: [Text('the app'), TextField()]));
}
