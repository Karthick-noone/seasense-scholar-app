class AppConfig {
  static Future<void> load() async {
    // No-op: the app now uses the default API values directly.
    // This avoids startup crashes from dotenv loading in packaged builds.
  }

  static String get apiBaseUrl => 'http://scholarapi.seasense.in/api';

  static String get apiRootUrl => 'http://scholarapi.seasense.in';
}
