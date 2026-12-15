import 'package:flutter/foundation.dart';

import '../../../core/models/user_profile.dart';
import '../repositories/auth_repository.dart';

/// Provider pengelola state autentikasi, pendaftaran mahasiswa, dan peran (student / admin).
class AuthProvider extends ChangeNotifier {
  AuthProvider({required this.repository});

  final AuthRepository repository;

  static final RegExp _nimRegex = RegExp(r'^[0-9]{6,20}$');
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  UserProfile? _currentUser;
  bool _isInitializing = true;
  bool _isLoading = false;
  String? _errorMessage;
  String? _nimError;
  String? _emailError;

  UserProfile? get currentUser => _currentUser;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get nimError => _nimError;
  String? get emailError => _emailError;
  bool get isLoggedIn => _currentUser != null;

  /// Memulihkan sesi yang masih aktif saat aplikasi pertama kali dibuka.
  Future<void> restoreSession() async {
    _isInitializing = true;
    _clearAllErrors();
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
    _clearAllErrors();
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

  /// Proses pendaftaran mahasiswa baru (selalu `role = 'student'`, tanpa OTP).
  Future<bool> registerStudent({
    required String fullName,
    required String nim,
    required String facultyMajor,
    required String email,
    required String password,
  }) async {
    if (_isLoading) {
      return false;
    }

    final cleanName = fullName.trim();
    final cleanNim = nim.trim();
    final cleanFacultyMajor = facultyMajor.trim();
    final cleanEmail = email.trim();
    final cleanPassword = password.trim();

    _clearAllErrors();

    if (cleanName.length < 3) {
      _errorMessage = 'Nama lengkap minimal 3 karakter.';
      notifyListeners();
      return false;
    }
    if (!_nimRegex.hasMatch(cleanNim)) {
      _nimError = 'NIM harus berupa angka 6–20 digit.';
      notifyListeners();
      return false;
    }
    if (cleanFacultyMajor.length < 2) {
      _errorMessage = 'Pilih fakultas dan program studi terlebih dahulu.';
      notifyListeners();
      return false;
    }
    if (!_emailRegex.hasMatch(cleanEmail)) {
      _emailError = 'Masukkan alamat email yang valid.';
      notifyListeners();
      return false;
    }
    if (cleanPassword.length < 6) {
      _errorMessage = 'Kata sandi minimal 6 karakter.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final profile = await repository.signUpStudent(
        fullName: cleanName,
        nim: cleanNim,
        facultyMajor: cleanFacultyMajor,
        email: cleanEmail,
        password: password,
      );
      _currentUser = profile;
      return true;
    } on AuthFailure catch (e) {
      if (e.field == 'nim') {
        _nimError = e.message;
      } else if (e.field == 'email') {
        _emailError = e.message;
      } else {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat mendaftar. Silakan coba lagi.';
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
    _clearAllErrors();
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
    if (_errorMessage == null && _nimError == null && _emailError == null) {
      return;
    }
    _clearAllErrors();
    notifyListeners();
  }

  void clearNimError() {
    if (_nimError == null) {
      return;
    }
    _nimError = null;
    notifyListeners();
  }

  void clearEmailError() {
    if (_emailError == null) {
      return;
    }
    _emailError = null;
    notifyListeners();
  }

  void _clearAllErrors() {
    _errorMessage = null;
    _nimError = null;
    _emailError = null;
  }
}
