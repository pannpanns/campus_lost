import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_env.dart';

/// Mengelola inisialisasi tunggal SupabaseClient tanpa hardcode kredensial.
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static Future<void> initializeIfConfigured() async {
    if (_initialized || !AppEnv.isConfigured) {
      return;
    }

    await Supabase.initialize(
      url: AppEnv.supabaseUrl,
      publishableKey: AppEnv.supabaseAnonKey,
    );
    _initialized = true;
  }

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Supabase belum dikonfigurasi. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=...',
      );
    }
    return Supabase.instance.client;
  }
}
