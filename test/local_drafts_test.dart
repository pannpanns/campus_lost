import 'dart:io';

import 'package:campus_lost/core/models/local_draft_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/services/media_service.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/report_draft/providers/draft_provider.dart';
import 'package:campus_lost/features/report_draft/repositories/draft_repository.dart';
import 'package:campus_lost/features/report_draft/repositories/report_repository.dart';
import 'package:campus_lost/features/report_draft/screens/local_drafts_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeDraftRepository implements DraftRepository {
  FakeDraftRepository({
    List<LocalDraftModel>? initialDrafts,
    Set<String>? existingFilePaths,
    this.throwOnFetch = false,
  }) : _drafts = List<LocalDraftModel>.from(initialDrafts ?? <LocalDraftModel>[]),
       existingPaths = Set<String>.from(existingFilePaths ?? <String>{});

  final List<LocalDraftModel> _drafts;
  final Set<String> existingPaths;
  bool throwOnFetch;

  /// Simulasi tabel `reports` di server (idempotent berdasar `clientDraftId`).
  final Map<String, ReportModel> serverReportsByDraftId =
      <String, ReportModel>{};

  @override
  bool localFileExists(String? path) {
    if (path == null || path.trim().isEmpty) {
      return false;
    }
    return existingPaths.contains(path);
  }

  @override
  Future<List<LocalDraftModel>> fetchDrafts(String userId) async {
    if (throwOnFetch) {
      throw const ReportFailure('Gagal membaca SQLite lokal.');
    }
    return _drafts
        .where((d) => d.userId == userId && d.syncStatus != 'sent')
        .toList();
  }

  @override
  Future<void> deleteDraft({
    required String clientDraftId,
    required String userId,
  }) async {
    _drafts.removeWhere(
      (d) => d.clientDraftId == clientDraftId && d.userId == userId,
    );
  }

  @override
  Future<LocalDraftModel> replaceDraftPhoto({
    required String clientDraftId,
    required String userId,
    required String newLocalPhotoPath,
  }) async {
    final idx = _drafts.indexWhere(
      (d) => d.clientDraftId == clientDraftId && d.userId == userId,
    );
    if (idx == -1) {
      throw const ReportFailure('Draf tidak ditemukan.');
    }
    final old = _drafts[idx];
    final updated = LocalDraftModel(
      clientDraftId: old.clientDraftId,
      userId: old.userId,
      type: old.type,
      category: old.category,
      title: old.title,
      publicDescription: old.publicDescription,
      secretClue: old.secretClue,
      areaName: old.areaName,
      latitude: old.latitude,
      longitude: old.longitude,
      eventDate: old.eventDate,
      localPhotoPath: newLocalPhotoPath,
      syncStatus: old.syncStatus,
      updatedAt: DateTime(2026, 12, 15, 13, 0),
    );
    _drafts[idx] = updated;
    existingPaths.add(newLocalPhotoPath);
    return updated;
  }

  @override
  Future<ReportModel> resendDraft(
    LocalDraftModel draft, {
    bool allowLostWithoutMissingPhoto = false,
  }) async {
    if (draft.isFound && !localFileExists(draft.localPhotoPath)) {
      throw const ReportFailure('Foto temuan wajib diganti sebelum kirim.');
    }

    final report = serverReportsByDraftId.putIfAbsent(
      draft.clientDraftId,
      () => ReportModel(
        id: 'srv-${serverReportsByDraftId.length + 1}',
        clientDraftId: draft.clientDraftId,
        userId: draft.userId,
        type: draft.type,
        category: draft.category,
        title: draft.title,
        publicDescription: draft.publicDescription,
        areaName: draft.areaName,
        eventDate: draft.eventDate,
        status: draft.isFound ? 'pending_pos' : 'open',
      ),
    );

    final idx = _drafts.indexWhere(
      (d) => d.clientDraftId == draft.clientDraftId && d.userId == draft.userId,
    );
    if (idx != -1) {
      final old = _drafts[idx];
      _drafts[idx] = LocalDraftModel(
        clientDraftId: old.clientDraftId,
        userId: old.userId,
        type: old.type,
        category: old.category,
        title: old.title,
        publicDescription: old.publicDescription,
        secretClue: old.secretClue,
        areaName: old.areaName,
        eventDate: old.eventDate,
        localPhotoPath: old.localPhotoPath,
        syncStatus: 'sent',
        updatedAt: DateTime(2026, 12, 15, 13, 5),
      );
    }

    return report;
  }
}

