import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/local_draft_model.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/media_service.dart';
import '../repositories/report_repository.dart';

/// Provider pengelola state form Lapor Kehilangan (Layar 04):
/// validasi input `.trim()`, foto opsional terkompresi, GPS + fallback manual,
/// kirim ke Supabase, dan simpan draf lokal SQLite.
class ReportProvider extends ChangeNotifier {
  ReportProvider({
    required this.repository,
    MediaService? mediaService,
    LocationService? locationService,
    Uuid? uuid,
  })  : _mediaService = mediaService ?? MediaService(),
        _locationService = locationService ?? const LocationService(),
        _uuid = uuid ?? const Uuid(),
        _activeClientDraftId = (uuid ?? const Uuid()).v4();

  final ReportRepository repository;
  final MediaService _mediaService;
  final LocationService _locationService;
  final Uuid _uuid;

  bool _isSubmitting = false;
  bool _isFetchingLocation = false;
  bool _isPickingPhoto = false;
  String? _errorMessage;
  bool _shouldOfferDraftSave = false;
  bool _wasAutoSavedOffline = false;
  String? _locationNotice;
  double? _latitude;
  double? _longitude;
  String? _localPhotoPath;
  ReportModel? _submittedReport;
  LocalDraftModel? _savedDraft;
  String _activeClientDraftId;

  bool get isSubmitting => _isSubmitting;
  bool get isFetchingLocation => _isFetchingLocation;
  bool get isPickingPhoto => _isPickingPhoto;
  String? get errorMessage => _errorMessage;
  bool get shouldOfferDraftSave => _shouldOfferDraftSave;
  bool get wasAutoSavedOffline => _wasAutoSavedOffline;
  String? get locationNotice => _locationNotice;
  double? get latitude => _latitude;
  double? get longitude => _longitude;
  bool get hasCoordinates => _latitude != null && _longitude != null;
  String? get localPhotoPath => _localPhotoPath;
  ReportModel? get submittedReport => _submittedReport;
  LocalDraftModel? get savedDraft => _savedDraft;
  String get activeClientDraftId => _activeClientDraftId;

  /// Menyiapkan sesi form baru atau memulihkan state dari draf lokal yang dibuka kembali.
  void startNewSession({LocalDraftModel? initialDraft}) {
    _isSubmitting = false;
    _isFetchingLocation = false;
    _isPickingPhoto = false;
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    _wasAutoSavedOffline = false;
    _locationNotice = null;
    _submittedReport = null;
    _savedDraft = null;

    if (initialDraft != null) {
      _activeClientDraftId = initialDraft.clientDraftId;
      _latitude = initialDraft.latitude;
      _longitude = initialDraft.longitude;
      _localPhotoPath = initialDraft.localPhotoPath;
      if (_latitude != null && _longitude != null) {
        _locationNotice = 'Koordinat GPS dipulihkan dari draf.';
      }
    } else {
      _activeClientDraftId = _uuid.v4();
      _latitude = null;
      _longitude = null;
      _localPhotoPath = null;
    }

    notifyListeners();
  }

  /// Mengambil dan mengompresi foto opsional dari kamera/galeri tanpa crash bila izin ditolak.
  Future<void> pickPhoto(ImageSource source) async {
    if (_isPickingPhoto || _isSubmitting) {
      return;
    }

    _isPickingPhoto = true;
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    notifyListeners();

    try {
      final pickedFile = await _mediaService.pickAndPersistPhoto(source);
      if (pickedFile != null) {
        _localPhotoPath = pickedFile.path;
      }
    } catch (_) {
      _errorMessage =
          'Tidak dapat mengakses kamera atau galeri. Periksa izin aplikasi — '
          'laporan kehilangan tetap dapat dikirim tanpa foto.';
    } finally {
      _isPickingPhoto = false;
      notifyListeners();
    }
  }

  void removePhoto() {
    if (_localPhotoPath == null) {
      return;
    }
    _localPhotoPath = null;
    notifyListeners();
  }

  /// Mengambil koordinat GPS secara aman; bila gagal/ditolak, UI tetap aman fallback ke dropdown manual.
  Future<bool> fetchCurrentLocation() async {
    if (_isFetchingLocation || _isSubmitting) {
      return false;
    }

    _isFetchingLocation = true;
    _locationNotice = null;
    notifyListeners();

    try {
      final result = await _locationService.getCurrentPositionSafely();
      if (result.hasCoordinates) {
        _latitude = result.latitude;
        _longitude = result.longitude;
        _locationNotice =
            'Koordinat GPS tersimpan (${result.latitude!.toStringAsFixed(5)}, '
            '${result.longitude!.toStringAsFixed(5)}). Pastikan area kampus sudah sesuai.';
        return true;
      }

      _locationNotice = result.errorMessage ??
          'Gagal mengambil lokasi GPS. Silakan pilih area/gedung kampus secara manual.';
      return false;
    } catch (_) {
      _locationNotice =
          'Izin GPS tidak tersedia. Silakan pilih area/gedung kampus secara manual.';
      return false;
    } finally {
      _isFetchingLocation = false;
      notifyListeners();
    }
  }

