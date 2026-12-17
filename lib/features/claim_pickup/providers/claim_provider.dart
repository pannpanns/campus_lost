import 'package:flutter/foundation.dart';

import '../../../core/models/claim_model.dart';
import '../../../core/models/report_model.dart';
import '../repositories/claim_repository.dart';

/// Provider state untuk alur pengajuan klaim mahasiswa (T10 — Layar 10).
class ClaimProvider extends ChangeNotifier {
  ClaimProvider({required this.repository});

  final ClaimRepository repository;

  bool _isLoadingForm = false;
  String? _formLoadError;
  List<ReportModel> _myOpenLostReports = <ReportModel>[];
  ClaimModel? _existingClaim;

  bool _isSubmitting = false;
  String? _submitError;
  ClaimModel? _submittedClaim;

  // State T11 — Detail & Tindak Lanjut Klaim
  bool _isLoadingDetail = false;
  String? _detailError;
  ClaimDetailData? _selectedClaimDetail;
  bool _isSubmittingAdditionalProof = false;
  String? _additionalProofError;
  bool _additionalProofSubmitted = false;

  // State T12 — Pengambilan Saya
  bool _isLoadingPickup = false;
  String? _pickupError;
  PickupInfoData? _selectedPickupInfo;

  bool get isLoadingForm => _isLoadingForm;
  String? get formLoadError => _formLoadError;
  List<ReportModel> get myOpenLostReports =>
      List<ReportModel>.unmodifiable(_myOpenLostReports);
  ClaimModel? get existingClaim => _existingClaim;
  bool get hasExistingClaim => _existingClaim != null;

  bool get isSubmitting => _isSubmitting;
  String? get submitError => _submitError;
  ClaimModel? get submittedClaim => _submittedClaim;

  bool get isLoadingDetail => _isLoadingDetail;
  String? get detailError => _detailError;
  ClaimDetailData? get selectedClaimDetail => _selectedClaimDetail;
  bool get isSubmittingAdditionalProof => _isSubmittingAdditionalProof;
  String? get additionalProofError => _additionalProofError;
  bool get additionalProofSubmitted => _additionalProofSubmitted;

  bool get isLoadingPickup => _isLoadingPickup;
  String? get pickupError => _pickupError;
  PickupInfoData? get selectedPickupInfo => _selectedPickupInfo;

