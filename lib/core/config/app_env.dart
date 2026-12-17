/// Konfigurasi environment aplikasi yang disuntikkan melalui `--dart-define`.
class AppEnv {
  const AppEnv._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const String storageBucket = String.fromEnvironment(
    'SUPABASE_BUCKET',
    defaultValue: 'memorix-photos',
  );

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
