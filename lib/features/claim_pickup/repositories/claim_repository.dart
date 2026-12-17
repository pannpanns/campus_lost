import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/claim_model.dart';
import '../../../core/models/handover_model.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/supabase_service.dart';

/// Exception khusus alur pengajuan klaim agar pesan error jelas di UI.
class ClaimFailure implements Exception {
  const ClaimFailure(
    this.message, {
    this.isDuplicate = false,
  });

  final String message;
  final bool isDuplicate;

  @override
  String toString() => message;
}

/// Payload input form Ajukan Klaim (Layar 10).
class SubmitClaimInput {
  const SubmitClaimInput({
    required this.foundReportId,
    required this.claimantId,
    required this.claimedClue,
    this.lostReportId,
    this.localPhotoPath,
  });

  final String foundReportId;
  final String claimantId;
  final String claimedClue;
  final String? lostReportId;
  final String? localPhotoPath;
}

/// Payload input bukti susulan (Layar 11) saat status klaim `need_more_proof`.
class AdditionalProofInput {
  const AdditionalProofInput({
    required this.claimId,
    required this.claimantId,
    this.additionalNote,
    this.localPhotoPath,
  });

  final String claimId;
  final String claimantId;
  final String? additionalNote;
  final String? localPhotoPath;
}

/// Data lengkap Detail Klaim (Layar 11) termasuk info barang temuan dan signed URL foto privat.
class ClaimDetailData {
  const ClaimDetailData({
    required this.claim,
    required this.itemTitle,
    required this.itemCategory,
    required this.itemAreaName,
    this.itemEventDate,
    this.itemPublicPhotoUrl,
    this.initialProofSignedUrl,
    this.additionalProofSignedUrl,
  });

  final ClaimModel claim;
  final String itemTitle;
  final String itemCategory;
  final String itemAreaName;
  final DateTime? itemEventDate;
  final String? itemPublicPhotoUrl;
  final String? initialProofSignedUrl;
  final String? additionalProofSignedUrl;
}

/// Data lengkap Pengambilan Saya (Layar 12) untuk status `approved` (kode ambil & info pos)
/// maupun `completed` (bukti serah terima dari tabel `handovers`).
class PickupInfoData {
  const PickupInfoData({
    required this.claim,
    required this.itemTitle,
    required this.itemCategory,
    required this.itemAreaName,
    this.itemEventDate,
    this.itemPublicPhotoUrl,
    this.handover,
    this.adminName,
  });

  final ClaimModel claim;
  final String itemTitle;
  final String itemCategory;
  final String itemAreaName;
  final DateTime? itemEventDate;
  final String? itemPublicPhotoUrl;
  final HandoverModel? handover;
  final String? adminName;
}

/// Kontrak abstrak repositori klaim mahasiswa (T10–T12) agar mudah diuji dengan Fake Repository.
abstract class ClaimRepository {
  /// Mengecek apakah mahasiswa sudah pernah mengajukan klaim pada barang temuan ini.
  Future<ClaimModel?> fetchExistingClaimForItem({
    required String foundReportId,
    required String claimantId,
  });

  /// Mengambil daftar laporan kehilangan berstatus `open` milik pengaju sendiri
  /// untuk ditautkan secara opsional pada `claims.lost_report_id`.
  Future<List<ReportModel>> fetchMyOpenLostReports(String claimantId);

  /// Mengunggah foto bukti opsional ke bucket privat `private-evidence/claims/<claimant_id>/`
  /// lalu menyimpan baris klaim baru ke tabel `claims`.
  Future<ClaimModel> submitClaim(SubmitClaimInput input);

  /// Mengambil detail satu klaim lengkap dengan ringkasan barang temuan dan signed URL bukti privat.
  Future<ClaimDetailData?> fetchClaimDetail(String claimId);

  /// Mengunggah foto bukti susulan (opsional) ke bucket privat lalu memanggil RPC atomik
  /// `submit_additional_claim_proof` tanpa mengubah bukti/jawaban awal.
  Future<ClaimDetailData> submitAdditionalProof(AdditionalProofInput input);

