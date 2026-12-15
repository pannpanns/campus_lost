import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/models/claim_model.dart';
import '../../../core/models/handover_model.dart';
import '../../../core/services/supabase_service.dart';

class HandoverFailure implements Exception {
  const HandoverFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Klaim berstatus `approved` yang siap diverifikasi & diserahkan di Layar 15.
class ApprovedPickupItem {
  const ApprovedPickupItem({
    required this.claim,
    required this.itemTitle,
    required this.itemCategory,
    required this.itemAreaName,
    required this.receiverName,
    required this.receiverNim,
    this.itemPhotoUrl,
  });

  final ClaimModel claim;
  final String itemTitle;
  final String itemCategory;
  final String itemAreaName;
  final String receiverName;
  final String receiverNim;
  final String? itemPhotoUrl;

  String get pickupCode => claim.pickupCode ?? '-';
}

/// Riwayat serah terima yang telah tercatat di tabel `handovers` (Tab Riwayat / `25.png`).
class HandoverHistoryItem {
  const HandoverHistoryItem({
    required this.handover,
    required this.itemTitle,
    required this.itemCategory,
    required this.adminName,
    this.itemPhotoUrl,
  });

  final HandoverModel handover;
  final String itemTitle;
  final String itemCategory;
  final String adminName;
  final String? itemPhotoUrl;
}

/// Kontrak abstrak operasional Serah Terima (T15) agar mudah diuji dengan Fake Repository.
abstract class HandoverRepository {
  Future<List<ApprovedPickupItem>> fetchApprovedPickups();

  Future<List<HandoverHistoryItem>> fetchHandoverHistory();

  Future<String> completeHandover({
    required String claimId,
    required String receiverName,
    required String receiverNim,
    String? notes,
  });
}

/// Implementasi nyata Layar 15 memakai Supabase query + RPC atomik `complete_handover`.
class SupabaseHandoverRepository implements HandoverRepository {
  const SupabaseHandoverRepository();

  @override
  Future<List<ApprovedPickupItem>> fetchApprovedPickups() async {
    if (!SupabaseService.isInitialized) {
      throw const HandoverFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      final raw = await client
          .from('claims')
          .select(
            '*, '
            'found_report:reports!claims_found_report_id_fkey('
            'title, category, area_name, public_photo_url), '
            'claimant:profiles!claims_claimant_id_fkey(full_name, nim)',
          )
          .eq('status', 'approved')
          .order('updated_at', ascending: false);

      return (raw as List<dynamic>).map((row) {
        final map = row as Map<String, dynamic>;
        final report = map['found_report'] as Map<String, dynamic>?;
        final claimant = map['claimant'] as Map<String, dynamic>?;
        return ApprovedPickupItem(
          claim: ClaimModel.fromJson(map),
          itemTitle: (report?['title'] as String?) ?? 'Barang Temuan',
          itemCategory: (report?['category'] as String?) ?? 'Lainnya',
          itemAreaName: (report?['area_name'] as String?) ?? '-',
          itemPhotoUrl: report?['public_photo_url'] as String?,
          receiverName: (claimant?['full_name'] as String?) ?? 'Mahasiswa',
          receiverNim: (claimant?['nim'] as String?) ?? '-',
        );
      }).toList();
    } on PostgrestException {
      throw const HandoverFailure(
        'Gagal memuat daftar pengambilan yang disetujui.',
      );
    } catch (_) {
      throw const HandoverFailure(
        'Tidak dapat terhubung ke server saat memuat antrean serah terima.',
      );
    }
  }

  @override
  Future<List<HandoverHistoryItem>> fetchHandoverHistory() async {
    if (!SupabaseService.isInitialized) {
      throw const HandoverFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      final raw = await client
          .from('handovers')
          .select(
            '*, '
            'found_report:reports!handovers_found_report_id_fkey('
            'title, category, public_photo_url), '
            'admin:profiles!handovers_admin_id_fkey(full_name)',
          )
          .order('handed_over_at', ascending: false);

      return (raw as List<dynamic>).map((row) {
        final map = row as Map<String, dynamic>;
        final report = map['found_report'] as Map<String, dynamic>?;
        final admin = map['admin'] as Map<String, dynamic>?;
        return HandoverHistoryItem(
          handover: HandoverModel.fromJson(map),
          itemTitle: (report?['title'] as String?) ?? 'Barang Temuan',
          itemCategory: (report?['category'] as String?) ?? 'Lainnya',
          itemPhotoUrl: report?['public_photo_url'] as String?,
          adminName: (admin?['full_name'] as String?) ?? 'Petugas Pos',
        );
      }).toList();
    } on PostgrestException {
      throw const HandoverFailure('Gagal memuat riwayat serah terima.');
    } catch (_) {
      throw const HandoverFailure(
        'Tidak dapat terhubung ke server saat memuat riwayat serah terima.',
      );
    }
  }

