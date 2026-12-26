import 'dart:async';

import 'package:dose_mate/app.dart';
import 'package:dose_mate/core/config/env.dart';
import 'package:dose_mate/providers/auth_provider.dart';
import 'package:dose_mate/repositories/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  testWidgets('shows friendly setup screen when configuration is missing', (
    tester,
  ) async {
    const env = AppEnv(supabaseUrl: '', supabasePublishableKey: '');

    await tester.pumpWidget(const DoseMateApp(env: env));
    await tester.pumpAndSettle();

    expect(find.text('App configuration is missing'), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL is missing.'), findsOneWidget);
    expect(
      find.textContaining('SUPABASE_PUBLISHABLE_KEY is missing.'),
      findsOneWidget,
    );
  });

  testWidgets('redirects unauthenticated users to login screen', (
    tester,
  ) async {
    final authRepo = _MockAuthRepository();
    final stream = StreamController<AuthState>.broadcast();
    addTearDown(stream.close);
    when(() => authRepo.currentUser).thenReturn(null);
    when(() => authRepo.onAuthStateChange).thenAnswer((_) => stream.stream);

    final authProvider = AuthProvider(authRepo);
    addTearDown(authProvider.dispose);

    const env = AppEnv(
      supabaseUrl: 'https://example.supabase.co',
      supabasePublishableKey: 'sb_publishable_example_key',
    );

    await tester.pumpWidget(DoseMateApp(env: env, authProvider: authProvider));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to DoseMate'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
