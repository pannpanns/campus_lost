import 'dart:io';

import 'package:campus_lost/core/models/local_draft_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/services/media_service.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/report_draft/providers/report_provider.dart';
import 'package:campus_lost/features/report_draft/repositories/report_repository.dart';
import 'package:campus_lost/features/report_draft/screens/report_found_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeFoundReportRepository implements ReportRepository {
  FakeFoundReportRepository({this.simulateNetworkError = false});

  bool simulateNetworkError;
  final List<FoundReportInput> submittedFoundInputs = <FoundReportInput>[];
  final List<LocalDraftModel> savedDrafts = <LocalDraftModel>[];

  @override
  Future<ReportModel> submitLostReport(LostReportInput input) {
    throw UnimplementedError();
  }

  @override
  Future<LocalDraftModel> saveLostDraft(LostReportInput input) {
    throw UnimplementedError();
  }

  @override
  Future<ReportModel> submitFoundReport(FoundReportInput input) async {
    if (simulateNetworkError) {
      throw const ReportFailure(
        'Tidak ada koneksi internet.',
        isNetworkError: true,
      );
    }

    submittedFoundInputs.add(input);
    return ReportModel(
      id: 'found-${submittedFoundInputs.length}',
      clientDraftId: input.clientDraftId,
      userId: input.userId,
      type: 'found',
      category: input.category,
      title: input.title,
      publicDescription: input.publicDescription,
      areaName: input.areaName,
      latitude: input.latitude,
      longitude: input.longitude,
      eventDate: input.eventDate,
      publicPhotoUrl: null,
      status: 'pending_pos',
    );
  }

  @override
  Future<LocalDraftModel> saveFoundDraft(FoundReportInput input) async {
    final draft = LocalDraftModel(
      clientDraftId: input.clientDraftId,
      userId: input.userId,
      type: 'found',
      category: input.category,
      title: input.title,
      publicDescription: input.publicDescription,
      secretClue: input.secretClue,
      areaName: input.areaName,
      latitude: input.latitude,
      longitude: input.longitude,
      eventDate: input.eventDate,
      localPhotoPath: input.localPhotoPath,
      syncStatus: 'draft',
      updatedAt: DateTime(2026, 12, 15, 12, 20),
    );
    savedDrafts.removeWhere((d) => d.clientDraftId == draft.clientDraftId);
    savedDrafts.add(draft);
    return draft;
  }
}

class FakeMediaService extends MediaService {
  FakeMediaService(this.fileToReturn);

  final File fileToReturn;

  @override
  Future<File?> pickAndPersistPhoto(ImageSource source) async => fileToReturn;
}