  @override
  Future<String> completeHandover({
    required String claimId,
    required String receiverName,
    required String receiverNim,
    String? notes,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const HandoverFailure('Supabase belum dikonfigurasi.');
    }

    final client = SupabaseService.client;
    try {
      final cleanNotes = (notes ?? '').trim();
      final result = await client.rpc<dynamic>(
        'complete_handover',
        params: <String, dynamic>{
          'p_claim_id': claimId,
          'p_receiver_name': receiverName.trim(),
          'p_receiver_nim': receiverNim.trim(),
          'p_notes': cleanNotes.isEmpty ? null : cleanNotes,
        },
      );
      return result.toString();
    } on PostgrestException catch (e) {
      throw HandoverFailure(
        e.message.isNotEmpty
            ? e.message
            : 'Gagal mencatat serah terima. Pastikan klaim masih berstatus disetujui.',
      );
    } catch (_) {
      throw const HandoverFailure(
        'Koneksi gagal saat menyimpan serah terima. Silakan coba lagi.',
      );
    }
  }
}

/// Repository contoh in-memory KHUSUS pratinjau UI offline (saat `!AppEnv.isConfigured`).
class PreviewHandoverRepository implements HandoverRepository {
  PreviewHandoverRepository();

  final List<ApprovedPickupItem> _approved = <ApprovedPickupItem>[
    ApprovedPickupItem(
      claim: ClaimModel(
        id: 'preview-claim-approved',
        foundReportId: 'preview-found-key',
        claimantId: 'preview-ayu',
        claimedClue: 'Ada tulisan Undiksha di balik gantungan oranye',
        status: 'approved',
        pickupCode: 'CL-8F3A21',
        updatedAt: DateTime(2026, 12, 11, 14, 0),
      ),
      itemTitle: 'Kunci motor',
      itemCategory: 'Kunci',
      itemAreaName: 'Perpustakaan Pusat',
      receiverName: 'Ayu Lestari',
      receiverNim: '2415051001',
    ),
  ];

  final List<HandoverHistoryItem> _history = <HandoverHistoryItem>[
    HandoverHistoryItem(
      handover: HandoverModel(
        id: 'preview-handover-1',
        claimId: 'preview-claim-done',
        foundReportId: 'preview-found-tumbler',
        adminId: 'preview-admin',
        receiverName: 'Made Aditya',
        receiverNim: '2415051044',
        handedOverAt: DateTime(2026, 12, 11, 15, 30),
        notes: 'KTM sudah diperiksa dan cocok.',
      ),
      itemTitle: 'Tumbler abu-abu',
      itemCategory: 'Botol / Tumbler',
      adminName: 'Petugas Pos Kampus',
    ),
  ];

  @override
  Future<List<ApprovedPickupItem>> fetchApprovedPickups() async =>
      List<ApprovedPickupItem>.from(_approved);

  @override
  Future<List<HandoverHistoryItem>> fetchHandoverHistory() async =>
      List<HandoverHistoryItem>.from(_history);

  @override
  Future<String> completeHandover({
    required String claimId,
    required String receiverName,
    required String receiverNim,
    String? notes,
  }) async {
    final idx = _approved.indexWhere((e) => e.claim.id == claimId);
    if (idx == -1) {
      throw const HandoverFailure(
        'Klaim tidak ditemukan atau sudah pernah diserahkan.',
      );
    }

    final item = _approved.removeAt(idx);
    final newId = 'preview-handover-${DateTime.now().millisecondsSinceEpoch}';
    _history.insert(
      0,
      HandoverHistoryItem(
        handover: HandoverModel(
          id: newId,
          claimId: item.claim.id,
          foundReportId: item.claim.foundReportId,
          adminId: 'preview-admin',
          receiverName: receiverName.trim(),
          receiverNim: receiverNim.trim(),
          handedOverAt: DateTime.now(),
          notes: (notes ?? '').trim().isEmpty ? null : notes!.trim(),
        ),
        itemTitle: item.itemTitle,
        itemCategory: item.itemCategory,
        adminName: 'Petugas Pos Kampus',
        itemPhotoUrl: item.itemPhotoUrl,
      ),
    );
    return newId;
  }
}
