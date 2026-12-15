import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/claim_model.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/local_db_service.dart';
import '../../../core/services/supabase_service.dart';

class ActivityFailure implements Exception {
  const ActivityFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Representasi laporan milik pengguna di Layar 03 beserta status kunci RLS & jumlah kandidat.
class ActivityReportItem {
  const ActivityReportItem({
    required this.report,
    required this.isLinkedToClaim,
    required this.matchingCandidatesCount,
  });

  final ReportModel report;
  final bool isLinkedToClaim;
  final int matchingCandidatesCount;

  /// Selaras dengan RLS Supabase (`reports_update_own_before_pos` & `reports_delete_own_before_pos`):
  /// - Temuan hanya bisa diubah/dihapus saat `pending_pos`.
  /// - Kehilangan hanya bisa diubah/dihapus saat `open` DAN belum dipakai klaim mana pun.
  bool get canModify {
    if (report.isFound) {
      return report.status == 'pending_pos';
    }
    return report.isLost && report.status == 'open' && !isLinkedToClaim;
  }
}

/// Representasi klaim milik pengguna di Layar 03 lengkap dengan ringkasan barang temuan terkait.
class ActivityClaimItem {
  const ActivityClaimItem({
    required this.claim,
    required this.itemTitle,
    required this.itemCategory,
    this.itemPhotoUrl,
  });

  final ClaimModel claim;
  final String itemTitle;
  final String itemCategory;
  final String? itemPhotoUrl;
}

/// Kontrak abstrak data Aktivitas Saya (Layar 03) agar mudah diuji dengan Fake Repository.
abstract class ActivityRepository {
  Future<List<ActivityReportItem>> fetchMyReports(String userId);

  Future<List<ActivityClaimItem>> fetchMyClaims(String userId);

  Future<int> countMyLocalDrafts(String userId);

  Future<void> updateReport({
    required String reportId,
    required String title,
    required String publicDescription,
  });

  Future<void> deleteReport(String reportId);
}

/// Implementasi nyata Layar 03 memakai Supabase + SQLite lokal (khusus hitung draf per user_id).
class SupabaseActivityRepository implements ActivityRepository {
  const SupabaseActivityRepository();

  @override
  Future<List<ActivityReportItem>> fetchMyReports(String userId) async {
    if (!SupabaseService.isInitialized) {
      throw const ActivityFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      final rawReports = await client
          .from('reports')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final reports = (rawReports as List<dynamic>)
          .map((row) => ReportModel.fromJson(row as Map<String, dynamic>))
          .toList();

      if (reports.isEmpty) {
        return <ActivityReportItem>[];
      }

      // Cek laporan kehilangan mana yang sudah pernah ditautkan pada tabel claims.
      final rawLinked = await client
          .from('claims')
          .select('lost_report_id')
          .eq('claimant_id', userId)
          .not('lost_report_id', 'is', null);

      final linkedLostIds = (rawLinked as List<dynamic>)
          .map((row) => (row as Map<String, dynamic>)['lost_report_id'] as String)
          .toSet();

      // Hitung jumlah kandidat temuan `published` berkategori sama untuk laporan kehilangan `open`.
      final rawPublished = await client
          .from('reports')
          .select('category')
          .eq('type', 'found')
          .eq('status', 'published');

      final publishedByCategory = <String, int>{};
      for (final row in rawPublished as List<dynamic>) {
        final category = (row as Map<String, dynamic>)['category'] as String;
        publishedByCategory[category] =
            (publishedByCategory[category] ?? 0) + 1;
      }

      return reports.map((report) {
        final isLinked = report.isLost && linkedLostIds.contains(report.id);
        final candidates = report.isLost && report.status == 'open'
            ? (publishedByCategory[report.category] ?? 0)
            : 0;
        return ActivityReportItem(
          report: report,
          isLinkedToClaim: isLinked,
          matchingCandidatesCount: candidates,
        );
      }).toList();
    } on PostgrestException {
      throw const ActivityFailure(
        'Gagal memuat daftar laporan Anda. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ActivityFailure(
        'Koneksi ke server gagal saat memuat laporan.',
      );
    }
  }

