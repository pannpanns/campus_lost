import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/models/local_draft_model.dart';
import '../../../core/services/media_service.dart';
import '../repositories/draft_repository.dart';
import '../repositories/report_repository.dart';

/// Hasil pengecekan sebelum mengirim ulang draf di Layar 06.
enum DraftResendOutcome {
  sent,
  requiresFoundPhotoReplacement,
  confirmLostWithoutPhoto,
  failed,
}

/// Provider pengelola state Draf Lokal SQLite per `user_id` (Layar 06).
class DraftProvider extends ChangeNotifier {
  DraftProvider({
    required this.repository,
    MediaService? mediaService,
  }) : _mediaService = mediaService ?? MediaService();

  final DraftRepository repository;
  final MediaService _mediaService;

  List<LocalDraftModel> _drafts = <LocalDraftModel>[];
  bool _isLoading = false;
  bool _isResending = false;
  bool _isUpdatingPhoto = false;
  String? _activeDraftId;
  String? _errorMessage;
  String? _actionErrorMessage;
  String? _successMessage;

  List<LocalDraftModel> get drafts => _drafts;
  bool get isLoading => _isLoading;
  bool get isResending => _isResending;
  bool get isUpdatingPhoto => _isUpdatingPhoto;
  String? get activeDraftId => _activeDraftId;
  String? get errorMessage => _errorMessage;
  String? get actionErrorMessage => _actionErrorMessage;
  String? get successMessage => _successMessage;

  bool hasValidLocalPhoto(LocalDraftModel draft) {
    return repository.localFileExists(draft.localPhotoPath);
  }

  /// Apakah kartu draf perlu menandai "Foto tidak tersedia".
  bool isPhotoMissingNotice(LocalDraftModel draft) {
    final hasRecordedPath =
        draft.localPhotoPath != null && draft.localPhotoPath!.trim().isNotEmpty;
    if (draft.isFound) {
      return !hasValidLocalPhoto(draft);
    }
    return hasRecordedPath && !hasValidLocalPhoto(draft);
  }

  Future<void> loadDrafts(String userId) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) {
      _drafts = <LocalDraftModel>[];
      _errorMessage = 'Sesi akun tidak tersedia.';
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final loaded = await repository.fetchDrafts(cleanUserId);
      // Pastikan hanya draf milik user aktif yang ditampilkan.
      _drafts = loaded.where((d) => d.userId == cleanUserId).toList();
    } on ReportFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memuat draf lokal. Silakan coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteDraft({
    required String clientDraftId,
    required String userId,
  }) async {
    if (_isResending) {
      return false;
    }

    _actionErrorMessage = null;
    _successMessage = null;

    try {
      await repository.deleteDraft(
        clientDraftId: clientDraftId,
        userId: userId,
      );
      _drafts = _drafts
          .where((d) => d.clientDraftId != clientDraftId)
          .toList();
      _successMessage = 'Draf lokal berhasil dihapus.';
      notifyListeners();
      return true;
    } on ReportFailure catch (e) {
      _actionErrorMessage = e.message;
      notifyListeners();
      return false;
    } catch (_) {
      _actionErrorMessage = 'Gagal menghapus draf lokal.';
      notifyListeners();
      return false;
    }
  }

  /// Mengganti foto lokal yang terhapus pada draf (Layar 32) tanpa menghapus isian form.
  Future<LocalDraftModel?> replacePhotoFromSource({
    required LocalDraftModel draft,
    required ImageSource source,
  }) async {
    if (_isUpdatingPhoto || _isResending) {
      return null;
    }

    _isUpdatingPhoto = true;
    _actionErrorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      final file = await _mediaService.pickAndPersistPhoto(source);
      if (file == null) {
        return null;
      }

      final updated = await repository.replaceDraftPhoto(
        clientDraftId: draft.clientDraftId,
        userId: draft.userId,
        newLocalPhotoPath: file.path,
      );

      _drafts = _drafts
          .map((d) => d.clientDraftId == updated.clientDraftId ? updated : d)
          .toList();
      _successMessage = 'Foto draf berhasil diperbarui.';
      return updated;
    } on ReportFailure catch (e) {
      _actionErrorMessage = e.message;
      return null;
    } catch (_) {
      _actionErrorMessage =
          'Tidak dapat mengakses kamera atau galeri. Periksa izin aplikasi.';
      return null;
    } finally {
      _isUpdatingPhoto = false;
      notifyListeners();
    }
  }

  /// Mengirim ulang draf ke Supabase:
  /// - `found` tanpa foto lokal valid -> tahan pengiriman (`requiresFoundPhotoReplacement`)
  /// - `lost` dengan path foto yang terhapus -> tawarkan lanjut tanpa foto (`confirmLostWithoutPhoto`)
  /// - Berhasil -> hapus dari daftar tertunda (status `sent`) tanpa duplikasi.
  Future<DraftResendOutcome> resendDraft(
    LocalDraftModel draft, {
    bool allowLostWithoutMissingPhoto = false,
  }) async {
    if (_isResending) {
      return DraftResendOutcome.failed;
    }

    _actionErrorMessage = null;
    _successMessage = null;

    final hasRecordedPath =
        draft.localPhotoPath != null && draft.localPhotoPath!.trim().isNotEmpty;
    final photoExists = hasValidLocalPhoto(draft);

    if (draft.isFound && !photoExists) {
      return DraftResendOutcome.requiresFoundPhotoReplacement;
    }

    if (!draft.isFound &&
        hasRecordedPath &&
        !photoExists &&
        !allowLostWithoutMissingPhoto) {
      return DraftResendOutcome.confirmLostWithoutPhoto;
    }

    _isResending = true;
    _activeDraftId = draft.clientDraftId;
    notifyListeners();

    try {
      await repository.resendDraft(
        draft,
        allowLostWithoutMissingPhoto: allowLostWithoutMissingPhoto,
      );

      _drafts = _drafts
          .where((d) => d.clientDraftId != draft.clientDraftId)
          .toList();
      _successMessage = 'Laporan “${draft.title}” berhasil dikirim ke server.';
      return DraftResendOutcome.sent;
    } on ReportFailure catch (e) {
      _actionErrorMessage = e.message;
      return DraftResendOutcome.failed;
    } catch (_) {
      _actionErrorMessage =
          'Gagal mengirim ulang draf. Periksa koneksi internet lalu coba lagi.';
      return DraftResendOutcome.failed;
    } finally {
      _isResending = false;
      _activeDraftId = null;
      notifyListeners();
    }
  }

  void clearMessages() {
    if (_actionErrorMessage == null && _successMessage == null) {
      return;
    }
    _actionErrorMessage = null;
    _successMessage = null;
    notifyListeners();
  }
}
