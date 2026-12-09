import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/offline/offline_repository.dart';
import '../../data/offline/offline_store.dart';
import '../../data/providers.dart';
import '../../data/supabase_repository.dart';

/// Signs the user in (email OTP), makes sure they belong to a clinic
/// (or creates one), then provides the Supabase repository to [child].
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child});
  final Widget child;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _db = Supabase.instance.client;
  late final StreamSubscription<AuthState> _sub;
  Future<StaffContext?>? _ctx;
  OfflineRepository? _repo;
  StaffContext? _repoCtx;

  @override
  void initState() {
    super.initState();
    _reload();
    _sub = _db.auth.onAuthStateChange.listen((state) {
      // Nothing about patients stays on a shared device after sign-out.
      if (state.event == AuthChangeEvent.signedOut) {
        unawaited(_repo?.clearDevice() ?? PrefsOfflineStore().clear());
        _repo?.dispose();
        _repo = null;
        _repoCtx = null;
      }
      setState(_reload);
    });
  }

  /// One offline-capable repository per signed-in staff member and branch, so
  /// the outbox survives rebuilds.
  OfflineRepository _repositoryFor(StaffContext ctx) {
    final same = _repoCtx != null && _repoCtx!.staffId == ctx.staffId && _repoCtx!.branchId == ctx.branchId;
    if (!same || _repo == null) {
      _repo?.dispose();
      _repo = OfflineRepository(SupabaseRepository(_db, ctx), PrefsOfflineStore());
      _repoCtx = ctx;
    }
    return _repo!;
  }

  void _reload() => _ctx = _db.auth.currentSession == null ? null : StaffContext.load(_db);

  @override
  void dispose() {
    _sub.cancel();
    _repo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_db.auth.currentSession == null) return const _SignInScreen();
    return FutureBuilder<StaffContext?>(
      future: _ctx,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(body: Center(child: Text('Could not load your clinic: ${snap.error}')));
        }
        final ctx = snap.data;
        if (ctx == null) return _OnboardingScreen(onDone: () => setState(_reload));
        return ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(_repositoryFor(ctx)),
            signOutProvider.overrideWithValue(_db.auth.signOut),
          ],
          child: widget.child,
        );
      },
    );
  }
}

class _SignInScreen extends StatefulWidget {
  const _SignInScreen();
  @override
  State<_SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<_SignInScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  var _sent = false;
  var _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Dantara', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  enabled: !_sent,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Work email'),
                ),
                if (_sent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '6-digit code from your email'),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          if (!_sent) {
                            await auth.signInWithOtp(email: _email.text.trim());
                            setState(() => _sent = true);
                          } else {
                            await auth.verifyOTP(
                              email: _email.text.trim(),
                              token: _code.text.trim(),
                              type: OtpType.email,
                            );
                          }
                        }),
                  child: Text(_sent ? 'Verify' : 'Send code'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// First sign-in with no clinic yet: create the organization, first branch and chair.
class _OnboardingScreen extends StatefulWidget {
  const _OnboardingScreen({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<_OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _clinic = TextEditingController();
  final _branch = TextEditingController();
  final _you = TextEditingController();
  final _prefix = TextEditingController();
  String _state = '29';
  var _busy = false;

  static const _states = {
    '07': 'Delhi',
    '09': 'Uttar Pradesh',
    '24': 'Gujarat',
    '27': 'Maharashtra',
    '29': 'Karnataka',
    '32': 'Kerala',
    '33': 'Tamil Nadu',
    '36': 'Telangana',
    '37': 'Andhra Pradesh',
    '19': 'West Bengal',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Set up your clinic')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextFormField(
                controller: _you,
                decoration: const InputDecoration(labelText: 'Your name (e.g. Dr. Kavya Rao)'),
                validator: (v) => v!.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _clinic,
                decoration: const InputDecoration(labelText: 'Clinic name'),
                validator: (v) => v!.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _branch,
                decoration: const InputDecoration(labelText: 'Branch / area (e.g. Indiranagar)'),
                validator: (v) => v!.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _state,
                decoration: const InputDecoration(labelText: 'State (for GST)'),
                items: [for (final e in _states.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => _state = v!,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _prefix,
                decoration: const InputDecoration(labelText: 'Invoice prefix (1–4 letters, e.g. IND)'),
                validator: (v) => RegExp(r'^[A-Za-z0-9]{1,4}$').hasMatch(v!.trim()) ? null : '1–4 letters or digits',
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () async {
                        if (!_form.currentState!.validate()) return;
                        setState(() => _busy = true);
                        try {
                          await Supabase.instance.client.rpc(
                            'create_organization',
                            params: {
                              'p_name': _clinic.text.trim(),
                              'p_branch_name': _branch.text.trim(),
                              'p_state_code': _state,
                              'p_invoice_prefix': _prefix.text.trim(),
                              'p_display_name': _you.text.trim(),
                            },
                          );
                          widget.onDone();
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                          }
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
                child: const Text('Create clinic'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
