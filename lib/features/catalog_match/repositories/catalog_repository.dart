import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/report_model.dart';
import '../../../core/services/supabase_service.dart';

/// Exception khusus proses pengambilan data Katalog Temuan (Layar 07).
class CatalogFailure implements Exception {
  const CatalogFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak abstrak Katalog Temuan agar mudah diuji menggunakan Fake Repository.
abstract class CatalogRepository {
  Future<List<ReportModel>> fetchPublishedFoundItems({
    String? query,
    String? category,
    String? areaName,
  });

  Future<ReportModel?> fetchPublishedItemById(String reportId);

  Future<List<ReportModel>> fetchMyOpenLostReports(String userId);
}

/// Implementasi nyata Katalog Temuan memakai tabel `reports` di Supabase.
/// Hanya membaca barang temuan berstatus `published` (tanpa mengakses `report_private_details`).
class SupabaseCatalogRepository implements CatalogRepository {
  const SupabaseCatalogRepository();

  @override
  Future<List<ReportModel>> fetchPublishedFoundItems({
    String? query,
    String? category,
    String? areaName,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const CatalogFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=...',
      );
    }

    final client = SupabaseService.client;
    try {
      var builder = client
          .from('reports')
          .select()
          .eq('type', 'found')
          .eq('status', 'published');

      final cleanCategory = category?.trim();
      if (cleanCategory != null && cleanCategory.isNotEmpty) {
        builder = builder.eq('category', cleanCategory);
      }

      final cleanArea = areaName?.trim();
      if (cleanArea != null && cleanArea.isNotEmpty) {
        builder = builder.eq('area_name', cleanArea);
      }

      final rawItems = await builder.order('created_at', ascending: false);
      final items = (rawItems as List<dynamic>)
          .map((row) => ReportModel.fromJson(row as Map<String, dynamic>))
          .where((report) => report.isPublished)
          .toList();

      final cleanQuery = query?.trim().toLowerCase();
      if (cleanQuery == null || cleanQuery.isEmpty) {
        return items;
      }

      return items.where((item) {
        return item.title.toLowerCase().contains(cleanQuery) ||
            item.publicDescription.toLowerCase().contains(cleanQuery) ||
            item.areaName.toLowerCase().contains(cleanQuery) ||
            item.category.toLowerCase().contains(cleanQuery);
      }).toList();
    } on PostgrestException {
      throw const CatalogFailure(
        'Gagal memuat katalog barang temuan. Silakan coba lagi.',
      );
    } catch (_) {
      throw const CatalogFailure(
        'Koneksi ke server gagal saat memuat katalog temuan.',
      );
    }
  }

  @override
  Future<ReportModel?> fetchPublishedItemById(String reportId) async {
    if (!SupabaseService.isInitialized) {
      throw const CatalogFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=...',
      );
    }

    final client = SupabaseService.client;
    try {
      final raw = await client
          .from('reports')
          .select()
          .eq('id', reportId)
          .eq('type', 'found')
          .eq('status', 'published')
          .maybeSingle();

      if (raw == null) {
        return null;
      }

      final report = ReportModel.fromJson(raw);
      return report.isPublished ? report : null;
    } on PostgrestException {
      throw const CatalogFailure(
        'Gagal memuat detail barang temuan. Silakan coba lagi.',
      );
    } catch (_) {
      throw const CatalogFailure(
        'Koneksi ke server gagal saat memuat detail barang.',
      );
    }
  }

  @override
  Future<List<ReportModel>> fetchMyOpenLostReports(String userId) async {
    if (!SupabaseService.isInitialized) {
      throw const CatalogFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=...',
      );
    }

    final client = SupabaseService.client;
    try {
      final raw = await client
          .from('reports')
          .select()
          .eq('user_id', userId)
          .eq('type', 'lost')
          .eq('status', 'open')
          .order('created_at', ascending: false);

      return (raw as List<dynamic>)
          .map((row) => ReportModel.fromJson(row as Map<String, dynamic>))
          .where((report) => report.isLost && report.status == 'open')
          .toList();
    } on PostgrestException {
      throw const CatalogFailure(
        'Gagal memuat laporan kehilangan Anda. Silakan coba lagi.',
      );
    } catch (_) {
      throw const CatalogFailure(
        'Koneksi ke server gagal saat memuat laporan kehilangan.',
      );
    }
  }
}