  /// Validasi input form Lapor Kehilangan dengan `.trim()` sesuai aturan schema & AGENTS.md.
  String? validateLostInputs({
    required String userId,
    required String category,
    required String title,
    required String publicDescription,
    required String areaName,
    required DateTime eventDate,
  }) {
    if (userId.trim().isEmpty) {
      return 'Sesi akun tidak ditemukan. Silakan masuk ulang.';
    }
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      return 'Nama barang wajib diisi.';
    }
    if (cleanTitle.length < 3) {
      return 'Nama barang minimal 3 karakter.';
    }
    if (category.trim().length < 2) {
      return 'Pilih kategori barang terlebih dahulu.';
    }
    if (areaName.trim().length < 2) {
      return 'Pilih area atau gedung kampus terlebih dahulu.';
    }
    final cleanDescription = publicDescription.trim();
    if (cleanDescription.isEmpty) {
      return 'Deskripsi barang wajib diisi.';
    }
    if (cleanDescription.length < 5) {
      return 'Deskripsi barang minimal 5 karakter.';
    }

    final today = DateTime.now();
    final endOfToday = DateTime(today.year, today.month, today.day, 23, 59, 59);
    if (eventDate.isAfter(endOfToday)) {
      return 'Tanggal hilang tidak boleh melebihi hari ini.';
    }

