/// Konfigurasi environment aplikasi yang dibaca melalui `--dart-define`.
/// Dilarang menuliskan kredensial Supabase secara hardcode di dalam file ini.
class AppEnv {
  const AppEnv._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  static bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;
}
