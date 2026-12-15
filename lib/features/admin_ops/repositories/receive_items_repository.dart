import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/supabase_service.dart';

class ReceiveItemsFailure implements Exception {
  const ReceiveItemsFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Representasi barang temuan pada antrean Layar 13 (`pending_pos` & `received`)
/// lengkap dengan identitas penemu, ciri rahasia, dan signed URL foto asli.
class FoundModerationItem {
  const FoundModerationItem({
    required this.report,
    required this.finderName,
    required this.finderNim,
    required this.secretClue,
    this.originalPhotoPath,
    this.originalPhotoSignedUrl,
  });

  final ReportModel report;
  final String finderName;
  final String finderNim;
  final String secretClue;
  final String? originalPhotoPath;
  final String? originalPhotoSignedUrl;

  bool get isPendingPos => report.status == 'pending_pos';
  bool get isReceived => report.status == 'received';
}

/// Kontrak abstrak Penerimaan & Moderasi Barang (T13) agar mudah diuji dengan Fake Repository.
abstract class ReceiveItemsRepository {
  Future<List<FoundModerationItem>> fetchModerationQueue();

  Future<void> markAsReceived(String reportId);

  Future<void> publishItem({
    required FoundModerationItem item,
    required String publicDescription,
    required bool showPhotoInCatalog,
    String? replacementLocalPhotoPath,
  });

  Future<void> rejectItem({
    required String reportId,
    required String reason,
  });
}

/// Implementasi nyata Layar 13 memakai Supabase query, signed URL `private-evidence`,
/// dan moderasi foto publik ke `public-item-photos`.
class SupabaseReceiveItemsRepository implements ReceiveItemsRepository {
  const SupabaseReceiveItemsRepository();

