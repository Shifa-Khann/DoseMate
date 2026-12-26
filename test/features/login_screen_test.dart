import 'dart:async';

import 'package:dose_mate/core/errors/app_failure.dart';
import 'package:dose_mate/core/theme/app_theme.dart';
import 'package:dose_mate/features/auth/login_screen.dart';
import 'package:dose_mate/providers/auth_provider.dart';
import 'package:dose_mate/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository authRepo;
  late StreamController<AuthState> authStream;

  setUp(() {
    authRepo = _MockAuthRepository();
    authStream = StreamController<AuthState>.broadcast();
    when(() => authRepo.currentUser).thenReturn(null);
    when(() => authRepo.onAuthStateChange).thenAnswer((_) => authStream.stream);
  });

  tearDown(() async {
    await authStream.close();
  });

  Widget buildSubject(AuthProvider provider) {
    return ChangeNotifierProvider<AuthProvider>.value(
      value: provider,
      child: MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    );
  }

  testWidgets('validates empty email and password fields', (tester) async {
    final provider = AuthProvider(authRepo);
    addTearDown(provider.dispose);

    await tester.pumpWidget(buildSubject(provider));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(find.text('Please enter your email address.'), findsOneWidget);
    expect(find.text('Please enter your password.'), findsOneWidget);
    verifyNever(
      () => authRepo.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  testWidgets('shows resend button when email is not confirmed', (
    tester,
  ) async {
    when(
      () => authRepo.signIn(email: 'user@example.com', password: 'password123'),
    ).thenThrow(
      const AppFailure(
        'Please confirm your email address before signing in.',
        code: 'email_not_confirmed',
      ),
    );
    when(() => authRepo.resendConfirmationEmail(email: 'user@example.com'))
        .thenAnswer((_) async {});

    final provider = AuthProvider(authRepo);
    addTearDown(provider.dispose);

    await tester.pumpWidget(buildSubject(provider));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email address'),
      'user@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'password123',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Resend confirmation email'), findsOneWidget);
    await tester.tap(find.text('Resend confirmation email'));
    await tester.pumpAndSettle();

    expect(
      find.text('Confirmation email sent. Please check your inbox.'),
      findsOneWidget,
    );
  });
}