class FakeDraftMediaService extends MediaService {
  FakeDraftMediaService(this.replacementFile);

  final File replacementFile;

  @override
  Future<File?> pickAndPersistPhoto(ImageSource source) async => replacementFile;
}

void main() {
  late LocalDraftModel foundDraftA;
  late LocalDraftModel lostDraftA;
  late LocalDraftModel foundDraftB;
  late File replacementFile;

  setUp(() {
    replacementFile = File(
      '${Directory.systemTemp.path}/campus_lost_draft_replace_${DateTime.now().microsecondsSinceEpoch}.jpg',
    )..writeAsBytesSync(<int>[1, 2, 3]);

    foundDraftA = LocalDraftModel(
      clientDraftId: 'draft-found-a',
      userId: 'uid-A',
      type: 'found',
      category: 'Kunci',
      title: 'Kunci motor',
      publicDescription: 'Ditemukan di depan perpustakaan.',
      secretClue: 'Inisial AL di balik tali.',
      areaName: 'Perpustakaan Pusat',
      eventDate: DateTime(2026, 12, 11),
      localPhotoPath: '/docs/draft_photos/kunci.jpg',
      syncStatus: 'draft',
      updatedAt: DateTime(2026, 12, 15, 10, 0),
    );

    lostDraftA = LocalDraftModel(
      clientDraftId: 'draft-lost-a',
      userId: 'uid-A',
      type: 'lost',
      category: 'Dompet',
      title: 'Dompet kulit',
      publicDescription: 'Dompet coklat di kantin.',
      areaName: 'Kantin Kampus',
      eventDate: DateTime(2026, 12, 10),
      localPhotoPath: '/docs/draft_photos/dompet_hilang.jpg',
      syncStatus: 'draft',
      updatedAt: DateTime(2026, 12, 15, 9, 0),
    );

    foundDraftB = LocalDraftModel(
      clientDraftId: 'draft-found-b',
      userId: 'uid-B',
      type: 'found',
      category: 'Botol / Tumbler',
      title: 'Tumbler putih',
      publicDescription: 'Ditemukan di lab komputer.',
      secretClue: 'Stiker kecil di bawah botol.',
      areaName: 'FTK / Lab Komputer',
      eventDate: DateTime(2026, 12, 12),
      localPhotoPath: '/docs/draft_photos/tumbler.jpg',
      syncStatus: 'draft',
      updatedAt: DateTime(2026, 12, 15, 11, 0),
    );
  });

  tearDown(() {
    if (replacementFile.existsSync()) {
      replacementFile.deleteSync();
    }
  });

  group('DraftProvider Unit Tests — T06 Draf Lokal SQLite per Akun', () {
    test('hanya menampilkan draf milik user_id akun aktif (aman saat ganti akun)', () async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[foundDraftA, lostDraftA, foundDraftB],
        existingFilePaths: <String>{'/docs/draft_photos/kunci.jpg'},
      );
      final provider = DraftProvider(repository: repo);

      await provider.loadDrafts('uid-A');
      expect(provider.drafts.length, equals(2));
      expect(provider.drafts.every((d) => d.userId == 'uid-A'), isTrue);

      await provider.loadDrafts('uid-B');
      expect(provider.drafts.length, equals(1));
      expect(provider.drafts.single.clientDraftId, equals('draft-found-b'));
    });

    test('draf found dengan file foto terhapus ditahan wajib ganti foto', () async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[foundDraftA],
        existingFilePaths: <String>{}, // file foto tidak ada
      );
      final provider = DraftProvider(
        repository: repo,
        mediaService: FakeDraftMediaService(replacementFile),
      );
      await provider.loadDrafts('uid-A');

      final outcome = await provider.resendDraft(provider.drafts.single);
      expect(outcome, equals(DraftResendOutcome.requiresFoundPhotoReplacement));
      expect(repo.serverReportsByDraftId, isEmpty);

      final updated = await provider.replacePhotoFromSource(
        draft: provider.drafts.single,
        source: ImageSource.camera,
      );
      expect(updated, isNotNull);

      final resendAfterReplace = await provider.resendDraft(updated!);
      expect(resendAfterReplace, equals(DraftResendOutcome.sent));
      expect(repo.serverReportsByDraftId.length, equals(1));
    });

    test('draf lost dengan foto terhapus boleh lanjut kirim tanpa foto & anti-duplikat', () async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[lostDraftA],
        existingFilePaths: <String>{}, // foto terhapus
      );
      final provider = DraftProvider(repository: repo);
      await provider.loadDrafts('uid-A');

      final firstAttempt = await provider.resendDraft(provider.drafts.single);
      expect(firstAttempt, equals(DraftResendOutcome.confirmLostWithoutPhoto));

      final confirmedSend = await provider.resendDraft(
        provider.drafts.single,
        allowLostWithoutMissingPhoto: true,
      );
      expect(confirmedSend, equals(DraftResendOutcome.sent));
      expect(provider.drafts, isEmpty);
      expect(repo.serverReportsByDraftId.length, equals(1));
    });

    test('hapus draf menghapus item dari daftar user aktif', () async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[foundDraftA, lostDraftA],
      );
      final provider = DraftProvider(repository: repo);
      await provider.loadDrafts('uid-A');

      final deleted = await provider.deleteDraft(
        clientDraftId: 'draft-lost-a',
        userId: 'uid-A',
      );
      expect(deleted, isTrue);
      expect(provider.drafts.length, equals(1));
      expect(provider.drafts.single.clientDraftId, equals('draft-found-a'));
    });
  });

  group('LocalDraftsScreen Widget Tests — T06', () {
    Widget buildTestScreen(DraftProvider provider, {String userId = 'uid-A'}) {
      return ChangeNotifierProvider<DraftProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: LocalDraftsScreen(userId: userId),
        ),
      );
    }

    testWidgets('menampilkan ErrorRetryView dan tombol Coba Lagi saat gagal muat', (
      tester,
    ) async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[foundDraftA],
        throwOnFetch: true,
      );
      final provider = DraftProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.throwOnFetch = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('1 laporan tersimpan di perangkat ini'), findsOneWidget);
    });

    testWidgets('menampilkan Layar 32 Foto tidak tersedia saat kirim draf temuan tanpa foto', (
      tester,
    ) async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[foundDraftA],
        existingFilePaths: <String>{},
      );
      final provider = DraftProvider(
        repository: repo,
        mediaService: FakeDraftMediaService(replacementFile),
      );

      await tester.pumpWidget(buildTestScreen(provider));
      await tester.pumpAndSettle();

      expect(find.text('Foto tidak tersedia'), findsOneWidget);

      await tester.tap(find.text('Ganti foto & kirim'));
      await tester.pumpAndSettle();

      expect(find.text('Foto asli perlu diganti'), findsOneWidget);
      expect(find.text('Ganti foto'), findsOneWidget);
    });

    testWidgets('draf lost tanpa foto menampilkan dialog konfirmasi kirim tanpa foto', (
      tester,
    ) async {
      final repo = FakeDraftRepository(
        initialDrafts: <LocalDraftModel>[lostDraftA],
        existingFilePaths: <String>{},
      );
      final provider = DraftProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kirim ulang'));
      await tester.pumpAndSettle();

      expect(find.text('Foto Tidak Ditemukan'), findsOneWidget);
      await tester.tap(find.text('Kirim Tanpa Foto'));
      await tester.pumpAndSettle();

      expect(find.text('Belum Ada Draf Lokal'), findsOneWidget);
      expect(repo.serverReportsByDraftId.length, equals(1));
    });
  });
}
