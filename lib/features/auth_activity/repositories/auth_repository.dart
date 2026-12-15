import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/services/supabase_service.dart';

/// Exception khusus autentikasi berisi pesan ramah untuk ditampilkan ke pengguna.
/// Jika [field] bernilai `'nim'` atau `'email'`, error ditampilkan tepat di bawah
/// bidang input terkait sesuai panduan desain Orbit 02.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.field});

  final String message;
  final String? field; // 'nim' | 'email' | null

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

  Future<UserProfile> signUpStudent({
    required String fullName,
    required String nim,
    required String facultyMajor,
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
        throw const AuthFailure(
          'Login gagal. Periksa kembali email dan kata sandi.',
        );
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
  Future<UserProfile> signUpStudent({
    required String fullName,
    required String nim,
    required String facultyMajor,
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
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
      );

      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Pendaftaran gagal. Silakan coba lagi.');
      }

      final inserted = await client
          .from('profiles')
          .insert(<String, dynamic>{
            'id': user.id,
            'nim': nim.trim(),
            'full_name': fullName.trim(),
            'faculty_major': facultyMajor.trim(),
            'role': 'student',
          })
          .select('id, nim, full_name, faculty_major, role, created_at')
          .single();

      return UserProfile.fromJson(inserted);
    } on AuthFailure {
      rethrow;
    } on AuthException catch (e) {
      final lower = e.message.toLowerCase();
      if (lower.contains('already registered') ||
          lower.contains('already exists')) {
        throw const AuthFailure(
          'Email ini sudah terdaftar. Silakan masuk dengan akun Anda.',
          field: 'email',
        );
      }
      throw AuthFailure(_mapAuthError(e.message));
    } on PostgrestException catch (e) {
      if (e.code == '23505' || e.message.toLowerCase().contains('nim')) {
        // Lepas sesi auth bila insert profil gagal karena NIM duplikat.
        await client.auth.signOut();
        throw const AuthFailure(
          'NIM ini sudah terdaftar pada akun lain.',
          field: 'nim',
        );
      }
      await client.auth.signOut();
      throw const AuthFailure(
        'Gagal menyimpan identitas mahasiswa. Silakan coba lagi.',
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
    return 'Gagal memproses autentikasi: $rawMessage';
  }
}
