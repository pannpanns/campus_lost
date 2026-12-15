import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/local_draft_model.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/local_db_service.dart';
import '../../../core/services/supabase_service.dart';

/// Exception khusus proses pembuatan laporan & draf agar UI dapat membedakan
/// kegagalan koneksi (tawarkan simpan ke SQLite) dengan kesalahan validasi/server.
class ReportFailure implements Exception {
  const ReportFailure(
    this.message, {
    this.isNetworkError = false,
  });

  final String message;
  final bool isNetworkError;

  @override
  String toString() => message;
}

/// Payload input form Lapor Kehilangan (Layar 04) untuk kirim ke Supabase atau simpan SQLite.
class LostReportInput {
  const LostReportInput({
    required this.clientDraftId,
    required this.userId,
    required this.category,
    required this.title,
    required this.publicDescription,
    required this.areaName,
    required this.eventDate,
    this.latitude,
    this.longitude,
    this.localPhotoPath,
  });

  final String clientDraftId;
  final String userId;
  final String category;
  final String title;
  final String publicDescription;
  final String areaName;
  final double? latitude;
  final double? longitude;
  final DateTime eventDate;
  final String? localPhotoPath;
}

/// Payload input form Lapor Temuan (Layar 05) dengan ciri rahasia & foto asli privat.
class FoundReportInput {
  const FoundReportInput({
    required this.clientDraftId,
    required this.userId,
    required this.category,
    required this.title,
    required this.publicDescription,
    required this.secretClue,
    required this.areaName,
    required this.eventDate,
    this.latitude,
    this.longitude,
    this.localPhotoPath,
  });

  final String clientDraftId;
  final String userId;
  final String category;
  final String title;
  final String publicDescription;
  final String secretClue;
  final String areaName;
  final double? latitude;
  final double? longitude;
  final DateTime eventDate;
  final String? localPhotoPath;
}

/// Kontrak abstrak Lapor Kehilangan & Lapor Temuan agar mudah diuji menggunakan Fake Repository.
abstract class ReportRepository {
  Future<ReportModel> submitLostReport(LostReportInput input);

  Future<LocalDraftModel> saveLostDraft(LostReportInput input);

  Future<ReportModel> submitFoundReport(FoundReportInput input);

  Future<LocalDraftModel> saveFoundDraft(FoundReportInput input);
}

/// Implementasi nyata Lapor Kehilangan menggunakan Supabase (Storage + tabel `reports`)
/// dan SQLite lokal (`local_drafts`).
class SupabaseReportRepository implements ReportRepository {
  const SupabaseReportRepository();

  @override
  Future<ReportModel> submitLostReport(LostReportInput input) async {
    if (!SupabaseService.isInitialized) {
      throw const ReportFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=..., '
        'atau simpan laporan ini sebagai draf lokal.',
        isNetworkError: true,
      );
    }

