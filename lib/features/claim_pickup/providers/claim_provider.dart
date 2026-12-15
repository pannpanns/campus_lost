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

  bool get isLoadingForm => _isLoadingForm;
  String? get formLoadError => _formLoadError;
  List<ReportModel> get myOpenLostReports =>
      List<ReportModel>.unmodifiable(_myOpenLostReports);
  ClaimModel? get existingClaim => _existingClaim;
  bool get hasExistingClaim => _existingClaim != null;

  bool get isSubmitting => _isSubmitting;
  String? get submitError => _submitError;
  ClaimModel? get submittedClaim => _submittedClaim;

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