void main() {
  late File tempPhotoFile;

  setUp(() {
    tempPhotoFile = File(
      '${Directory.systemTemp.path}/campus_lost_found_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
    )..writeAsBytesSync(<int>[1, 2, 3, 4]);
  });

  tearDown(() {
    if (tempPhotoFile.existsSync()) {
      tempPhotoFile.deleteSync();
    }
  });

  group('ReportProvider Unit Tests — T05 Lapor Temuan', () {
    test('menolak kirim temuan tanpa foto asli', () async {
      final repo = FakeFoundReportRepository();
      final provider = ReportProvider(repository: repo);

      final ok = await provider.submitFoundReport(
        userId: 'uid-penemu',
        category: 'Kunci',
        title: 'Kunci motor',
        publicDescription: 'Ditemukan dekat perpustakaan.',
        secretClue: 'Ada inisial AL di balik tali.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 15),
      );

      expect(ok, isFalse);
      expect(provider.errorMessage, contains('Foto asli'));
      expect(repo.submittedFoundInputs, isEmpty);
    });

    test('menolak ciri rahasia kosong atau hanya spasi (.trim)', () async {
      final repo = FakeFoundReportRepository();
      final provider = ReportProvider(
        repository: repo,
        mediaService: FakeMediaService(tempPhotoFile),
      );
      await provider.pickPhoto(ImageSource.camera);

      final ok = await provider.submitFoundReport(
        userId: 'uid-penemu',
        category: 'Kunci',
        title: 'Kunci motor',
        publicDescription: 'Ditemukan dekat perpustakaan.',
        secretClue: '   ',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 15),
      );

      expect(ok, isFalse);
      expect(provider.errorMessage, contains('Ciri rahasia'));
      expect(repo.submittedFoundInputs, isEmpty);
    });

    test(
      'kirim temuan valid menyimpan pending_pos, publicPhotoUrl null, & ciri rahasia',
      () async {
        final repo = FakeFoundReportRepository();
        final provider = ReportProvider(
          repository: repo,
          mediaService: FakeMediaService(tempPhotoFile),
        );
        await provider.pickPhoto(ImageSource.camera);

        final ok = await provider.submitFoundReport(
          userId: 'uid-penemu',
          category: 'Kunci',
          title: '  Kunci motor  ',
          publicDescription: '  Kunci hitam dengan tali kain oranye.  ',
          secretClue: '  Ada inisial AL di balik tali.  ',
          areaName: 'Perpustakaan Pusat',
          eventDate: DateTime(2026, 12, 15),
        );

        expect(ok, isTrue);
        expect(provider.submittedReport!.status, equals('pending_pos'));
        expect(provider.submittedReport!.publicPhotoUrl, isNull);
        expect(
          repo.submittedFoundInputs.single.secretClue,
          equals('Ada inisial AL di balik tali.'),
        );
      },
    );

    test(
      'koneksi mati saat kirim otomatis menyimpan temuan, ciri rahasia & path foto ke SQLite per user_id',
      () async {
        final repo = FakeFoundReportRepository(simulateNetworkError: true);
        final provider = ReportProvider(
          repository: repo,
          mediaService: FakeMediaService(tempPhotoFile),
        );
        await provider.pickPhoto(ImageSource.camera);

        final ok = await provider.submitFoundReport(
          userId: 'uid-penemu',
          category: 'Kunci',
          title: 'Kunci motor',
          publicDescription: 'Ditemukan dekat perpustakaan.',
          secretClue: 'Inisial AL di balik tali.',
          areaName: 'Perpustakaan Pusat',
          eventDate: DateTime(2026, 12, 15),
        );

        expect(ok, isFalse);
        expect(provider.wasAutoSavedOffline, isTrue);
        expect(repo.savedDrafts.length, equals(1));
        expect(repo.savedDrafts.single.userId, equals('uid-penemu'));
        expect(repo.savedDrafts.single.type, equals('found'));
        expect(
          repo.savedDrafts.single.secretClue,
          equals('Inisial AL di balik tali.'),
        );
        expect(
          repo.savedDrafts.single.localPhotoPath,
          equals(tempPhotoFile.path),
        );
      },
    );
  });

  group('ReportFoundScreen Widget Tests — T05', () {
    Widget buildTestScreen(ReportProvider provider) {
      return ChangeNotifierProvider<ReportProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ReportFoundScreen(userId: 'uid-penemu'),
        ),
      );
    }

    testWidgets(
      'kirim temuan valid menampilkan Layar 20 (Titipkan barang ke pos)',
      (tester) async {
        final repo = FakeFoundReportRepository();
        final provider = ReportProvider(
          repository: repo,
          mediaService: FakeMediaService(tempPhotoFile),
        );

        await tester.pumpWidget(buildTestScreen(provider));
        await tester.pumpAndSettle();

        // Ambil foto melalui kartu Foto asli agar tidak ter-reset oleh startNewSession.
        await tester.tap(find.text('Ambil / pilih foto'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ambil dari Kamera'));
        await tester.pumpAndSettle();

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Kunci motor');
        await tester.enterText(
          fields.at(1),
          'Kunci hitam dengan tali kain oranye.',
        );
        await tester.enterText(fields.at(2), 'Ada inisial AL di balik tali.');

        await tester.ensureVisible(find.text('Kirim laporan'));
        await tester.tap(find.text('Kirim laporan'));
        await tester.pumpAndSettle();

        expect(find.text('Temuan terkirim'), findsOneWidget);
        expect(find.text('Titipkan barang ke pos'), findsOneWidget);
        expect(repo.submittedFoundInputs.length, equals(1));
      },
    );
  });
}
