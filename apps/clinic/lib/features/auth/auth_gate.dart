import 'dart:async';

import 'package:dantara_ui/dantara_ui.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/offline/device_store.dart';
import '../../data/offline/offline_repository.dart';
import '../../data/providers.dart';
import '../../data/second_step.dart';
import '../../data/session_scope.dart';
import '../../data/supabase_repository.dart';
import '../../l10n/l10n.dart';
import '../common/formatting.dart';
import 'sign_in_screen.dart';
import 'sign_out.dart';
import 'two_step_auth.dart';
import 'two_step_screens.dart';

/// Signs the user in (email and password, then a code when two-step sign-in
/// applies), makes sure they belong to a clinic (or creates one), then provides the Supabase repository to [child].
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child});
  final Widget child;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _db = Supabase.instance.client;
  late final StreamSubscription<AuthState> _sub;
  late final _passwords = SupabasePasswordAuth(_db.auth);
  late final _twoStep = SupabaseTwoStepAuth(_db.auth);
  Future<(SignInStep, StaffContext?, bool)>? _signedIn;

  /// Whose app is open; null before that.
  String? _openFor;

  /// The second step, asked for while the app is open.
  var _cover = SignInStep.ready;
  var _checking = false;

  /// While a code and a waiting password are sent as one action.
  var _hold = false;
  final _store = openDeviceStore();
  OfflineRepository? _repo;
  StaffContext? _repoCtx;

  @override
  void initState() {
    super.initState();
    _reload();
    secondStep.needed.addListener(_stepNeeded);
    _sub = _db.auth.onAuthStateChange.listen((state) {
      // Nothing about patients stays on a shared device after sign-out.
      if (state.event == AuthChangeEvent.signedOut) {
        unawaited(_repo?.clearDevice() ?? _store.clear());
        _repo?.dispose();
        _repo = null;
        _repoCtx = null;
        _openFor = null;
        _cover = SignInStep.ready;
        _passwords.waitingPassword = null;
      }
      if (_hold) return;
      if (_openFor != null && _openFor == _db.auth.currentUser?.id) {
        // The app stays as it is when the sign-in is renewed (every hour) or a
        // code is entered: reloading would close half-written notes.
        if (state.event == AuthChangeEvent.mfaChallengeVerified) _uncover();
        return;
      }
      setState(_reload);
    });
  }

  /// The server refused something because the second step is missing.
  Future<void> _stepNeeded() async {
    if (_openFor == null || _checking || _cover != SignInStep.ready) return;
    _checking = true;
    try {
      final step = await _step();
      if (mounted && _openFor != null) setState(() => _cover = step);
    } catch (e) {
      debugPrint('Could not check the sign-in: $e'); // The next refusal asks again.
    } finally {
      _checking = false;
    }
  }

  void _uncover() {
    if (_cover == SignInStep.ready) return;
    setState(() => _cover = SignInStep.ready);
    secondStep.done();
    unawaited(_repo?.sync());
  }

  Future<SignInStep> _step() async => SignInStep.values.byName(await _db.rpc<String>('sign_in_step'));

  /// The second step still needed, the clinic to open, and whether a missing
  /// clinic means the person was switched off (rather than new).
  Future<(SignInStep, StaffContext?, bool)> _load() async {
    final step = await _step();
    if (step != SignInStep.ready) return (step, null, false);
    final ctx = await StaffContext.load(_db);
    return (step, ctx, ctx == null && await _switchedOff());
  }

  Future<bool> _switchedOff() async {
    try {
      return await _db.rpc<bool>('my_staff_access_switched_off');
    } on PostgrestException catch (e) {
      // A database without the function yet: treat the person as new.
      if (e.code == 'PGRST202') return false;
      rethrow;
    }
  }

  Future<void> _enterCode(String code) async {
    _hold = true;
    try {
      await _twoStep.enterCode(code);
      await _passwords.saveWaitingPassword();
    } finally {
      _hold = false;
    }
    if (!mounted) return;
    _openFor == null ? setState(_reload) : _uncover();
  }

  Widget _stepScreen(SignInStep step) {
    void signOut() => confirmSignOut(context, _repo, _db.auth.signOut);
    return step == SignInStep.setup
        ? TwoStepSetupScreen(auth: _twoStep, onDone: () {}, onSignOut: signOut)
        : TwoStepCodeScreen(
            onCode: _enterCode,
            onSignOut: signOut,
            savesPassword: _passwords.waitingPassword != null,
          );
  }

  /// One offline-capable repository per signed-in staff member and branch, so
  /// the outbox survives rebuilds.
  OfflineRepository _repositoryFor(StaffContext ctx) {
    final same = _repoCtx != null && _repoCtx!.staffId == ctx.staffId && _repoCtx!.branchId == ctx.branchId;
    if (!same || _repo == null) {
      _repo?.dispose();
      _repo = OfflineRepository(SupabaseRepository(_db, ctx), _store);
      _repoCtx = ctx;
    }
    return _repo!;
  }

  void _reload() {
    _signedIn = _db.auth.currentSession == null ? null : _load();
  }

  @override
  void dispose() {
    secondStep.needed.removeListener(_stepNeeded);
    _sub.cancel();
    _repo?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_db.auth.currentSession == null) return SignInScreen(auth: _passwords);
    // Nothing is kept on the device before the clinic opens, so nothing can be lost.
    void signOut() => confirmSignOut(context, null, _db.auth.signOut);
    return FutureBuilder(
      future: _signedIn,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(actions: [_SignOutButton(onSignOut: signOut)]),
            body: ErrorState(
              title: tr.couldNotLoad,
              retryLabel: tr.tryAgain,
              message: friendlyError(snap.error!),
              onRetry: () => setState(_reload),
            ),
          );
        }
        final (step, ctx, switchedOff) = snap.data!;
        if (step != SignInStep.ready) return _stepScreen(step);
        if (switchedOff) return _SwitchedOffScreen(onSignOut: signOut);
        if (ctx == null) return _OnboardingScreen(onDone: () => setState(_reload), onSignOut: signOut);
        final repo = _repositoryFor(ctx);
        _openFor = _db.auth.currentUser?.id;
        return CoverWhile(
          cover: _cover == SignInStep.ready ? null : _stepScreen(_cover),
          child: SessionScope(
            key: ObjectKey(repo),
            repository: repo,
            signOut: _db.auth.signOut,
            overrides: [twoStepAuthProvider.overrideWithValue(_twoStep)],
            child: widget.child,
          ),
        );
      },
    );
  }
}