    final client = SupabaseService.client;
    try {
      String? publicPhotoUrl;
      final photoPath = input.localPhotoPath?.trim();
      if (photoPath != null && photoPath.isNotEmpty) {
        final photoFile = File(photoPath);
        if (photoFile.existsSync()) {
          final ext = p.extension(photoFile.path).isNotEmpty
              ? p.extension(photoFile.path)
              : '.jpg';
          final storagePath = 'lost/${input.userId}/${input.clientDraftId}$ext';
          await client.storage.from(CampusConstants.publicPhotoBucket).upload(
                storagePath,
                photoFile,
                fileOptions: const FileOptions(upsert: true),
              );
          publicPhotoUrl = client.storage
              .from(CampusConstants.publicPhotoBucket)
              .getPublicUrl(storagePath);
        }
      }

      final payload = <String, dynamic>{
        'client_draft_id': input.clientDraftId.trim(),
        'user_id': input.userId.trim(),
        'type': 'lost',
        'category': input.category.trim(),
        'title': input.title.trim(),
        'public_description': input.publicDescription.trim(),
        'area_name': input.areaName.trim(),
        'latitude': input.latitude,
        'longitude': input.longitude,
        'event_date': _formatIsoDate(input.eventDate),
        'public_photo_url': publicPhotoUrl,
        'status': 'open',
      };

      final inserted = await client
          .from('reports')
          .insert(payload)
          .select()
          .single();

      await _markLocalDraftSentIfExists(input.clientDraftId);
      return ReportModel.fromJson(inserted);
    } on ReportFailure {
      rethrow;
    } on PostgrestException catch (e) {
      // Idempotency: jika client_draft_id sudah pernah tersimpan di server, ambil barisnya.
      if (e.code == '23505') {
        final existing = await client
            .from('reports')
            .select()
            .eq('client_draft_id', input.clientDraftId.trim())
            .eq('user_id', input.userId.trim())
            .maybeSingle();
        if (existing != null) {
          await _markLocalDraftSentIfExists(input.clientDraftId);
          return ReportModel.fromJson(existing);
        }
      }

      if (_looksLikeNetworkError(e.message)) {
        throw const ReportFailure(
          'Koneksi ke server bermasalah. Simpan laporan ke draf lokal agar data tidak hilang.',
          isNetworkError: true,
        );
      }
      throw ReportFailure(
        'Gagal menyimpan laporan kehilangan: ${e.message}',
      );
    } on StorageException catch (e) {
      if (_looksLikeNetworkError(e.message)) {
        throw const ReportFailure(
          'Gagal mengunggah foto karena koneksi terputus. Simpan laporan ke draf lokal.',
          isNetworkError: true,
        );
      }
      throw ReportFailure('Gagal mengunggah foto barang: ${e.message}');
    } on SocketException {
      throw const ReportFailure(
        'Tidak ada koneksi internet. Simpan laporan ke draf lokal untuk dikirim nanti.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const ReportFailure(
        'Koneksi ke server habis waktu. Simpan laporan ke draf lokal agar aman.',
        isNetworkError: true,
      );
    } catch (e) {
      if (_looksLikeNetworkError(e.toString())) {
        throw const ReportFailure(
          'Koneksi internet terputus. Simpan laporan ke draf lokal untuk dikirim nanti.',
          isNetworkError: true,
        );
      }
      throw const ReportFailure(
        'Terjadi kendala saat mengirim laporan. Silakan coba lagi atau simpan ke draf.',
        isNetworkError: true,
      );
    }
  }

  @override
  Future<LocalDraftModel> saveLostDraft(LostReportInput input) async {
    try {
      final db = await LocalDbService.instance.database;
      final draft = LocalDraftModel(
        clientDraftId: input.clientDraftId.trim(),
        userId: input.userId.trim(),
        type: 'lost',
        category: input.category.trim(),
        title: input.title.trim(),
        publicDescription: input.publicDescription.trim(),
        secretClue: null,
        areaName: input.areaName.trim(),
        latitude: input.latitude,
        longitude: input.longitude,
        eventDate: input.eventDate,
        localPhotoPath: input.localPhotoPath,
        syncStatus: 'draft',
        updatedAt: DateTime.now(),
      );

      await db.insert(
        LocalDbService.tableLocalDrafts,
        draft.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return draft;
    } catch (_) {
      throw const ReportFailure(
        'Gagal menyimpan draf ke penyimpanan lokal perangkat.',
      );
    }
  }

  @override
  Future<ReportModel> submitFoundReport(FoundReportInput input) async {
    if (!SupabaseService.isInitialized) {
      throw const ReportFailure(
        'Konfigurasi Supabase belum diset. Jalankan aplikasi dengan '
        '--dart-define=SUPABASE_URL=... dan --dart-define=SUPABASE_ANON_KEY=..., '
        'atau simpan laporan ke draf lokal.',
        isNetworkError: true,
      );
    }

    final photoPath = input.localPhotoPath?.trim();
    if (photoPath == null || photoPath.isEmpty) {
      throw const ReportFailure('Foto asli barang temuan wajib dilampirkan.');
    }

    final photoFile = File(photoPath);
    if (!photoFile.existsSync()) {
      throw const ReportFailure(
        'File foto asli tidak ditemukan di perangkat. Silakan ambil foto ulang.',
      );
    }

    final client = SupabaseService.client;
    try {
      final ext = p.extension(photoFile.path).isNotEmpty
          ? p.extension(photoFile.path)
          : '.jpg';
      // Wajib masuk bucket privat sejak awal: private-evidence/found/<user_id>/...
      final storagePath = 'found/${input.userId.trim()}/${input.clientDraftId.trim()}$ext';
      await client.storage.from(CampusConstants.privateEvidenceBucket).upload(
            storagePath,
            photoFile,
            fileOptions: const FileOptions(upsert: true),
          );

      final reportId = await client.rpc(
        'create_found_report_with_secret',
        params: <String, dynamic>{
          'p_client_draft_id': input.clientDraftId.trim(),
          'p_category': input.category.trim(),
          'p_title': input.title.trim(),
          'p_public_description': input.publicDescription.trim(),
          'p_area_name': input.areaName.trim(),
          'p_latitude': input.latitude,
          'p_longitude': input.longitude,
          'p_event_date': _formatIsoDate(input.eventDate),
          'p_secret_clue': input.secretClue.trim(),
          'p_original_photo_url': storagePath,
        },
      ) as String;

      await _markLocalDraftSentIfExists(input.clientDraftId);

      final row = await client
          .from('reports')
          .select()
          .eq('id', reportId)
          .maybeSingle();

      if (row != null) {
        return ReportModel.fromJson(row);
      }

      return ReportModel(
        id: reportId,
        clientDraftId: input.clientDraftId.trim(),
        userId: input.userId.trim(),
        type: 'found',
        category: input.category.trim(),
        title: input.title.trim(),
        publicDescription: input.publicDescription.trim(),
        areaName: input.areaName.trim(),
        latitude: input.latitude,
        longitude: input.longitude,
        eventDate: input.eventDate,
        publicPhotoUrl: null,
        status: 'pending_pos',
      );
    } on ReportFailure {
      rethrow;
    } on PostgrestException catch (e) {
      if (_looksLikeNetworkError(e.message)) {
        throw const ReportFailure(
          'Koneksi ke server bermasalah. Laporan temuan & foto disimpan aman ke draf lokal.',
          isNetworkError: true,
        );
      }
      throw ReportFailure(
        'Gagal menyimpan laporan temuan: ${e.message}',
      );
    } on StorageException catch (e) {
      if (_looksLikeNetworkError(e.message)) {
        throw const ReportFailure(
          'Gagal mengunggah foto ke bucket privat karena koneksi terputus.',
          isNetworkError: true,
        );
      }
      throw ReportFailure('Gagal mengunggah foto asli temuan: ${e.message}');
    } on SocketException {
      throw const ReportFailure(
        'Tidak ada koneksi internet. Laporan temuan disimpan aman ke draf lokal.',
        isNetworkError: true,
      );
    } on TimeoutException {
      throw const ReportFailure(
        'Koneksi ke server habis waktu. Laporan temuan disimpan aman ke draf lokal.',
        isNetworkError: true,
      );
    } catch (e) {
      if (_looksLikeNetworkError(e.toString())) {
        throw const ReportFailure(
          'Koneksi internet terputus. Laporan temuan disimpan aman ke draf lokal.',
          isNetworkError: true,
        );
      }
      throw const ReportFailure(
        'Terjadi kendala saat mengirim laporan temuan. Data diamankan ke draf lokal.',
        isNetworkError: true,
      );
    }
  }

  @override
  Future<LocalDraftModel> saveFoundDraft(FoundReportInput input) async {
    try {
      final db = await LocalDbService.instance.database;
      final draft = LocalDraftModel(
        clientDraftId: input.clientDraftId.trim(),
        userId: input.userId.trim(),
        type: 'found',
        category: input.category.trim(),
        title: input.title.trim(),
        publicDescription: input.publicDescription.trim(),
        secretClue: input.secretClue.trim(),
        areaName: input.areaName.trim(),
        latitude: input.latitude,
        longitude: input.longitude,
        eventDate: input.eventDate,
        localPhotoPath: input.localPhotoPath,
        syncStatus: 'draft',
        updatedAt: DateTime.now(),
      );

      await db.insert(
        LocalDbService.tableLocalDrafts,
        draft.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return draft;
    } catch (_) {
      throw const ReportFailure(
        'Gagal menyimpan draf temuan ke penyimpanan lokal perangkat.',
      );
    }
  }

  Future<void> _markLocalDraftSentIfExists(String clientDraftId) async {
    try {
      final db = await LocalDbService.instance.database;
      await db.update(
        LocalDbService.tableLocalDrafts,
        <String, Object?>{
          'sync_status': 'sent',
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'client_draft_id = ?',
        whereArgs: <Object?>[clientDraftId.trim()],
      );
    } catch (_) {
      // Abaikan bila belum ada draf lokal untuk client_draft_id ini.
    }
  }

  String _formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  bool _looksLikeNetworkError(String raw) {
    final lower = raw.toLowerCase();
    return lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection') ||
        lower.contains('timeout') ||
        lower.contains('timed out') ||
        lower.contains('clientexception');
  }
}