  @override
  Future<List<FoundModerationItem>> fetchModerationQueue() async {
    if (!SupabaseService.isInitialized) {
      throw const ReceiveItemsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      final raw = await client
          .from('reports')
          .select(
            '*, '
            'finder:profiles!reports_user_id_fkey(full_name, nim), '
            'private_details:report_private_details(secret_clue, original_photo_url)',
          )
          .eq('type', 'found')
          .inFilter('status', <String>['pending_pos', 'received'])
          .order('created_at', ascending: true);

      final items = <FoundModerationItem>[];
      for (final entry in raw as List<dynamic>) {
        final map = entry as Map<String, dynamic>;
        final finder = map['finder'] as Map<String, dynamic>?;
        final privateRaw = map['private_details'];
        Map<String, dynamic>? privateMap;
        if (privateRaw is Map<String, dynamic>) {
          privateMap = privateRaw;
        } else if (privateRaw is List && privateRaw.isNotEmpty) {
          privateMap = privateRaw.first as Map<String, dynamic>?;
        }

        final originalPath =
            privateMap?['original_photo_url'] as String?;
        String? signedUrl;
        if (originalPath != null && originalPath.trim().isNotEmpty) {
          if (originalPath.startsWith('http://') ||
              originalPath.startsWith('https://')) {
            signedUrl = originalPath;
          } else {
            try {
              signedUrl = await client.storage
                  .from(CampusConstants.privateEvidenceBucket)
                  .createSignedUrl(originalPath, 3600);
            } catch (_) {
              signedUrl = null;
            }
          }
        }

        items.add(
          FoundModerationItem(
            report: ReportModel.fromJson(map),
            finderName: (finder?['full_name'] as String?) ?? 'Penemu',
            finderNim: (finder?['nim'] as String?) ?? '-',
            secretClue: (privateMap?['secret_clue'] as String?) ?? '-',
            originalPhotoPath: originalPath,
            originalPhotoSignedUrl: signedUrl,
          ),
        );
      }
      return items;
    } on PostgrestException catch (e) {
      throw ReceiveItemsFailure(
        'Gagal memuat antrean penerimaan barang: ${e.message}',
      );
    } catch (_) {
      throw const ReceiveItemsFailure(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }
  }

  @override
  Future<void> markAsReceived(String reportId) async {
    if (!SupabaseService.isInitialized) {
      throw const ReceiveItemsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final client = SupabaseService.client;
    try {
      await client
          .from('reports')
          .update(<String, dynamic>{'status': 'received'})
          .eq('id', reportId)
          .eq('type', 'found')
          .eq('status', 'pending_pos');
    } on PostgrestException catch (e) {
      throw ReceiveItemsFailure(
        'Gagal mencatat penerimaan fisik barang: ${e.message}',
      );
    } catch (_) {
      throw const ReceiveItemsFailure(
        'Gagal menghubungi server saat mencatat penerimaan barang.',
      );
    }
  }

  @override
  Future<void> publishItem({
    required FoundModerationItem item,
    required String publicDescription,
    required bool showPhotoInCatalog,
    String? replacementLocalPhotoPath,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ReceiveItemsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final cleanDesc = publicDescription.trim();
    if (cleanDesc.length < 5) {
      throw const ReceiveItemsFailure('Deskripsi publik minimal 5 karakter.');
    }

    final client = SupabaseService.client;
    try {
      String? publicPhotoUrl;

      if (showPhotoInCatalog) {
        final replacement = replacementLocalPhotoPath?.trim();
        if (replacement != null && replacement.isNotEmpty) {
          final file = File(replacement);
          if (!file.existsSync()) {
            throw const ReceiveItemsFailure(
              'File foto pengganti tidak ditemukan di perangkat.',
            );
          }
          final ext = p.extension(file.path).isNotEmpty
              ? p.extension(file.path)
              : '.jpg';
          final targetPath =
              'found_public/${item.report.id}/photo_${DateTime.now().millisecondsSinceEpoch}$ext';
          await client.storage
              .from(CampusConstants.publicPhotoBucket)
              .upload(
                targetPath,
                file,
                fileOptions: const FileOptions(upsert: true),
              );
          publicPhotoUrl = client.storage
              .from(CampusConstants.publicPhotoBucket)
              .getPublicUrl(targetPath);
        } else if (item.originalPhotoPath != null &&
            item.originalPhotoPath!.trim().isNotEmpty) {
          final origPath = item.originalPhotoPath!.trim();
          final ext = p.extension(origPath).isNotEmpty
              ? p.extension(origPath)
              : '.jpg';
          final targetPath = 'found_public/${item.report.id}/photo$ext';
          final bytes = await client.storage
              .from(CampusConstants.privateEvidenceBucket)
              .download(origPath);
          await client.storage
              .from(CampusConstants.publicPhotoBucket)
              .uploadBinary(
                targetPath,
                bytes,
                fileOptions: const FileOptions(upsert: true),
              );
          publicPhotoUrl = client.storage
              .from(CampusConstants.publicPhotoBucket)
              .getPublicUrl(targetPath);
        } else {
          publicPhotoUrl = item.report.publicPhotoUrl;
        }
      }

      await client
          .from('reports')
          .update(<String, dynamic>{
            'public_description': cleanDesc,
            'public_photo_url': publicPhotoUrl,
            'status': 'published',
          })
          .eq('id', item.report.id)
          .eq('type', 'found');
    } on ReceiveItemsFailure {
      rethrow;
    } on StorageException catch (e) {
      throw ReceiveItemsFailure(
        'Gagal menerbitkan foto ke katalog publik: ${e.message}',
      );
    } on PostgrestException catch (e) {
      throw ReceiveItemsFailure(
        'Gagal menerbitkan barang ke katalog: ${e.message}',
      );
    } catch (_) {
      throw const ReceiveItemsFailure(
        'Terjadi kendala saat menerbitkan barang ke katalog.',
      );
    }
  }

  @override
  Future<void> rejectItem({
    required String reportId,
    required String reason,
  }) async {
    if (!SupabaseService.isInitialized) {
      throw const ReceiveItemsFailure(
        'Konfigurasi Supabase belum diset. Jalankan dengan --dart-define.',
      );
    }

    final cleanReason = reason.trim();
    if (cleanReason.length < 3) {
      throw const ReceiveItemsFailure('Alasan penolakan minimal 3 karakter.');
    }

    final client = SupabaseService.client;
    try {
      await client
          .from('reports')
          .update(<String, dynamic>{
            'status': 'rejected',
            'admin_note': cleanReason,
          })
          .eq('id', reportId)
          .eq('type', 'found');
    } on PostgrestException catch (e) {
      throw ReceiveItemsFailure(
        'Gagal menolak laporan temuan: ${e.message}',
      );
    } catch (_) {
      throw const ReceiveItemsFailure(
        'Gagal menghubungi server saat menolak laporan.',
      );
    }
  }
}
