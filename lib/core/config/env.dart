/// Reads public build-time configuration passed with
/// `--dart-define-from-file=env.json`.
///
/// Only the Supabase project URL and publishable key belong here. Secret keys
/// (such as the Gemini API key) must live exclusively in Edge Function secrets.
class AppEnv {
  const AppEnv({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
  });

  factory AppEnv.fromEnvironment() {
    return const AppEnv(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
    );
  }

  final String supabaseUrl;
  final String supabasePublishableKey;

  bool get isValid => validationErrors.isEmpty;

  List<String> get validationErrors {
    final errors = <String>[];
    final trimmedUrl = supabaseUrl.trim();
    final trimmedKey = supabasePublishableKey.trim();

    if (trimmedUrl.isEmpty) {
      errors.add('SUPABASE_URL is missing.');
    } else if (trimmedUrl.contains('YOUR_PROJECT_REF')) {
      errors.add('SUPABASE_URL still has the placeholder value.');
    } else {
      final uri = Uri.tryParse(trimmedUrl);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        errors.add('SUPABASE_URL must be a valid https:// address.');
      }
    }

    if (trimmedKey.isEmpty) {
      errors.add('SUPABASE_PUBLISHABLE_KEY is missing.');
    } else if (trimmedKey.contains('YOUR_KEY_HERE')) {
      errors.add('SUPABASE_PUBLISHABLE_KEY still has the placeholder value.');
    }

    return errors;
  }
}
