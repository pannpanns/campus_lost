import 'package:flutter/foundation.dart';

import '../repositories/review_claims_repository.dart';

/// Provider state untuk Layar 14 — Pemeriksaan Klaim (Admin).
class ReviewClaimsProvider extends ChangeNotifier {
  ReviewClaimsProvider({required this.repository});

  final ReviewClaimsRepository repository;

  bool _isLoading = false;
  String? _errorMessage;
  List<ReviewClaimItem> _queue = <ReviewClaimItem>[];
  String? _selectedClaimId;

  bool _isSubmitting = false;
  String? _actionMessage;
  String? _actionError;
  String? _lastApprovedPickupCode;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ReviewClaimItem> get queue => List<ReviewClaimItem>.unmodifiable(_queue);
  bool get isSubmitting => _isSubmitting;
  String? get actionMessage => _actionMessage;
  String? get actionError => _actionError;
  String? get lastApprovedPickupCode => _lastApprovedPickupCode;

  ReviewClaimItem? get selectedClaim {
    if (_queue.isEmpty) {
      return null;
    }
    if (_selectedClaimId != null) {
      for (final item in _queue) {
        if (item.claim.id == _selectedClaimId) {
          return item;
        }
      }
    }
    return _queue.first;
  }

  /// Menghitung jumlah klaim lain yang bersaing pada barang temuan yang sama.
  int competingClaimsCountFor(ReviewClaimItem target) {
    return _queue
        .where(
          (item) =>
              item.claim.foundReportId == target.claim.foundReportId &&
              item.claim.id != target.claim.id,
        )
        .length;
  }

  String? validateRequiredNote(
    String? value, {
    String emptyMessage = 'Catatan wajib diisi.',
    String shortMessage = 'Tuliskan keterangan minimal 3 karakter.',
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return emptyMessage;
    }
    if (trimmed.length < 3) {
      return shortMessage;
    }
    return null;
  }

  Future<void> loadQueue() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await repository.fetchReviewQueue();
      _queue = fetched;
      if (_queue.isEmpty) {
        _selectedClaimId = null;
      } else if (_selectedClaimId == null ||
          !_queue.any((item) => item.claim.id == _selectedClaimId)) {
        _selectedClaimId = _queue.first.claim.id;
      }
    } on ReviewClaimsFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memuat antrean klaim. Silakan coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectClaim(String claimId) {
    if (_selectedClaimId != claimId) {
      _selectedClaimId = claimId;
      _actionError = null;
      notifyListeners();
    }
  }

  /// Menyetujui 1 klaim secara eksklusif lewat RPC `approve_claim_exclusively`.
  Future<String?> approveClaim({
    required ReviewClaimItem item,
    String? adminNote,
  }) async {
    _isSubmitting = true;
    _actionError = null;
    _actionMessage = null;
    _lastApprovedPickupCode = null;
    notifyListeners();

    try {
      final pickupCode = await repository.approveClaimExclusively(
        claimId: item.claim.id,
        adminNote: adminNote?.trim().isEmpty == true ? null : adminNote?.trim(),
      );
      _lastApprovedPickupCode = pickupCode;
      _actionMessage =
          'Klaim ${item.claimantName} disetujui (kode $pickupCode). '
          'Klaim lain pada barang ini otomatis ditolak.';
      await _reloadQueueSilently();
      return pickupCode;
    } on ReviewClaimsFailure catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError = 'Gagal menyetujui klaim. Silakan coba lagi.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Meminta bukti tambahan maksimal 1 kali per klaim lewat RPC `request_more_claim_proof`.
  Future<bool> requestMoreProof({
    required ReviewClaimItem item,
    required String adminNote,
  }) async {
    if (!item.canRequestMoreProof) {
      _actionError = item.claim.needsMoreProof
          ? 'Permintaan bukti tambahan sudah dikirim dan sedang menunggu balasan pengaju.'
          : 'Permintaan bukti tambahan hanya diperbolehkan maksimal 1 kali per klaim.';
      notifyListeners();
      return false;
    }

    final noteError = validateRequiredNote(
      adminNote,
      emptyMessage: 'Isi catatan petugas mengenai bukti tambahan yang diminta.',
      shortMessage: 'Catatan permintaan bukti minimal 3 karakter.',
    );
    if (noteError != null) {
      _actionError = noteError;
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionError = null;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.requestMoreProof(
        claimId: item.claim.id,
        adminNote: adminNote.trim(),
      );
      _actionMessage =
          'Permintaan bukti tambahan dikirim kepada ${item.claimantName}.';
      await _reloadQueueSilently();
      return true;
    } on ReviewClaimsFailure catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Gagal meminta bukti tambahan. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Menolak klaim dengan alasan wajib (min. 3 karakter).
  Future<bool> rejectClaim({
    required ReviewClaimItem item,
    required String reason,
  }) async {
    final reasonError = validateRequiredNote(
      reason,
      emptyMessage: 'Alasan penolakan wajib diisi.',
      shortMessage: 'Tuliskan alasan penolakan minimal 3 karakter.',
    );
    if (reasonError != null) {
      _actionError = reasonError;
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionError = null;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.rejectClaim(
        claimId: item.claim.id,
        reason: reason.trim(),
      );
      _actionMessage = 'Klaim ${item.claimantName} ditolak dengan alasan tercatat.';
      await _reloadQueueSilently();
      return true;
    } on ReviewClaimsFailure catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Gagal menolak klaim. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void clearActionFeedback() {
    _actionMessage = null;
    _actionError = null;
    notifyListeners();
  }

  Future<void> _reloadQueueSilently() async {
    try {
      final fetched = await repository.fetchReviewQueue();
      _queue = fetched;
      if (_queue.isEmpty) {
        _selectedClaimId = null;
      } else if (!_queue.any((item) => item.claim.id == _selectedClaimId)) {
        _selectedClaimId = _queue.first.claim.id;
      }
    } catch (_) {
      // Biarkan daftar terakhir jika muat ulang otomatis gagal; admin dapat refresh manual.
    }
  }
}