    return null;
  }

  /// Mengirim laporan kehilangan ke Supabase; bila gagal koneksi, menandai `shouldOfferDraftSave = true`.
  Future<bool> submitLostReport({
    required String userId,
    required String category,
    required String title,
    required String publicDescription,
    required String areaName,
    required DateTime eventDate,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final validationError = validateLostInputs(
      userId: userId,
      category: category,
      title: title,
      publicDescription: publicDescription,
      areaName: areaName,
      eventDate: eventDate,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      _shouldOfferDraftSave = false;
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    _submittedReport = null;
    _savedDraft = null;
    notifyListeners();

    try {
      final report = await repository.submitLostReport(
        LostReportInput(
          clientDraftId: _activeClientDraftId,
          userId: userId.trim(),
          category: category.trim(),
          title: title.trim(),
          publicDescription: publicDescription.trim(),
          areaName: areaName.trim(),
          latitude: _latitude,
          longitude: _longitude,
          eventDate: eventDate,
          localPhotoPath: _localPhotoPath,
        ),
      );

      _submittedReport = report;
      return true;
    } on ReportFailure catch (e) {
      _errorMessage = e.message;
      _shouldOfferDraftSave = e.isNetworkError;
      return false;
    } catch (_) {
      _errorMessage =
          'Gagal mengirim laporan karena kendala jaringan. Anda dapat menyimpannya sebagai draf lokal.';
      _shouldOfferDraftSave = true;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Menyimpan laporan kehilangan ke SQLite lokal per `user_id`.
  Future<bool> saveLostDraft({
    required String userId,
    required String category,
    required String title,
    required String publicDescription,
    required String areaName,
    required DateTime eventDate,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final validationError = validateLostInputs(
      userId: userId,
      category: category,
      title: title,
      publicDescription: publicDescription,
      areaName: areaName,
      eventDate: eventDate,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      _shouldOfferDraftSave = false;
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    _submittedReport = null;
    _savedDraft = null;
    notifyListeners();

    try {
      final draft = await repository.saveLostDraft(
        LostReportInput(
          clientDraftId: _activeClientDraftId,
          userId: userId.trim(),
          category: category.trim(),
          title: title.trim(),
          publicDescription: publicDescription.trim(),
          areaName: areaName.trim(),
          latitude: _latitude,
          longitude: _longitude,
          eventDate: eventDate,
          localPhotoPath: _localPhotoPath,
        ),
      );
      _savedDraft = draft;
      return true;
    } on ReportFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal menyimpan draf lokal. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Validasi input form Lapor Temuan (Layar 05): foto wajib + deskripsi publik & ciri rahasia terpisah.
  String? validateFoundInputs({
    required String userId,
    required String category,
    required String title,
    required String publicDescription,
    required String secretClue,
    required String areaName,
    required DateTime eventDate,
    bool requirePhoto = true,
  }) {
    final baseError = validateLostInputs(
      userId: userId,
      category: category,
      title: title,
      publicDescription: publicDescription,
      areaName: areaName,
      eventDate: eventDate,
    );
    if (baseError != null) {
      return baseError;
    }

    final cleanSecret = secretClue.trim();
    if (cleanSecret.isEmpty) {
      return 'Ciri rahasia wajib diisi untuk verifikasi pemilik.';
    }
    if (cleanSecret.length < 3) {
      return 'Ciri rahasia minimal 3 karakter.';
    }

    if (requirePhoto && (_localPhotoPath == null || _localPhotoPath!.trim().isEmpty)) {
      return 'Foto asli barang temuan wajib diambil atau dipilih.';
    }

    return null;
  }

  /// Mengirim laporan temuan (foto ke bucket privat + RPC atomik `create_found_report_with_secret`).
  /// Jika koneksi mati saat kirim, otomatis menyimpan laporan & path foto ke SQLite atas `userId` aktif.
  Future<bool> submitFoundReport({
    required String userId,
    required String category,
    required String title,
    required String publicDescription,
    required String secretClue,
    required String areaName,
    required DateTime eventDate,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final validationError = validateFoundInputs(
      userId: userId,
      category: category,
      title: title,
      publicDescription: publicDescription,
      secretClue: secretClue,
      areaName: areaName,
      eventDate: eventDate,
      requirePhoto: true,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      _shouldOfferDraftSave = false;
      _wasAutoSavedOffline = false;
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    _wasAutoSavedOffline = false;
    _submittedReport = null;
    _savedDraft = null;
    notifyListeners();

    final input = FoundReportInput(
      clientDraftId: _activeClientDraftId,
      userId: userId.trim(),
      category: category.trim(),
      title: title.trim(),
      publicDescription: publicDescription.trim(),
      secretClue: secretClue.trim(),
      areaName: areaName.trim(),
      latitude: _latitude,
      longitude: _longitude,
      eventDate: eventDate,
      localPhotoPath: _localPhotoPath,
    );

    try {
      final report = await repository.submitFoundReport(input);
      _submittedReport = report;
      return true;
    } on ReportFailure catch (e) {
      if (e.isNetworkError) {
        await _autoSaveFoundDraftOffline(input, e.message);
      } else {
        _errorMessage = e.message;
      }
      return false;
    } catch (_) {
      await _autoSaveFoundDraftOffline(
        input,
        'Koneksi terputus saat mengirim temuan.',
      );
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Menyimpan laporan temuan secara manual ke draf SQLite per `user_id`.
  Future<bool> saveFoundDraft({
    required String userId,
    required String category,
    required String title,
    required String publicDescription,
    required String secretClue,
    required String areaName,
    required DateTime eventDate,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final validationError = validateFoundInputs(
      userId: userId,
      category: category,
      title: title,
      publicDescription: publicDescription,
      secretClue: secretClue,
      areaName: areaName,
      eventDate: eventDate,
      requirePhoto: false,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      _shouldOfferDraftSave = false;
      _wasAutoSavedOffline = false;
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    _wasAutoSavedOffline = false;
    _submittedReport = null;
    _savedDraft = null;
    notifyListeners();

    try {
      final draft = await repository.saveFoundDraft(
        FoundReportInput(
          clientDraftId: _activeClientDraftId,
          userId: userId.trim(),
          category: category.trim(),
          title: title.trim(),
          publicDescription: publicDescription.trim(),
          secretClue: secretClue.trim(),
          areaName: areaName.trim(),
          latitude: _latitude,
          longitude: _longitude,
          eventDate: eventDate,
          localPhotoPath: _localPhotoPath,
        ),
      );
      _savedDraft = draft;
      return true;
    } on ReportFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Gagal menyimpan draf temuan lokal. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> _autoSaveFoundDraftOffline(
    FoundReportInput input,
    String baseMessage,
  ) async {
    try {
      final draft = await repository.saveFoundDraft(input);
      _savedDraft = draft;
      _wasAutoSavedOffline = true;
      _errorMessage =
          '$baseMessage Data laporan, ciri rahasia, dan foto lokal sudah '
          'disimpan otomatis ke Draf SQLite.';
    } catch (_) {
      _wasAutoSavedOffline = false;
      _errorMessage =
          '$baseMessage Gagal menyimpan otomatis ke SQLite — coba tekan Simpan draf.';
    }
  }

  void clearError() {
    if (_errorMessage == null && !_shouldOfferDraftSave && !_wasAutoSavedOffline) {
      return;
    }
    _errorMessage = null;
    _shouldOfferDraftSave = false;
    _wasAutoSavedOffline = false;
    notifyListeners();
  }
}