  /// Validasi input ciri khusus barang (wajib `.trim()`, menolak kosong/spasi & < 3 karakter).
  String? validateClaimedClue(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Ciri khusus barang wajib diisi.';
    }
    if (trimmed.length < 3) {
      return 'Tuliskan ciri khusus minimal 3 karakter.';
    }
    return null;
  }

  /// Memuat prasyarat Layar 10: mengecek klaim ganda & daftar laporan kehilangan `open` milik pengaju.
  Future<void> prepareClaimForm({
    required String foundReportId,
    required String claimantId,
  }) async {
    _isLoadingForm = true;
    _formLoadError = null;
    _submitError = null;
    _submittedClaim = null;
    _existingClaim = null;
    _myOpenLostReports = <ReportModel>[];
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repository.fetchExistingClaimForItem(
          foundReportId: foundReportId,
          claimantId: claimantId,
        ),
        repository.fetchMyOpenLostReports(claimantId),
      ]);

      _existingClaim = results[0] as ClaimModel?;
      final openLost = results[1] as List<ReportModel>;
      // Pastikan hanya menawarkan laporan kehilangan `lost` berstatus `open` milik pengaju sendiri.
      _myOpenLostReports = openLost
          .where(
            (report) =>
                report.userId == claimantId &&
                report.isLost &&
                report.status == 'open',
          )
          .toList();
    } on ClaimFailure catch (e) {
      _formLoadError = e.message;
    } catch (_) {
      _formLoadError = 'Gagal menyiapkan formulir klaim. Silakan coba lagi.';
    } finally {
      _isLoadingForm = false;
      notifyListeners();
    }
  }

  /// Mengirim klaim baru setelah memvalidasi ciri khusus, kepemilikan barang, dan anti klaim ganda.
  Future<ClaimModel?> submitClaim({
    required ReportModel foundItem,
    required String claimantId,
    required String claimedClue,
    String? lostReportId,
    String? localPhotoPath,
  }) async {
    final clueError = validateClaimedClue(claimedClue);
    if (clueError != null) {
      _submitError = clueError;
      notifyListeners();
      return null;
    }

    if (foundItem.userId == claimantId) {
      _submitError =
          'Kamu tidak dapat mengajukan klaim pada laporan temuanmu sendiri.';
      notifyListeners();
      return null;
    }

    if (!foundItem.isPublished) {
      _submitError =
          'Barang ini sudah tidak berstatus tayang di katalog dan tidak dapat diklaim.';
      notifyListeners();
      return null;
    }

    if (_existingClaim != null) {
      _submitError =
          'Kamu sudah pernah mengajukan klaim untuk barang ini. '
          'Setiap barang hanya dapat diklaim satu kali.';
      notifyListeners();
      return null;
    }

    String? validatedLostId;
    final trimmedLostId = lostReportId?.trim();
    if (trimmedLostId != null && trimmedLostId.isNotEmpty) {
      final existsInOpen =
          _myOpenLostReports.any((report) => report.id == trimmedLostId);
      if (!existsInOpen) {
        _submitError =
            'Laporan kehilangan yang dipilih sudah tidak aktif. Pilih laporan lain atau kosongkan.';
        notifyListeners();
        return null;
      }
      validatedLostId = trimmedLostId;
    }

    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      final created = await repository.submitClaim(
        SubmitClaimInput(
          foundReportId: foundItem.id,
          claimantId: claimantId.trim(),
          claimedClue: claimedClue.trim(),
          lostReportId: validatedLostId,
          localPhotoPath: localPhotoPath?.trim().isEmpty == true
              ? null
              : localPhotoPath?.trim(),
        ),
      );

      _submittedClaim = created;
      _existingClaim = created;
      return created;
    } on ClaimFailure catch (e) {
      _submitError = e.message;
      return null;
    } catch (_) {
      _submitError = 'Gagal mengirim klaim. Silakan coba lagi.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void clearSubmitError() {
    if (_submitError != null) {
      _submitError = null;
      notifyListeners();
    }
  }

  /// Validasi input catatan tambahan pada Layar 11 (`.trim()`).
  /// Catatan opsional bila pengguna melampirkan foto, namun wajib jika tanpa foto.
  String? validateAdditionalNote(String? value, {required bool hasPhoto}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      if (hasPhoto) {
        return null;
      }
      return 'Isi catatan tambahan atau lampirkan foto bukti susulan.';
    }
    if (trimmed.length < 3) {
      return 'Tuliskan catatan tambahan minimal 3 karakter.';
    }
    return null;
  }

  /// Memuat detail satu klaim untuk Layar 11 (Detail & Tindak Lanjut Klaim).
  Future<void> loadClaimDetail(
    String claimId, {
    ClaimDetailData? initialDetail,
  }) async {
    _isLoadingDetail = true;
    _detailError = null;
    _additionalProofError = null;
    _additionalProofSubmitted = false;
    _selectedClaimDetail = initialDetail;
    notifyListeners();

    try {
      final fetched = await repository.fetchClaimDetail(claimId);
      _selectedClaimDetail = fetched;
    } on ClaimFailure catch (e) {
      _detailError = e.message;
    } catch (_) {
      _detailError = 'Gagal memuat detail klaim. Silakan coba lagi.';
    } finally {
      _isLoadingDetail = false;
      notifyListeners();
    }
  }

  /// Mengirim bukti tambahan maksimal 1x lewat RPC `submit_additional_claim_proof`
  /// tanpa mengubah bukti awal, lalu status klaim kembali `pending`.
  Future<ClaimDetailData?> submitAdditionalProof({
    required String claimantId,
    String? additionalNote,
    String? localPhotoPath,
  }) async {
    final current = _selectedClaimDetail;
    if (current == null) {
      _additionalProofError = 'Data klaim belum tersedia.';
      notifyListeners();
      return null;
    }

    if (!current.claim.canSubmitAdditionalProof) {
      _additionalProofError =
          'Bukti tambahan hanya dapat dikirim 1 kali saat status klaim Perlu Bukti.';
      notifyListeners();
      return null;
    }

    final trimmedPhoto = localPhotoPath?.trim() ?? '';
    final hasPhoto = trimmedPhoto.isNotEmpty;
    final noteError = validateAdditionalNote(additionalNote, hasPhoto: hasPhoto);
    if (noteError != null) {
      _additionalProofError = noteError;
      notifyListeners();
      return null;
    }

    final trimmedNote = additionalNote?.trim() ?? '';

    _isSubmittingAdditionalProof = true;
    _additionalProofError = null;
    notifyListeners();

    try {
      final updated = await repository.submitAdditionalProof(
        AdditionalProofInput(
          claimId: current.claim.id,
          claimantId: claimantId.trim(),
          additionalNote: trimmedNote.isEmpty ? null : trimmedNote,
          localPhotoPath: hasPhoto ? trimmedPhoto : null,
        ),
      );
      _selectedClaimDetail = updated;
      _additionalProofSubmitted = true;
      return updated;
    } on ClaimFailure catch (e) {
      _additionalProofError = e.message;
      return null;
    } catch (_) {
      _additionalProofError =
          'Gagal mengirim bukti tambahan. Silakan coba lagi.';
      return null;
    } finally {
      _isSubmittingAdditionalProof = false;
      notifyListeners();
    }
  }

  void clearAdditionalProofError() {
    if (_additionalProofError != null) {
      _additionalProofError = null;
      notifyListeners();
    }
  }

  /// Memuat informasi pengambilan & bukti serah terima untuk Layar 12 (Pengambilan Saya).
  Future<void> loadPickupInfo(
    String claimId, {
    PickupInfoData? initialPickup,
  }) async {
    _isLoadingPickup = true;
    _pickupError = null;
    _selectedPickupInfo = initialPickup;
    notifyListeners();

    try {
      final fetched = await repository.fetchPickupInfo(claimId);
      _selectedPickupInfo = fetched;
    } on ClaimFailure catch (e) {
      _pickupError = e.message;
    } catch (_) {
      _pickupError = 'Gagal memuat informasi pengambilan. Silakan coba lagi.';
    } finally {
      _isLoadingPickup = false;
      notifyListeners();
    }
  }

  void resetFormState() {
    _isLoadingForm = false;
    _formLoadError = null;
    _submitError = null;
    _submittedClaim = null;
    _existingClaim = null;
    _myOpenLostReports = <ReportModel>[];
    notifyListeners();
  }
}
