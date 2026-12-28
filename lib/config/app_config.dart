/// App configuration for Lionia Mobile (Android - Production & Homolog).
class AppConfig {
  static const String appVersion = '1.1.7';
  static const String githubRepo = 'AdaSpopz/lionia-mobile';

  // Build environment: 'prod' (default) or 'homolog' via --dart-define=LIONIA_ENV=homolog
  static const String appEnv = String.fromEnvironment('LIONIA_ENV', defaultValue: 'prod');

  static bool get isHomolog => appEnv.trim().toLowerCase() == 'homolog';
  static String get envName => isHomolog ? 'homolog' : 'prod';

  static String get updateManifestUrl => isHomolog
      ? 'https://raw.githubusercontent.com/$githubRepo/main/updates/homolog/version.json'
      : 'https://github.com/$githubRepo/releases/latest/download/version.json';

  // Passed securely at build time via --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static bool get isCloudConfigured =>
      supabaseUrl.startsWith('https://') && supabaseAnonKey.isNotEmpty;
}
