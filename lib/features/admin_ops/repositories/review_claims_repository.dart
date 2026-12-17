import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/claim_model.dart';
import '../../../core/services/supabase_service.dart';

/// Exception khusus alur pemeriksaan klaim admin (Layar 14).
class ReviewClaimsFailure implements Exception {
  const ReviewClaimsFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Item antrean Pemeriksaan Klaim Admin (Layar 14) lengkap dengan ciri rahasia penemu,
/// jawaban & bukti susulan pengaju, serta signed URL foto bukti privat.
class ReviewClaimItem {
  const ReviewClaimItem({
    required this.claim,
    required this.itemTitle,
    required this.itemCategory,
    required this.itemAreaName,
    required this.secretClue,
    required this.claimantName,
    required this.claimantNim,
    this.itemEventDate,
    this.itemPublicPhotoUrl,
    this.finderOriginalPhotoSignedUrl,
    this.initialProofSignedUrl,
    this.additionalProofSignedUrl,
  });

  final ClaimModel claim;
  final String itemTitle;
  final String itemCategory;
  final String itemAreaName;
  final DateTime? itemEventDate;
  final String? itemPublicPhotoUrl;
  final String secretClue;
  final String? finderOriginalPhotoSignedUrl;
  final String claimantName;
  final String claimantNim;
  final String? initialProofSignedUrl;
  final String? additionalProofSignedUrl;

  /// Sesuai RPC `request_more_claim_proof`: permintaan bukti tambahan hanya diizinkan
  /// saat status `pending` dan maksimal 1 kali per klaim (`additionalProofSubmittedAt == null`).
  bool get canRequestMoreProof =>
      claim.status == 'pending' && claim.additionalProofSubmittedAt == null;

  bool get hasClaimantProofPhoto =>
      (claim.proofPhotoUrl?.trim().isNotEmpty ?? false) ||
      (claim.additionalProofPhotoUrl?.trim().isNotEmpty ?? false);
}

/// Kontrak abstrak operasional Pemeriksaan Klaim Admin (T14) agar mudah diuji dengan Fake Repository.
abstract class ReviewClaimsRepository {
  Future<List<ReviewClaimItem>> fetchReviewQueue();

  /// Memanggil RPC atomik `approve_claim_exclusively` untuk menyetujui 1 klaim,
  /// membuat `pickup_code` unik, otomatis menolak klaim lain, dan ubah status barang ke `claimed`.
  Future<String> approveClaimExclusively({
    required String claimId,
    String? adminNote,
  });

  /// Memanggil RPC `request_more_claim_proof` (maks. 1 kali per klaim).
  Future<void> requestMoreProof({
    required String claimId,
    required String adminNote,
  });

  /// Menolak klaim dengan alasan yang jelas agar tampil di Aktivitas Saya pengaju.
  Future<void> rejectClaim({
    required String claimId,
    required String reason,
  });
}

/// Implementasi nyata Layar 14 memakai Supabase query, signed URL `private-evidence`,
/// dan RPC atomik `approve_claim_exclusively` serta `request_more_claim_proof`.
class SupabaseReviewClaimsRepository implements ReviewClaimsRepository {
  const SupabaseReviewClaimsRepository();

