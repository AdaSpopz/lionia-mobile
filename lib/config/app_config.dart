/// App configuration for Lionia Mobile (Android - Production).
class AppConfig {
  static const String appVersion = '1.0.0';
  static const String githubRepo = 'AdaSpopz/lionia-mobile';
  static const String updateManifestUrl =
      'https://raw.githubusercontent.com/$githubRepo/main/updates/prod/version.json';

  // Passed securely at build time via --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static bool get isCloudConfigured =>
      supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty;
}
