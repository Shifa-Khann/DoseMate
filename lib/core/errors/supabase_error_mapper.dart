import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_failure.dart';

/// Converts Supabase and runtime errors into safe, user-friendly [AppFailure]s.
///
/// Never exposes raw exception text, tokens, or health data.
AppFailure mapToAppFailure(Object error) {
  if (error is AppFailure) return error;

  if (error is AuthException) {
    final code = (error.code ?? '').toLowerCase();
    final lowerMessage = error.message.toLowerCase();

    if (code == 'email_not_confirmed' ||
        lowerMessage.contains('email not confirmed')) {
      return const AppFailure(
        'Please confirm your email address before signing in. Check your inbox or request a new confirmation email.',
        code: 'email_not_confirmed',
      );
    }
    if (code == 'invalid_credentials' ||
        lowerMessage.contains('invalid login credentials')) {
      return const AppFailure(
        'Incorrect email or password. Please try again.',
        code: 'invalid_credentials',
      );
    }
    if (code == 'user_already_exists' ||
        lowerMessage.contains('already registered') ||
        lowerMessage.contains('already exists')) {
      return const AppFailure(
        'An account with this email already exists. Try signing in instead.',
        code: 'user_already_exists',
      );
    }
    if (code == 'weak_password' || lowerMessage.contains('weak password')) {
      return const AppFailure(
        'Please choose a stronger password (at least 8 characters).',
        code: 'weak_password',
      );
    }
    if (code == 'over_email_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        error.statusCode == '429') {
      return const AppFailure(
        'Too many attempts. Please wait a minute and try again.',
        code: 'rate_limited',
        isRetryable: true,
      );
    }
    if (lowerMessage.contains('same password')) {
      return const AppFailure(
        'Your new password must be different from your current password.',
        code: 'same_password',
      );
    }
    if (_looksOffline(lowerMessage)) {
      return AppFailure.offline;
    }
    return const AppFailure(
      'Unable to complete the account request. Please try again.',
      code: 'auth_error',
      isRetryable: true,
    );
  }

  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == '42501') {
      return const AppFailure(
        'You do not have permission to perform this action.',
        code: 'forbidden',
      );
    }
    if (code == '23514' || code == '22P02' || code == '23502') {
      return const AppFailure(
        'Please check the entered details and try again.',
        code: 'invalid_input',
      );
    }
    if (code == '23505') {
      return const AppFailure('This item already exists.', code: 'duplicate');
    }
    if (code == 'PGRST116') {
      return const AppFailure(
        'The requested item could not be found.',
        code: 'not_found',
      );
    }
    if (_looksOffline(error.message.toLowerCase())) {
      return AppFailure.offline;
    }
    return const AppFailure(
      'Could not save or load your data right now. Please try again.',
      code: 'database_error',
      isRetryable: true,
    );
  }

  if (error is StorageException) {
    final lower = error.message.toLowerCase();
    if (lower.contains('size') || error.statusCode == '413') {
      return const AppFailure(
        'That image is too large. Please pick a smaller photo.',
        code: 'file_too_large',
      );
    }
    if (lower.contains('mime') || lower.contains('type')) {
      return const AppFailure(
        'Unsupported image format. Please choose a JPEG, PNG, or WebP photo.',
        code: 'invalid_file_type',
      );
    }
    if (_looksOffline(lower)) {
      return AppFailure.offline;
    }
    return const AppFailure(
      'Could not upload or load the image right now. Please try again.',
      code: 'storage_error',
      isRetryable: true,
    );
  }

  if (error is TimeoutException) {
    return const AppFailure(
      'The request timed out. Please check your connection and try again.',
      code: 'timeout',
      isRetryable: true,
    );
  }

  if (_looksOffline(error.toString().toLowerCase())) {
    return AppFailure.offline;
  }

  return AppFailure.unexpected;
}

bool _looksOffline(String lowerMessage) {
  return lowerMessage.contains('socketexception') ||
      lowerMessage.contains('failed host lookup') ||
      lowerMessage.contains('network is unreachable') ||
      lowerMessage.contains('clientexception') ||
      lowerMessage.contains('connection refused') ||
      lowerMessage.contains('xmlhttprequest') ||
      lowerMessage.contains('failed to fetch');
}