  /// Mengambil informasi pengambilan (Layar 12) termasuk kode ambil dan data serah terima (`handovers`).
  Future<PickupInfoData?> fetchPickupInfo(String claimId);
}

/// Implementasi nyata repositori klaim menggunakan Supabase Database & Private Storage.
class SupabaseClaimRepository implements ClaimRepository {
  const SupabaseClaimRepository();

  static const Uuid _uuid = Uuid();

  @override
  Future<ClaimModel?> fetchExistingClaimForItem({
    required String foundReportId,
    required String claimantId,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ClaimFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=....',
      );
    }

    try {
      final row = await SupabaseService.client
          .from('claims')
          .select()
          .eq('found_report_id', foundReportId.trim())
          .eq('claimant_id', claimantId.trim())
          .maybeSingle();

      if (row == null) {
        return null;
      }
      return ClaimModel.fromJson(row);
    } on PostgrestException catch (e) {
      throw ClaimFailure('Gagal memeriksa status klaim sebelumnya: ${e.message}');
    } on SocketException {
      throw const ClaimFailure(
        'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
      );
    } on TimeoutException {
      throw const ClaimFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ClaimFailure(
        'Gagal memeriksa riwayat klaim untuk barang ini. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<List<ReportModel>> fetchMyOpenLostReports(String claimantId) async {
    if (!SupabaseService.isInitialized) {
      throw const ClaimFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=....',
      );
    }

    try {
      final rows = await SupabaseService.client
          .from('reports')
          .select()
          .eq('user_id', claimantId.trim())
          .eq('type', 'lost')
          .eq('status', 'open')
          .order('event_date', ascending: false)
          .order('created_at', ascending: false);

      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(ReportModel.fromJson)
          .toList();
    } on PostgrestException catch (e) {
      throw ClaimFailure('Gagal memuat laporan kehilangan aktif: ${e.message}');
    } on SocketException {
      throw const ClaimFailure(
        'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
      );
    } on TimeoutException {
      throw const ClaimFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ClaimFailure(
        'Gagal memuat daftar laporan kehilanganmu. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<ClaimModel> submitClaim(SubmitClaimInput input) async {
    if (!SupabaseService.isInitialized) {
      throw const ClaimFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=....',
      );
    }

    final client = SupabaseService.client;
    final trimmedClaimantId = input.claimantId.trim();
    final trimmedFoundId = input.foundReportId.trim();
    final trimmedClue = input.claimedClue.trim();
    final trimmedLostId = input.lostReportId?.trim();

    try {
      String? proofStoragePath;
      final localPhotoPath = input.localPhotoPath?.trim();
      if (localPhotoPath != null && localPhotoPath.isNotEmpty) {
        final photoFile = File(localPhotoPath);
        if (!photoFile.existsSync()) {
          throw const ClaimFailure(
            'File foto bukti tidak ditemukan di perangkat. Pilih ulang foto atau kirim tanpa foto.',
          );
        }

        final ext = p.extension(photoFile.path).isNotEmpty
            ? p.extension(photoFile.path)
            : '.jpg';
        // Wajib masuk bucket privat: private-evidence/claims/<claimant_id>/...
        final storagePath = 'claims/$trimmedClaimantId/${_uuid.v4()}$ext';
        await client.storage
            .from(CampusConstants.privateEvidenceBucket)
            .upload(
              storagePath,
              photoFile,
              fileOptions: const FileOptions(upsert: false),
            );
        proofStoragePath = storagePath;
      }

      final payload = <String, dynamic>{
        'found_report_id': trimmedFoundId,
        'claimant_id': trimmedClaimantId,
        'claimed_clue': trimmedClue,
        'status': 'pending',
        if (trimmedLostId != null && trimmedLostId.isNotEmpty)
          'lost_report_id': trimmedLostId,
        'proof_photo_url': ?proofStoragePath,
      };

      final inserted = await client
          .from('claims')
          .insert(payload)
          .select()
          .single();

      return ClaimModel.fromJson(inserted);
    } on ClaimFailure {
      rethrow;
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw const ClaimFailure(
          'Kamu sudah pernah mengajukan klaim untuk barang ini. '
          'Setiap barang hanya dapat diklaim satu kali.',
          isDuplicate: true,
        );
      }
      if (e.code == '42501') {
        throw const ClaimFailure(
          'Klaim ditolak oleh aturan keamanan. Pastikan barang masih tayang, '
          'bukan laporan temuanmu sendiri, dan laporan kehilangan tertaut masih aktif.',
        );
      }
      throw ClaimFailure('Gagal mengirim klaim: ${e.message}');
    } on StorageException catch (e) {
      throw ClaimFailure('Gagal mengunggah bukti foto ke penyimpanan privat: ${e.message}');
    } on SocketException {
      throw const ClaimFailure(
        'Tidak ada koneksi internet. Sambungkan jaringan lalu coba kirim ulang.',
      );
    } on TimeoutException {
      throw const ClaimFailure(
        'Koneksi ke server habis waktu. Silakan coba kirim ulang.',
      );
    } catch (_) {
      throw const ClaimFailure(
        'Terjadi kendala saat mengirim klaim. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<ClaimDetailData?> fetchClaimDetail(String claimId) async {
    if (!SupabaseService.isInitialized) {
      throw const ClaimFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=....',
      );
    }

    final client = SupabaseService.client;
    try {
      final row = await client
          .from('claims')
          .select(
            '*, found_report:reports!claims_found_report_id_fkey('
            'title, category, area_name, event_date, public_photo_url)',
          )
          .eq('id', claimId.trim())
          .maybeSingle();

      if (row == null) {
        return null;
      }

      final claim = ClaimModel.fromJson(row);
      final foundReport = row['found_report'] as Map<String, dynamic>?;

      final initialSignedUrl = await _resolvePrivateSignedUrl(
        client,
        claim.proofPhotoUrl,
      );
      final additionalSignedUrl = await _resolvePrivateSignedUrl(
        client,
        claim.additionalProofPhotoUrl,
      );

      final eventDateRaw = foundReport?['event_date'] as String?;

      return ClaimDetailData(
        claim: claim,
        itemTitle: (foundReport?['title'] as String?) ?? 'Barang Temuan',
        itemCategory: (foundReport?['category'] as String?) ?? 'Lainnya',
        itemAreaName: (foundReport?['area_name'] as String?) ?? '-',
        itemEventDate:
            eventDateRaw != null ? DateTime.tryParse(eventDateRaw) : null,
        itemPublicPhotoUrl: foundReport?['public_photo_url'] as String?,
        initialProofSignedUrl: initialSignedUrl,
        additionalProofSignedUrl: additionalSignedUrl,
      );
    } on PostgrestException catch (e) {
      throw ClaimFailure('Gagal memuat detail klaim: ${e.message}');
    } on SocketException {
      throw const ClaimFailure(
        'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
      );
    } on TimeoutException {
      throw const ClaimFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ClaimFailure(
        'Gagal memuat detail klaim. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<ClaimDetailData> submitAdditionalProof(
    AdditionalProofInput input,
  ) async {
    if (!SupabaseService.isInitialized) {
      throw const ClaimFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=....',
      );
    }

    final client = SupabaseService.client;
    final trimmedClaimId = input.claimId.trim();
    final trimmedClaimantId = input.claimantId.trim();
    final trimmedNote = input.additionalNote?.trim();
    final effectiveNote =
        (trimmedNote != null && trimmedNote.isNotEmpty) ? trimmedNote : null;
    final localPhotoPath = input.localPhotoPath?.trim();

    if (effectiveNote == null &&
        (localPhotoPath == null || localPhotoPath.isEmpty)) {
      throw const ClaimFailure(
        'Isi catatan tambahan atau unggah foto bukti susulan.',
      );
    }

    try {
      String? additionalStoragePath;
      if (localPhotoPath != null && localPhotoPath.isNotEmpty) {
        final photoFile = File(localPhotoPath);
        if (!photoFile.existsSync()) {
          throw const ClaimFailure(
            'File foto bukti susulan tidak ditemukan. Silakan pilih ulang foto.',
          );
        }

        final ext = p.extension(photoFile.path).isNotEmpty
            ? p.extension(photoFile.path)
            : '.jpg';
        final storagePath =
            'claims/$trimmedClaimantId/additional_${_uuid.v4()}$ext';
        await client.storage
            .from(CampusConstants.privateEvidenceBucket)
            .upload(
              storagePath,
              photoFile,
              fileOptions: const FileOptions(upsert: false),
            );
        additionalStoragePath = storagePath;
      }

      // Wajib lewat RPC atomik agar bukti awal (claimed_clue & proof_photo_url) tidak pernah diubah.
      await client.rpc(
        'submit_additional_claim_proof',
        params: <String, dynamic>{
          'p_claim_id': trimmedClaimId,
          'p_additional_note': effectiveNote,
          'p_additional_proof_photo_url': additionalStoragePath,
        },
      );

      final refreshed = await fetchClaimDetail(trimmedClaimId);
      if (refreshed == null) {
        throw const ClaimFailure(
          'Bukti tambahan berhasil dikirim, tetapi gagal memuat ulang detail klaim.',
        );
      }
      return refreshed;
    } on ClaimFailure {
      rethrow;
    } on PostgrestException catch (e) {
      throw ClaimFailure('Gagal mengirim bukti tambahan: ${e.message}');
    } on StorageException catch (e) {
      throw ClaimFailure(
        'Gagal mengunggah foto bukti susulan ke penyimpanan privat: ${e.message}',
      );
    } on SocketException {
      throw const ClaimFailure(
        'Tidak ada koneksi internet. Sambungkan jaringan lalu coba kirim ulang.',
      );
    } on TimeoutException {
      throw const ClaimFailure(
        'Koneksi ke server habis waktu. Silakan coba kirim ulang.',
      );
    } catch (_) {
      throw const ClaimFailure(
        'Terjadi kendala saat mengirim bukti tambahan. Silakan coba lagi.',
      );
    }
  }

  @override
  Future<PickupInfoData?> fetchPickupInfo(String claimId) async {
    if (!SupabaseService.isInitialized) {
      throw const ClaimFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=....',
      );
    }

    final client = SupabaseService.client;
    try {
      final row = await client
          .from('claims')
          .select(
            '*, found_report:reports!claims_found_report_id_fkey('
            'title, category, area_name, event_date, public_photo_url)',
          )
          .eq('id', claimId.trim())
          .maybeSingle();

      if (row == null) {
        return null;
      }

      final claim = ClaimModel.fromJson(row);
      final foundReport = row['found_report'] as Map<String, dynamic>?;
      final eventDateRaw = foundReport?['event_date'] as String?;

      HandoverModel? handover;
      String? adminName;
      if (claim.isCompleted) {
        final handoverRow = await client
            .from('handovers')
            .select(
              '*, admin:profiles!handovers_admin_id_fkey(full_name)',
            )
            .eq('claim_id', claim.id)
            .maybeSingle();

        if (handoverRow != null) {
          handover = HandoverModel.fromJson(handoverRow);
          final adminMap = handoverRow['admin'] as Map<String, dynamic>?;
          final rawAdminName = (adminMap?['full_name'] as String?)?.trim();
          adminName = (rawAdminName != null && rawAdminName.isNotEmpty)
              ? rawAdminName
              : 'Petugas Pos Kampus';
        }
      }

      return PickupInfoData(
        claim: claim,
        itemTitle: (foundReport?['title'] as String?) ?? 'Barang Temuan',
        itemCategory: (foundReport?['category'] as String?) ?? 'Lainnya',
        itemAreaName: (foundReport?['area_name'] as String?) ?? '-',
        itemEventDate:
            eventDateRaw != null ? DateTime.tryParse(eventDateRaw) : null,
        itemPublicPhotoUrl: foundReport?['public_photo_url'] as String?,
        handover: handover,
        adminName: adminName,
      );
    } on PostgrestException catch (e) {
      throw ClaimFailure('Gagal memuat informasi pengambilan: ${e.message}');
    } on SocketException {
      throw const ClaimFailure(
        'Tidak ada koneksi internet. Periksa jaringanmu lalu coba lagi.',
      );
    } on TimeoutException {
      throw const ClaimFailure(
        'Koneksi ke server habis waktu. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ClaimFailure(
        'Gagal memuat informasi pengambilan. Silakan coba lagi.',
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