  @override
  Future<List<ActivityClaimItem>> fetchMyClaims(String userId) async {
    if (!SupabaseService.isInitialized) {
      throw const ActivityFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      final rawClaims = await client
          .from('claims')
          .select(
            '*, found_report:reports!claims_found_report_id_fkey('
            'title, category, public_photo_url)',
          )
          .eq('claimant_id', userId)
          .order('updated_at', ascending: false);

      return (rawClaims as List<dynamic>).map((row) {
        final map = row as Map<String, dynamic>;
        final foundReport = map['found_report'] as Map<String, dynamic>?;
        return ActivityClaimItem(
          claim: ClaimModel.fromJson(map),
          itemTitle: (foundReport?['title'] as String?) ?? 'Barang Temuan',
          itemCategory: (foundReport?['category'] as String?) ?? 'Lainnya',
          itemPhotoUrl: foundReport?['public_photo_url'] as String?,
        );
      }).toList();
    } on PostgrestException {
      throw const ActivityFailure(
        'Gagal memuat riwayat klaim Anda. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ActivityFailure(
        'Koneksi ke server gagal saat memuat klaim.',
      );
    }
  }

  @override
  Future<int> countMyLocalDrafts(String userId) async {
    try {
      final db = await LocalDbService.instance.database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) AS total FROM ${LocalDbService.tableLocalDrafts} '
        'WHERE user_id = ? AND sync_status <> ?',
        <Object?>[userId, 'sent'],
      );
      final first = result.firstOrNull;
      return (first?['total'] as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<void> updateReport({
    required String reportId,
    required String title,
    required String publicDescription,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ActivityFailure('Supabase belum dikonfigurasi.');
    }

    final client = SupabaseService.client;
    try {
      final updated = await client
          .from('reports')
          .update(<String, dynamic>{
            'title': title.trim(),
            'public_description': publicDescription.trim(),
          })
          .eq('id', reportId)
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw const ActivityFailure(
          'Laporan tidak dapat diubah karena sudah diterima pos atau dipakai klaim.',
        );
      }
    } on ActivityFailure {
      rethrow;
    } on PostgrestException {
      throw const ActivityFailure(
        'Akses ubah ditolak oleh keamanan server (RLS).',
      );
    } catch (_) {
      throw const ActivityFailure('Gagal menyimpan perubahan laporan.');
    }
  }

  @override
  Future<void> deleteReport(String reportId) async {
    if (!SupabaseService.isInitialized) {
      throw const ActivityFailure('Supabase belum dikonfigurasi.');
    }

    final client = SupabaseService.client;
    try {
      final deleted = await client
          .from('reports')
          .delete()
          .eq('id', reportId)
          .select('id')
          .maybeSingle();

      if (deleted == null) {
        throw const ActivityFailure(
          'Laporan tidak dapat dihapus karena sudah diterima pos atau dipakai klaim.',
        );
      }
    } on ActivityFailure {
      rethrow;
    } on PostgrestException {
      throw const ActivityFailure(
        'Akses hapus ditolak oleh keamanan server (RLS).',
      );
    } catch (_) {
      throw const ActivityFailure('Gagal menghapus laporan.');
    }
  }
}

/// Repository contoh in-memory KHUSUS untuk pratinjau UI offline (saat `!AppEnv.isConfigured`).
class PreviewActivityRepository implements ActivityRepository {
  PreviewActivityRepository();

