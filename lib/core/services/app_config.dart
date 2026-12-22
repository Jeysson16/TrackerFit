import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  static const String _envFile = '.env';
  static bool _loaded = false;
  static Map<String, String> _values = <String, String>{};

  static Future<void> load() async {
    if (_loaded) return;

    try {
      await dotenv.load(fileName: _envFile);
      _values = Map<String, String>.from(dotenv.env);
    } catch (error) {
      debugPrint('No se pudo cargar $_envFile: $error');
      _values = <String, String>{};
    } finally {
      _loaded = true;
    }
  }

  static String _read(String key, {String fallback = ''}) {
    final value = _values[key]?.trim();
    if (value == null || value.isEmpty) {
      return fallback;
    }
    return value;
  }

  static String get geminiApiKey => _read('GEMINI_API_KEY');

  static String get geminiModel =>
      _read('GEMINI_MODEL', fallback: 'gemini-3.1-flash-lite');

  static String get foodDataCentralApiKey =>
      _read('USDA_FDC_API_KEY', fallback: 'DEMO_KEY');

  static String get exercisesApiUrl =>
      _read('EXERCISES_API_URL').replaceAll(RegExp(r'/$'), '');

  static bool get hasGeminiApiKey => geminiApiKey.isNotEmpty;

  static String get seedEmail =>
      _read('SEED_EMAIL', fallback: 'jeysson_s.r@hotmail.com');

  static String get seedPassword =>
      _read('SEED_PASSWORD', fallback: 'jeysson12345');

  static String get seedDisplayName =>
      _read('SEED_DISPLAY_NAME', fallback: 'Jeysson');

  static String get preferredLanguage =>
      _read('PREFERRED_LANGUAGE', fallback: 'es');

  static String get userRole => _read('SEED_USER_ROLE', fallback: 'owner');
}
