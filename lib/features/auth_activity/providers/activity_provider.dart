import 'package:flutter/foundation.dart';

import '../repositories/activity_repository.dart';

/// Provider pengelola state Layar 03 (Aktivitas Saya: Laporan, Klaim, Draf lokal, & Notifikasi in-app).
class ActivityProvider extends ChangeNotifier {
  ActivityProvider({required this.repository});

  final ActivityRepository repository;

  List<ActivityReportItem> _reports = <ActivityReportItem>[];
  List<ActivityClaimItem> _claims = <ActivityClaimItem>[];
  int _localDraftCount = 0;
  int _selectedTabIndex = 1; // 0 = Laporan saya, 1 = Klaim saya (sesuai 03.png)
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _actionMessage;

  List<ActivityReportItem> get reports => _reports;
  List<ActivityClaimItem> get claims => _claims;
  int get localDraftCount => _localDraftCount;
  int get selectedTabIndex => _selectedTabIndex;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get actionMessage => _actionMessage;

  /// Sorotan notifikasi dalam aplikasi untuk klaim yang perlu tindakan cepat mahasiswa.
  ActivityClaimItem? get highlightedClaim {
    for (final item in _claims) {
      if (item.claim.needsMoreProof) {
        return item;
      }
    }
    for (final item in _claims) {
      if (item.claim.isApproved) {
        return item;
      }
    }
    return null;
  }

  /// Riwayat klaim di luar kartu sorotan utama (agar tidak tampil ganda).
  List<ActivityClaimItem> get historyClaims {
    final highlightId = highlightedClaim?.claim.id;
    return _claims.where((item) => item.claim.id != highlightId).toList();
  }

  void setTab(int index) {
    if (index == _selectedTabIndex) {
      return;
    }
    _selectedTabIndex = index;
    notifyListeners();
  }

  Future<void> loadActivities(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repository.fetchMyReports(userId),
        repository.fetchMyClaims(userId),
        repository.countMyLocalDrafts(userId),
      ]);

      _reports = results[0] as List<ActivityReportItem>;
      _claims = results[1] as List<ActivityClaimItem>;
      _localDraftCount = results[2] as int;
    } on ActivityFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memuat aktivitas. Silakan coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> editReport({
    required String userId,
    required ActivityReportItem item,
    required String title,
    required String publicDescription,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final cleanTitle = title.trim();
    final cleanDesc = publicDescription.trim();

    if (!item.canModify) {
      _actionMessage =
          'Laporan terkunci karena sudah diterima pos atau dipakai untuk klaim.';
      notifyListeners();
      return false;
    }
    if (cleanTitle.length < 3) {
      _actionMessage = 'Nama barang minimal 3 karakter.';
      notifyListeners();
      return false;
    }
    if (cleanDesc.length < 5) {
      _actionMessage = 'Deskripsi minimal 5 karakter.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.updateReport(
        reportId: item.report.id,
        title: cleanTitle,
        publicDescription: cleanDesc,
      );
      await loadActivities(userId);
      _actionMessage = 'Laporan berhasil diperbarui.';
      return true;
    } on ActivityFailure catch (e) {
      _actionMessage = e.message;
      return false;
    } catch (_) {
      _actionMessage = 'Gagal memperbarui laporan.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> deleteReport({
    required String userId,
    required ActivityReportItem item,
  }) async {
    if (_isSubmitting) {
      return false;
    }
    if (!item.canModify) {
      _actionMessage =
          'Laporan terkunci karena sudah diterima pos atau dipakai untuk klaim.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.deleteReport(item.report.id);
      await loadActivities(userId);
      _actionMessage = 'Laporan berhasil dihapus.';
      return true;
    } on ActivityFailure catch (e) {
      _actionMessage = e.message;
      return false;
    } catch (_) {
      _actionMessage = 'Gagal menghapus laporan.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void clearActionMessage() {
    _actionMessage = null;
  }
}
