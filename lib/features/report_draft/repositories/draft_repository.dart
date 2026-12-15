import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../../../core/models/local_draft_model.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/local_db_service.dart';
import 'report_repository.dart';

/// Kontrak abstrak pengelola Draf Lokal SQLite per akun (Layar 06)
/// agar mudah diuji menggunakan Fake Repository.
abstract class DraftRepository {
  Future<List<LocalDraftModel>> fetchDrafts(String userId);

  Future<void> deleteDraft({
    required String clientDraftId,
    required String userId,
  });

  Future<LocalDraftModel> replaceDraftPhoto({
    required String clientDraftId,
    required String userId,
    required String newLocalPhotoPath,
  });

  Future<ReportModel> resendDraft(
    LocalDraftModel draft, {
    bool allowLostWithoutMissingPhoto = false,
  });

  bool localFileExists(String? path);
}

/// Implementasi nyata Draf Lokal SQLite (`local_drafts` per `user_id`) +
/// kirim ulang anti-duplikat melalui `ReportRepository`.
class SupabaseDraftRepository implements DraftRepository {
  const SupabaseDraftRepository({
    ReportRepository? reportRepository,
  }) : _reportRepository = reportRepository ?? const SupabaseReportRepository();

  final ReportRepository _reportRepository;

  @override
  bool localFileExists(String? path) {
    if (path == null || path.trim().isEmpty) {
      return false;
    }
    return File(path).existsSync();
  }

  @override
  Future<List<LocalDraftModel>> fetchDrafts(String userId) async {
    final cleanUserId = userId.trim();
    if (cleanUserId.isEmpty) {
      return <LocalDraftModel>[];
    }

    try {
      final db = await LocalDbService.instance.database;
      final rows = await db.query(
        LocalDbService.tableLocalDrafts,
        where: 'user_id = ? AND sync_status != ?',
        whereArgs: <Object?>[cleanUserId, 'sent'],
        orderBy: 'updated_at DESC',
      );
      return rows.map(LocalDraftModel.fromMap).toList();
    } catch (_) {
      throw const ReportFailure(
        'Gagal membaca daftar draf lokal dari penyimpanan perangkat.',
      );
    }
  }

  @override
  Future<void> deleteDraft({
    required String clientDraftId,
    required String userId,
  }) async {
    try {
      final db = await LocalDbService.instance.database;
      await db.delete(
        LocalDbService.tableLocalDrafts,
        where: 'client_draft_id = ? AND user_id = ?',
        whereArgs: <Object?>[clientDraftId.trim(), userId.trim()],
      );
    } catch (_) {
      throw const ReportFailure(
        'Gagal menghapus draf lokal dari perangkat.',
      );
    }
  }

  @override
  Future<LocalDraftModel> replaceDraftPhoto({
    required String clientDraftId,
    required String userId,
    required String newLocalPhotoPath,
  }) async {
    try {
      final db = await LocalDbService.instance.database;
      final now = DateTime.now().toIso8601String();
      await db.update(
        LocalDbService.tableLocalDrafts,
        <String, Object?>{
          'local_photo_path': newLocalPhotoPath.trim(),
          'updated_at': now,
        },
        where: 'client_draft_id = ? AND user_id = ?',
        whereArgs: <Object?>[clientDraftId.trim(), userId.trim()],
      );

      final rows = await db.query(
        LocalDbService.tableLocalDrafts,
        where: 'client_draft_id = ? AND user_id = ?',
        whereArgs: <Object?>[clientDraftId.trim(), userId.trim()],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw const ReportFailure('Draf tidak ditemukan di penyimpanan lokal.');
      }
      return LocalDraftModel.fromMap(rows.first);
    } on ReportFailure {
      rethrow;
    } catch (_) {
      throw const ReportFailure(
        'Gagal memperbarui foto pada draf lokal.',
      );
    }
  }

  @override
  Future<ReportModel> resendDraft(
    LocalDraftModel draft, {
    bool allowLostWithoutMissingPhoto = false,
  }) async {
    final hasPhotoPath =
        draft.localPhotoPath != null && draft.localPhotoPath!.trim().isNotEmpty;
    final photoExists = localFileExists(draft.localPhotoPath);

    if (draft.isFound && !photoExists) {
      throw const ReportFailure(
        'Foto asli barang temuan tidak ditemukan. Wajib ambil atau pilih foto ulang sebelum mengirim.',
      );
    }

    if (draft.type == 'lost' &&
        hasPhotoPath &&
        !photoExists &&
        !allowLostWithoutMissingPhoto) {
      throw const ReportFailure(
        'File foto lokal tidak ditemukan. Konfirmasi apakah ingin lanjut kirim tanpa foto.',
      );
    }

    final db = await LocalDbService.instance.database;
    await _updateSyncStatus(db, draft.clientDraftId, draft.userId, 'sending');

    try {
      final ReportModel result;
      if (draft.isFound) {
        result = await _reportRepository.submitFoundReport(
          FoundReportInput(
            clientDraftId: draft.clientDraftId,
            userId: draft.userId,
            category: draft.category,
            title: draft.title,
            publicDescription: draft.publicDescription,
            secretClue: draft.secretClue ?? '',
            areaName: draft.areaName,
            latitude: draft.latitude,
            longitude: draft.longitude,
            eventDate: draft.eventDate,
            localPhotoPath: draft.localPhotoPath,
          ),
        );
      } else {
        result = await _reportRepository.submitLostReport(
          LostReportInput(
            clientDraftId: draft.clientDraftId,
            userId: draft.userId,
            category: draft.category,
            title: draft.title,
            publicDescription: draft.publicDescription,
            areaName: draft.areaName,
            latitude: draft.latitude,
            longitude: draft.longitude,
            eventDate: draft.eventDate,
            localPhotoPath: photoExists ? draft.localPhotoPath : null,
          ),
        );
      }

      // Hanya ditandai 'sent' setelah seluruh rangkaian unggah + RPC/insert berhasil lengkap.
      await _updateSyncStatus(db, draft.clientDraftId, draft.userId, 'sent');
      return result;
    } catch (e) {
      await _updateSyncStatus(db, draft.clientDraftId, draft.userId, 'draft');
      rethrow;
    }
  }

  Future<void> _updateSyncStatus(
    Database db,
    String clientDraftId,
    String userId,
    String status,
  ) async {
    await db.update(
      LocalDbService.tableLocalDrafts,
      <String, Object?>{
        'sync_status': status,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'client_draft_id = ? AND user_id = ?',
      whereArgs: <Object?>[clientDraftId.trim(), userId.trim()],
    );
  }
}