  final List<ActivityReportItem> _reports = <ActivityReportItem>[
    ActivityReportItem(
      report: ReportModel(
        id: 'preview-lost-1',
        userId: 'preview-student',
        type: 'lost',
        category: 'Kunci',
        title: 'Kunci motor',
        publicDescription: 'Kunci motor hilang di sekitar area perpustakaan.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 10),
        status: 'open',
      ),
      isLinkedToClaim: false,
      matchingCandidatesCount: 3,
    ),
    ActivityReportItem(
      report: ReportModel(
        id: 'preview-found-1',
        userId: 'preview-student',
        type: 'found',
        category: 'Botol / Tumbler',
        title: 'Tumbler abu-abu',
        publicDescription: 'Ditemukan di bangku taman dekat kantin kampus.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 14),
        status: 'pending_pos',
      ),
      isLinkedToClaim: false,
      matchingCandidatesCount: 0,
    ),
  ];

  final List<ActivityClaimItem> _claims = <ActivityClaimItem>[
    ActivityClaimItem(
      claim: ClaimModel(
        id: 'preview-claim-1',
        foundReportId: 'found-1',
        claimantId: 'preview-student',
        claimedClue: 'Gantungan kulit oranye',
        status: 'need_more_proof',
        adminNote: 'Mohon sebutkan tulisan di balik gantungan kunci.',
        updatedAt: DateTime(2026, 12, 11),
      ),
      itemTitle: 'Kunci motor',
      itemCategory: 'Kunci',
    ),
    ActivityClaimItem(
      claim: ClaimModel(
        id: 'preview-claim-2',
        foundReportId: 'found-2',
        claimantId: 'preview-student',
        claimedClue: 'Terdapat stiker kecil di tutup botol',
        status: 'approved',
        pickupCode: 'CL-8F3A21',
        updatedAt: DateTime(2026, 12, 11),
      ),
      itemTitle: 'Kunci motor',
      itemCategory: 'Kunci',
    ),
    ActivityClaimItem(
      claim: ClaimModel(
        id: 'preview-claim-3',
        foundReportId: 'found-3',
        claimantId: 'preview-student',
        claimedClue: 'Case hitam sedikit tergores',
        status: 'completed',
        updatedAt: DateTime(2026, 12, 11),
      ),
      itemTitle: 'Kunci motor',
      itemCategory: 'Kunci',
    ),
  ];

  @override
  Future<List<ActivityReportItem>> fetchMyReports(String userId) async {
    return List<ActivityReportItem>.from(_reports);
  }

  @override
  Future<List<ActivityClaimItem>> fetchMyClaims(String userId) async {
    return List<ActivityClaimItem>.from(_claims);
  }

  @override
  Future<int> countMyLocalDrafts(String userId) async => 2;

  @override
  Future<void> updateReport({
    required String reportId,
    required String title,
    required String publicDescription,
  }) async {
    final idx = _reports.indexWhere((e) => e.report.id == reportId);
    if (idx == -1) {
      throw const ActivityFailure('Laporan tidak ditemukan.');
    }
    final old = _reports[idx];
    if (!old.canModify) {
      throw const ActivityFailure(
        'Laporan terkunci karena sudah masuk pos atau dipakai klaim.',
      );
    }
    _reports[idx] = ActivityReportItem(
      report: ReportModel(
        id: old.report.id,
        userId: old.report.userId,
        type: old.report.type,
        category: old.report.category,
        title: title.trim(),
        publicDescription: publicDescription.trim(),
        areaName: old.report.areaName,
        eventDate: old.report.eventDate,
        status: old.report.status,
      ),
      isLinkedToClaim: old.isLinkedToClaim,
      matchingCandidatesCount: old.matchingCandidatesCount,
    );
  }

  @override
  Future<void> deleteReport(String reportId) async {
    final idx = _reports.indexWhere((e) => e.report.id == reportId);
    if (idx == -1) {
      throw const ActivityFailure('Laporan tidak ditemukan.');
    }
    if (!_reports[idx].canModify) {
      throw const ActivityFailure(
        'Laporan terkunci karena sudah masuk pos atau dipakai klaim.',
      );
    }
    _reports.removeAt(idx);
  }
}
