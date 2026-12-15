import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/media_service.dart';
import '../repositories/receive_items_repository.dart';

/// Provider pengelola state Layar 13 (Penerimaan Barang & Moderasi Admin):
/// antrean `pending_pos` & `received`, penerimaan fisik, edit deskripsi publik,
/// sembunyikan/ganti foto katalog, terbitkan (`published`), atau tolak (`rejected`).
class ReceiveItemsProvider extends ChangeNotifier {
  ReceiveItemsProvider({
    required this.repository,
    MediaService? mediaService,
  }) : _mediaService = mediaService ?? MediaService();

  final ReceiveItemsRepository repository;
  final MediaService _mediaService;

  List<FoundModerationItem> _items = <FoundModerationItem>[];
  int _selectedTabIndex = 0; // 0 = Menunggu (pending_pos), 1 = Diterima (received)
  String? _selectedReportId;
  bool _showPhotoInCatalog = true;
  String? _replacementLocalPhotoPath;
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _isPickingPhoto = false;
  String? _errorMessage;
  String? _actionMessage;

  List<FoundModerationItem> get allItems => _items;
  int get selectedTabIndex => _selectedTabIndex;
  bool get showPhotoInCatalog => _showPhotoInCatalog;
  String? get replacementLocalPhotoPath => _replacementLocalPhotoPath;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get isPickingPhoto => _isPickingPhoto;
  String? get errorMessage => _errorMessage;
  String? get actionMessage => _actionMessage;

  List<FoundModerationItem> get pendingItems =>
      _items.where((item) => item.isPendingPos).toList();

  List<FoundModerationItem> get receivedItems =>
      _items.where((item) => item.isReceived).toList();

  List<FoundModerationItem> get currentTabItems =>
      _selectedTabIndex == 0 ? pendingItems : receivedItems;

  FoundModerationItem? get selectedItem {
    final list = currentTabItems;
    if (list.isEmpty) {
      return null;
    }
    if (_selectedReportId != null) {
      for (final item in list) {
        if (item.report.id == _selectedReportId) {
          return item;
        }
      }
    }
    return list.first;
  }

  void setTab(int index) {
    if (index == _selectedTabIndex) {
      return;
    }
    _selectedTabIndex = index;
    _resetModerationDraftState();
    final list = currentTabItems;
    _selectedReportId = list.isNotEmpty ? list.first.report.id : null;
    notifyListeners();
  }

  void selectItem(String reportId) {
    if (_selectedReportId == reportId) {
      return;
    }
    _selectedReportId = reportId;
    _resetModerationDraftState();
    notifyListeners();
  }

  void setShowPhotoInCatalog(bool value) {
    if (_showPhotoInCatalog == value) {
      return;
    }
    _showPhotoInCatalog = value;
    notifyListeners();
  }

  Future<void> pickReplacementPhoto(ImageSource source) async {
    if (_isPickingPhoto || _isSubmitting) {
      return;
    }

    _isPickingPhoto = true;
    _actionMessage = null;
    notifyListeners();

    try {
      final file = await _mediaService.pickAndPersistPhoto(source);
      if (file != null) {
        _replacementLocalPhotoPath = file.path;
        _showPhotoInCatalog = true;
      }
    } catch (_) {
      _actionMessage =
          'Tidak dapat mengakses kamera atau galeri. Periksa izin aplikasi.';
    } finally {
      _isPickingPhoto = false;
      notifyListeners();
    }
  }

  void clearReplacementPhoto() {
    if (_replacementLocalPhotoPath == null) {
      return;
    }
    _replacementLocalPhotoPath = null;
    notifyListeners();
  }

  Future<void> loadQueue() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _items = await repository.fetchModerationQueue();
      _syncSelectionWithCurrentTab();
    } on ReceiveItemsFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memuat antrean penerimaan barang. Silakan coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Mencatat barang fisik diterima di pos (`pending_pos` → `received`)
  /// sebelum moderasi foto/teks publik.
  Future<bool> markAsReceived(FoundModerationItem item) async {
    if (_isSubmitting) {
      return false;
    }

    _isSubmitting = true;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.markAsReceived(item.report.id);
      await loadQueue();
      _selectedTabIndex = 1; // Langsung arahkan ke tab Diterima untuk moderasi
      _selectedReportId = item.report.id;
      _resetModerationDraftState();
      _actionMessage =
          '“${item.report.title}” dicatat diterima pos. Silakan moderasi lalu terbitkan.';
      return true;
    } on ReceiveItemsFailure catch (e) {
      _actionMessage = e.message;
      return false;
    } catch (_) {
      _actionMessage = 'Gagal mencatat penerimaan barang. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Menerbitkan barang (`received` → `published`) setelah moderasi deskripsi & foto publik.
  Future<bool> publishItem({
    required FoundModerationItem item,
    required String publicDescription,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final cleanDesc = publicDescription.trim();
    if (cleanDesc.isEmpty) {
      _actionMessage = 'Deskripsi publik tidak boleh kosong.';
      notifyListeners();
      return false;
    }
    if (cleanDesc.length < 5) {
      _actionMessage = 'Deskripsi publik minimal 5 karakter.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.publishItem(
        item: item,
        publicDescription: cleanDesc,
        showPhotoInCatalog: _showPhotoInCatalog,
        replacementLocalPhotoPath: _replacementLocalPhotoPath,
      );
      _resetModerationDraftState();
      await loadQueue();
      _actionMessage =
          '“${item.report.title}” berhasil diterbitkan ke katalog.';
      return true;
    } on ReceiveItemsFailure catch (e) {
      _actionMessage = e.message;
      return false;
    } catch (_) {
      _actionMessage = 'Gagal menerbitkan barang ke katalog. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Menolak laporan temuan (`rejected`) dengan alasan yang terlihat di Aktivitas penemu.
  Future<bool> rejectItem({
    required FoundModerationItem item,
    required String reason,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      _actionMessage = 'Alasan penolakan wajib diisi.';
      notifyListeners();
      return false;
    }
    if (cleanReason.length < 3) {
      _actionMessage = 'Alasan penolakan minimal 3 karakter.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.rejectItem(
        reportId: item.report.id,
        reason: cleanReason,
      );
      _resetModerationDraftState();
      await loadQueue();
      _actionMessage = 'Laporan “${item.report.title}” ditolak.';
      return true;
    } on ReceiveItemsFailure catch (e) {
      _actionMessage = e.message;
      return false;
    } catch (_) {
      _actionMessage = 'Gagal menolak laporan. Silakan coba lagi.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  void clearActionMessage() {
    _actionMessage = null;
  }

  void _syncSelectionWithCurrentTab() {
    final list = currentTabItems;
    if (list.isEmpty) {
      _selectedReportId = null;
      return;
    }
    final stillExists = list.any((item) => item.report.id == _selectedReportId);
    if (!stillExists) {
      _selectedReportId = list.first.report.id;
      _resetModerationDraftState();
    }
  }

  void _resetModerationDraftState() {
    _showPhotoInCatalog = true;
    _replacementLocalPhotoPath = null;
  }
}
