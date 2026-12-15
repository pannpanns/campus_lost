import 'package:flutter/foundation.dart';

import '../../../core/models/report_model.dart';
import '../repositories/catalog_repository.dart';

/// Provider pengelola state Katalog Temuan (Layar 07):
/// memuat barang `published`, pencarian teks, filter kategori & area,
/// serta status Loading, Empty, Error, dan Success.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider({required this.repository});

  final CatalogRepository repository;

  bool _isLoading = false;
  String? _errorMessage;
  List<ReportModel> _allItems = const <ReportModel>[];
  String _searchQuery = '';
  String? _selectedCategory;
  String? _selectedArea;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  String? get selectedCategory => _selectedCategory;
  String? get selectedArea => _selectedArea;

  bool get hasActiveFilter =>
      _selectedCategory != null || _selectedArea != null;

  bool get hasSearchOrFilter =>
      _searchQuery.trim().isNotEmpty || hasActiveFilter;

  /// Menjamin hanya barang temuan berstatus `published` yang pernah terekspos ke UI.
  List<ReportModel> get allPublishedItems =>
      _allItems.where((item) => item.isPublished).toList(growable: false);

  /// Daftar barang terfilter sesuai query pencarian, kategori, dan area aktif.
  List<ReportModel> get items => filterItems(
        query: _searchQuery,
        category: _selectedCategory,
        areaName: _selectedArea,
      );

  /// Menghitung pratinjau hasil filter (dipakai di sheet Filter Katalog sebelum diterapkan).
  List<ReportModel> filterItems({
    String? query,
    String? category,
    String? areaName,
  }) {
    final normalizedQuery = query?.trim().toLowerCase() ?? '';
    final normalizedCategory = _normalizeOption(category);
    final normalizedArea = _normalizeOption(areaName);

    return allPublishedItems.where((item) {
      if (normalizedCategory != null && item.category != normalizedCategory) {
        return false;
      }
      if (normalizedArea != null && item.areaName != normalizedArea) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final matchesTitle = item.title.toLowerCase().contains(normalizedQuery);
        final matchesDescription =
            item.publicDescription.toLowerCase().contains(normalizedQuery);
        final matchesArea =
            item.areaName.toLowerCase().contains(normalizedQuery);
        final matchesCategory =
            item.category.toLowerCase().contains(normalizedQuery);
        if (!matchesTitle &&
            !matchesDescription &&
            !matchesArea &&
            !matchesCategory) {
          return false;
        }
      }
      return true;
    }).toList(growable: false);
  }

  /// Memuat ulang katalog temuan berstatus `published` dari repository.
  Future<void> loadCatalog() async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await repository.fetchPublishedFoundItems();
      _allItems =
          fetched.where((item) => item.isPublished).toList(growable: false);
    } on CatalogFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat memuat katalog temuan.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String value) {
    if (_searchQuery == value) {
      return;
    }
    _searchQuery = value;
    notifyListeners();
  }

  void applyFilters({
    String? category,
    String? areaName,
  }) {
    _selectedCategory = _normalizeOption(category);
    _selectedArea = _normalizeOption(areaName);
    notifyListeners();
  }

  void clearSearch() {
    if (_searchQuery.isEmpty) {
      return;
    }
    _searchQuery = '';
    notifyListeners();
  }

  void resetFilters() {
    if (!hasActiveFilter) {
      return;
    }
    _selectedCategory = null;
    _selectedArea = null;
    notifyListeners();
  }

  void clearAllFiltersAndSearch() {
    if (!hasSearchOrFilter) {
      return;
    }
    _searchQuery = '';
    _selectedCategory = null;
    _selectedArea = null;
    notifyListeners();
  }

  String? _normalizeOption(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}
