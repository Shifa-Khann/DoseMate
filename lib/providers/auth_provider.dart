import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_failure.dart';
import '../repositories/auth_repository.dart';

/// Tracks Supabase authentication and password-recovery state for the UI.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._repository) {
    _user = _repository.currentUser;
    _authSubscription = _repository.onAuthStateChange.listen(
      _handleAuthState,
      onError: (Object error, StackTrace stackTrace) {
        _error = const AppFailure(
          'Your session could not be refreshed. Please sign in again.',
          code: 'session_error',
        );
        notifyListeners();
      },
    );
  }

  final AuthRepository _repository;
  StreamSubscription<AuthState>? _authSubscription;

  User? _user;
  bool _isRecoveringPassword = false;
  bool _isBusy = false;
  AppFailure? _error;

  User? get user => _user;
  String? get email => _user?.email;
  bool get isAuthenticated => _user != null;
  bool get isRecoveringPassword => _isRecoveringPassword;
  bool get isBusy => _isBusy;
  AppFailure? get error => _error;

  void _handleAuthState(AuthState state) {
    final previousUserId = _user?.id;
    _user = state.session?.user;

    if (state.event == AuthChangeEvent.passwordRecovery) {
      _isRecoveringPassword = true;
    } else if (state.event == AuthChangeEvent.signedOut) {
      _isRecoveringPassword = false;
    }

    if (previousUserId != _user?.id ||
        state.event == AuthChangeEvent.passwordRecovery ||
        state.event == AuthChangeEvent.signedOut ||
        state.event == AuthChangeEvent.userUpdated) {
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  void clearRecovery() {
    if (!_isRecoveringPassword) return;
    _isRecoveringPassword = false;
    notifyListeners();
  }

  Future<bool> signIn({required String email, required String password}) async {
    return _run(() => _repository.signIn(email: email, password: password));
  }

  /// Returns `null` on failure, `true` if email confirmation is required,
  /// or `false` if signed in immediately.
  Future<bool?> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    _setBusy(true);
    _error = null;
    notifyListeners();
    try {
      final needsConfirmation = await _repository.signUp(
        name: name,
        email: email,
        password: password,
      );
      return needsConfirmation;
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _setBusy(false);
      notifyListeners();
    }
  }

  Future<bool> resendConfirmationEmail({required String email}) async {
    return _run(() => _repository.resendConfirmationEmail(email: email));
  }

  Future<bool> sendPasswordResetEmail({required String email}) async {
    return _run(() => _repository.sendPasswordResetEmail(email: email));
  }

  Future<bool> updatePassword({required String newPassword}) async {
    final ok = await _run(
      () => _repository.updatePassword(newPassword: newPassword),
    );
    if (ok) {
      _isRecoveringPassword = false;
      notifyListeners();
    }
    return ok;
  }

  Future<bool> signOut() async {
    final ok = await _run(_repository.signOut);
    if (ok) {
      _user = null;
      _isRecoveringPassword = false;
      notifyListeners();
    }
    return ok;
  }

  Future<bool> _run(Future<void> Function() action) async {
    _setBusy(true);
    _error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      return false;
    } finally {
      _setBusy(false);
      notifyListeners();
    }
  }

  void _setBusy(bool value) {
    _isBusy = value;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