/// Sign-out for the screens shown before the clinic opens.
class _SignOutButton extends StatelessWidget {
  const _SignOutButton({required this.onSignOut});
  final VoidCallback onSignOut;
  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('gate-sign-out'),
    tooltip: tr.signOut,
    icon: const Icon(Icons.logout),
    onPressed: onSignOut,
  );
}

/// Shown instead of clinic set-up to someone whose clinic switched them off.
class _SwitchedOffScreen extends StatelessWidget {
  const _SwitchedOffScreen({required this.onSignOut});
  final VoidCallback onSignOut;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(actions: [_SignOutButton(onSignOut: onSignOut)]),
    body: EmptyState(
      key: const Key('switched-off'),
      icon: Icons.person_off_outlined,
      title: tr.yourAccessHasBeenSwitchedOff,
      message: tr.theClinicSwitchedOffYourAccess,
      action: FilledButton(onPressed: onSignOut, child: Text(tr.signOut)),
    ),
  );
}

/// First sign-in with no clinic yet: create the organization, first branch and chair.
class _OnboardingScreen extends StatefulWidget {
  const _OnboardingScreen({required this.onDone, required this.onSignOut});
  final VoidCallback onDone;
  final VoidCallback onSignOut;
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
    appBar: AppBar(title: Text(tr.setUpYourClinic), actions: [_SignOutButton(onSignOut: widget.onSignOut)]),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(tr.tellUsAboutYourClinic, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(tr.thisTakesAMinuteChairsOpening, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 24),
              TextFormField(
                controller: _you,
                decoration: InputDecoration(labelText: tr.yourNameEGDrKavya),
                validator: (v) => v!.trim().isEmpty ? tr.required : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _clinic,
                decoration: InputDecoration(labelText: tr.clinicName),
                validator: (v) => v!.trim().isEmpty ? tr.required : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _branch,
                decoration: InputDecoration(labelText: tr.branchAreaEGIndiranagar),
                validator: (v) => v!.trim().isEmpty ? tr.required : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _state,
                decoration: InputDecoration(labelText: tr.stateForGst),
                items: [for (final e in _states.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => _state = v!,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _prefix,
                decoration: InputDecoration(labelText: tr.invoicePrefix14LettersE),
                validator: (v) => RegExp(r'^[A-Za-z0-9]{1,4}$').hasMatch(v!.trim()) ? null : tr.n14LettersOrDigits,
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
                            showMessage(context, friendlyError(e));
                          }
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      },
                child: Text(tr.createClinic),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
