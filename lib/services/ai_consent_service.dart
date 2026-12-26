import 'package:shared_preferences/shared_preferences.dart';

/// Persists explicit user consent before sending text or images to Google
/// Gemini via Supabase Edge Functions.
class AiConsentService {
  AiConsentService({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String _consentKey = 'ai_consent_accepted_v1';
  final SharedPreferencesAsync _prefs;

  Future<bool> hasConsented() async {
    return (await _prefs.getBool(_consentKey)) ?? false;
  }

  Future<void> setConsented(bool value) async {
    await _prefs.setBool(_consentKey, value);
  }
}
