import 'package:flutter/foundation.dart';

import '../repositories/handover_repository.dart';

/// Provider pengelola state Layar 15 (Serah Terima Admin: cari kode, verifikasi KTM, konfirmasi atomik, riwayat).
class HandoverProvider extends ChangeNotifier {
  HandoverProvider({required this.repository});

  final HandoverRepository repository;

  List<ApprovedPickupItem> _approvedPickups = <ApprovedPickupItem>[];
  List<HandoverHistoryItem> _history = <HandoverHistoryItem>[];
  String _searchQuery = '';
  int _selectedTabIndex = 0; // 0 = Pengambilan (15.png), 1 = Riwayat (25.png)
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _actionMessage;

  List<ApprovedPickupItem> get approvedPickups => _approvedPickups;
  List<HandoverHistoryItem> get history => _history;
  String get searchQuery => _searchQuery;
  int get selectedTabIndex => _selectedTabIndex;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get actionMessage => _actionMessage;

  /// Menyaring klaim `approved` berdasarkan kode pengambilan (`CL-...`), nama penerima, atau NIM.
  List<ApprovedPickupItem> get filteredPickups {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return _approvedPickups;
    }
    return _approvedPickups.where((item) {
      return item.pickupCode.toLowerCase().contains(query) ||
          item.receiverName.toLowerCase().contains(query) ||
          item.receiverNim.toLowerCase().contains(query) ||
          item.itemTitle.toLowerCase().contains(query);
    }).toList();
  }

  void setTab(int index) {
    if (index == _selectedTabIndex) {
      return;
    }
    _selectedTabIndex = index;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> loadData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repository.fetchApprovedPickups(),
        repository.fetchHandoverHistory(),
      ]);
      _approvedPickups = results[0] as List<ApprovedPickupItem>;
      _history = results[1] as List<HandoverHistoryItem>;
    } on HandoverFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Gagal memuat data serah terima. Silakan coba lagi.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Menjalankan RPC atomik `complete_handover` satu kali setelah KTM diverifikasi petugas.
  Future<bool> confirmHandover({
    required ApprovedPickupItem item,
    required bool ktmVerified,
    String? notes,
  }) async {
    if (_isSubmitting) {
      return false;
    }

    if (!ktmVerified) {
      _actionMessage =
          'Centang "Identitas sesuai KTM" setelah memeriksa kartu identitas penerima.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _actionMessage = null;
    notifyListeners();

    try {
      await repository.completeHandover(
        claimId: item.claim.id,
        receiverName: item.receiverName,
        receiverNim: item.receiverNim,
        notes: notes,
      );
      await loadData();
      _selectedTabIndex = 1; // Arahkan ke tab Riwayat agar bukti langsung terlihat
      _actionMessage =
          'Serah terima "${item.itemTitle}" (${item.pickupCode}) berhasil dicatat.';
      return true;
    } on HandoverFailure catch (e) {
      _actionMessage = e.message;
      return false;
    } catch (_) {
      _actionMessage = 'Gagal mencatat serah terima. Silakan coba lagi.';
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
