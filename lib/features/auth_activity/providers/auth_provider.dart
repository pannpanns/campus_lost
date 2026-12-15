import 'package:flutter/foundation.dart';

import '../../../core/models/user_profile.dart';
import '../repositories/auth_repository.dart';

/// Provider pengelola state autentikasi dan peran pengguna (student / admin).
class AuthProvider extends ChangeNotifier {
  AuthProvider({required this.repository});

  final AuthRepository repository;

  UserProfile? _currentUser;
  bool _isInitializing = true;
  bool _isLoading = false;
  String? _errorMessage;

  UserProfile? get currentUser => _currentUser;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _currentUser != null;

  /// Memulihkan sesi yang masih aktif saat aplikasi pertama kali dibuka.
  Future<void> restoreSession() async {
    _isInitializing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await repository.getCurrentUserProfile();
    } on AuthFailure catch (e) {
      _currentUser = null;
      _errorMessage = e.message;
    } catch (_) {
      _currentUser = null;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  /// Proses login melalui repository lalu menyimpan profil & peran pengguna.
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    if (_isLoading) {
      return false;
    }

    final cleanEmail = email.trim();
    final cleanPassword = password.trim();

    if (cleanEmail.isEmpty || cleanPassword.isEmpty) {
      _errorMessage = 'Email dan kata sandi wajib diisi.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final profile = await repository.signIn(
        email: cleanEmail,
        password: password,
      );
      _currentUser = profile;
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat masuk. Silakan coba lagi.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Keluar dari akun dan kembali ke Layar 01 (Masuk).
  Future<void> logout() async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await repository.signOut();
      _currentUser = null;
    } catch (_) {
      _errorMessage = 'Gagal keluar dari akun. Coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) {
      return;
    }
    _errorMessage = null;
    notifyListeners();
  }
}