  @override
  Future<List<ReviewClaimItem>> fetchReviewQueue() async {
    if (!SupabaseService.isInitialized) {
      throw const ReviewClaimsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      final raw = await client
          .from('claims')
          .select(
            '*, '
            'claimant:profiles!claims_claimant_id_fkey(full_name, nim), '
            'found_report:reports!claims_found_report_id_fkey('
            'title, category, area_name, event_date, public_photo_url, '
            'private_details:report_private_details(secret_clue, original_photo_url))',
          )
          .inFilter('status', <String>['pending', 'need_more_proof'])
          .order('created_at', ascending: true);

      final items = <ReviewClaimItem>[];
      for (final entry in raw as List<dynamic>) {
        final map = entry as Map<String, dynamic>;
        final claim = ClaimModel.fromJson(map);
        final claimant = map['claimant'] as Map<String, dynamic>?;
        final foundReport = map['found_report'] as Map<String, dynamic>?;
        final privateRaw = foundReport?['private_details'];

        Map<String, dynamic>? privateMap;
        if (privateRaw is Map<String, dynamic>) {
          privateMap = privateRaw;
        } else if (privateRaw is List && privateRaw.isNotEmpty) {
          privateMap = privateRaw.first as Map<String, dynamic>?;
        }

        final finderOriginalPath = privateMap?['original_photo_url'] as String?;
        final eventDateRaw = foundReport?['event_date'] as String?;

        final signedUrls = await Future.wait<String?>(<Future<String?>>[
          _resolvePrivateSignedUrl(client, finderOriginalPath),
          _resolvePrivateSignedUrl(client, claim.proofPhotoUrl),
          _resolvePrivateSignedUrl(client, claim.additionalProofPhotoUrl),
        ]);

        items.add(
          ReviewClaimItem(
            claim: claim,
            itemTitle: (foundReport?['title'] as String?) ?? 'Barang Temuan',
            itemCategory: (foundReport?['category'] as String?) ?? 'Lainnya',
            itemAreaName: (foundReport?['area_name'] as String?) ?? '-',
            itemEventDate:
                eventDateRaw != null ? DateTime.tryParse(eventDateRaw) : null,
            itemPublicPhotoUrl: foundReport?['public_photo_url'] as String?,
            secretClue: (privateMap?['secret_clue'] as String?) ?? '-',
            finderOriginalPhotoSignedUrl: signedUrls[0],
            claimantName: (claimant?['full_name'] as String?) ?? 'Mahasiswa',
            claimantNim: (claimant?['nim'] as String?) ?? '-',
            initialProofSignedUrl: signedUrls[1],
            additionalProofSignedUrl: signedUrls[2],
          ),
        );
      }

      return items;
    } on PostgrestException catch (e) {
      throw ReviewClaimsFailure(
        'Gagal memuat antrean pemeriksaan klaim: ${e.message}',
      );
    } on SocketException {
      throw const ReviewClaimsFailure(
        'Tidak ada koneksi internet. Periksa jaringan lalu coba lagi.',
      );
    } on TimeoutException {
      throw const ReviewClaimsFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ReviewClaimsFailure(
        'Gagal memuat antrean pemeriksaan klaim. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<String> approveClaimExclusively({
    required String claimId,
    String? adminNote,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ReviewClaimsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final trimmedNote = adminNote?.trim();
    try {
      final result = await SupabaseService.client.rpc(
        'approve_claim_exclusively',
        params: <String, dynamic>{
          'p_claim_id': claimId.trim(),
          'p_admin_note':
              (trimmedNote != null && trimmedNote.isNotEmpty)
                  ? trimmedNote
                  : null,
        },
      );
      return (result as String?) ?? '-';
    } on PostgrestException catch (e) {
      throw ReviewClaimsFailure('Gagal menyetujui klaim: ${e.message}');
    } on SocketException {
      throw const ReviewClaimsFailure(
        'Tidak ada koneksi internet saat menyetujui klaim.',
      );
    } catch (_) {
      throw const ReviewClaimsFailure(
        'Terjadi kendala saat menyetujui klaim. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<void> requestMoreProof({
    required String claimId,
    required String adminNote,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ReviewClaimsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    try {
      await SupabaseService.client.rpc(
        'request_more_claim_proof',
        params: <String, dynamic>{
          'p_claim_id': claimId.trim(),
          'p_admin_note': adminNote.trim(),
        },
      );
    } on PostgrestException catch (e) {
      throw ReviewClaimsFailure(
        'Gagal meminta bukti tambahan: ${e.message}',
      );
    } on SocketException {
      throw const ReviewClaimsFailure(
        'Tidak ada koneksi internet saat meminta bukti tambahan.',
      );
    } catch (_) {
      throw const ReviewClaimsFailure(
        'Terjadi kendala saat meminta bukti tambahan. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<void> rejectClaim({
    required String claimId,
    required String reason,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ReviewClaimsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    try {
      final updated = await SupabaseService.client
          .from('claims')
          .update(<String, dynamic>{
            'status': 'rejected',
            'admin_note': reason.trim(),
          })
          .eq('id', claimId.trim())
          .inFilter('status', <String>['pending', 'need_more_proof'])
          .select('id')
          .maybeSingle();

      if (updated == null) {
        throw const ReviewClaimsFailure(
          'Klaim tidak ditemukan atau sudah diproses sebelumnya.',
        );
      }
    } on ReviewClaimsFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ReviewClaimsFailure('Gagal menolak klaim: ${e.message}');
    } on SocketException {
      throw const ReviewClaimsFailure(
        'Tidak ada koneksi internet saat menolak klaim.',
      );
    } catch (_) {
      throw const ReviewClaimsFailure(
        'Terjadi kendala saat menolak klaim. Silakan coba lagi.',
      );
    }
  }

  Future<String?> _resolvePrivateSignedUrl(
    SupabaseClient client,
    String? storagePath,
  ) async {
    final trimmed = storagePath?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    try {
      return await client.storage
          .from(CampusConstants.privateEvidenceBucket)
          .createSignedUrl(trimmed, 3600);
    } catch (_) {
      return null;
    }
  }
}
