import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/supabase_error_mapper.dart';

/// Encapsulates Supabase Auth operations and maps errors to `AppFailure`.
class AuthRepository {
  AuthRepository(this._client);

  static const String resetPasswordRedirectUrl =
      'medicinereminder://reset-password';

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;
  Session? get currentSession => _client.auth.currentSession;
  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  /// Creates an account. The DB trigger creates the `profiles` row using `name`.
  ///
  /// Returns `true` when email confirmation is required before signing in.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'name': name.trim()},
        emailRedirectTo: resetPasswordRedirectUrl,
      );
      return response.session == null;
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<void> resendConfirmationEmail({required String email}) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email.trim(),
        emailRedirectTo: resetPasswordRedirectUrl,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: resetPasswordRedirectUrl,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<void> updatePassword({required String newPassword}) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }
}
