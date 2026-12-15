import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/services/supabase_service.dart';

/// Exception khusus autentikasi berisi pesan ramah untuk ditampilkan ke pengguna.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak abstrak autentikasi agar mudah diuji dengan Fake Repository.
abstract class AuthRepository {
  Future<UserProfile?> getCurrentUserProfile();

  Future<UserProfile> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();
}

/// Implementasi nyata autentikasi menggunakan Supabase Auth + tabel `profiles`.
class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository();

  @override
  Future<UserProfile?> getCurrentUserProfile() async {
    if (!SupabaseService.isInitialized) {
      return null;
    }

    final client = SupabaseService.client;
    final user = client.auth.currentUser;
    if (user == null) {
      return null;
    }

    return _fetchProfileById(client, user.id);
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const AuthFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=...',
      );
    }

    final client = SupabaseService.client;
    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Login gagal. Periksa kembali email dan kata sandi.');
      }

      return await _fetchProfileById(client, user.id);
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      throw AuthFailure(_mapAuthError(e.message));
    } on PostgrestException {
      throw const AuthFailure(
        'Gagal membaca profil akun dari server. Coba beberapa saat lagi.',
      );
    } catch (_) {
      throw const AuthFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    if (!SupabaseService.isInitialized) {
      return;
    }
    await SupabaseService.client.auth.signOut();
  }

  Future<UserProfile> _fetchProfileById(
    SupabaseClient client,
    String userId,
  ) async {
    final data = await client
        .from('profiles')
        .select('id, nim, full_name, faculty_major, role, created_at')
        .eq('id', userId)
        .maybeSingle();

    if (data == null) {
      await client.auth.signOut();
      throw const AuthFailure(
        'Profil akun belum terdaftar di tabel profiles. Hubungi admin pos.',
      );
    }

    return UserProfile.fromJson(data);
  }

  String _mapAuthError(String rawMessage) {
    final lower = rawMessage.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email atau kata sandi tidak cocok.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email akun belum terverifikasi.';
    }
    if (lower.contains('network') || lower.contains('socket')) {
      return 'Koneksi internet bermasalah. Silakan coba lagi.';
    }
    return 'Gagal masuk: $rawMessage';
  }
}
