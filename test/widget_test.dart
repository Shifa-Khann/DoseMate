import 'package:dose_mate/app.dart';
import 'package:dose_mate/core/config/env.dart';
import 'package:flutter_test/flutter_test.dart';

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

  testWidgets('shows Phase 0 ready screen when configuration is valid', (
    tester,
  ) async {
    const env = AppEnv(
      supabaseUrl: 'https://example.supabase.co',
      supabasePublishableKey: 'sb_publishable_example_key',
    );

    await tester.pumpWidget(const DoseMateApp(env: env));
    await tester.pumpAndSettle();

    expect(find.text('DoseMate is configured'), findsOneWidget);
    expect(find.text('Foundation ready'), findsOneWidget);
  });
}
