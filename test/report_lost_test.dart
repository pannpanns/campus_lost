import 'dart:io';

import 'package:campus_lost/core/models/local_draft_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/services/location_service.dart';
import 'package:campus_lost/core/services/media_service.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/report_draft/providers/report_provider.dart';
import 'package:campus_lost/features/report_draft/repositories/report_repository.dart';
import 'package:campus_lost/features/report_draft/screens/report_lost_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeReportRepository implements ReportRepository {
  FakeReportRepository({this.simulateNetworkError = false});

  bool simulateNetworkError;
  final List<ReportModel> submittedReports = <ReportModel>[];
  final List<LocalDraftModel> savedDrafts = <LocalDraftModel>[];

  @override
  Future<ReportModel> submitLostReport(LostReportInput input) async {
    if (simulateNetworkError) {
      throw const ReportFailure(
        'Tidak ada koneksi internet. Simpan laporan ke draf lokal.',
        isNetworkError: true,
      );
    }

    final created = ReportModel(
      id: 'rep-${submittedReports.length + 1}',
      clientDraftId: input.clientDraftId,
      userId: input.userId,
      type: 'lost',
      category: input.category,
      title: input.title,
      publicDescription: input.publicDescription,
      areaName: input.areaName,
      latitude: input.latitude,
      longitude: input.longitude,
      eventDate: input.eventDate,
      status: 'open',
      createdAt: DateTime(2026, 12, 15, 11, 30),
    );
    submittedReports.add(created);
    return created;
  }

  @override
  Future<LocalDraftModel> saveLostDraft(LostReportInput input) async {
    final draft = LocalDraftModel(
      clientDraftId: input.clientDraftId,
      userId: input.userId,
      type: 'lost',
      category: input.category,
      title: input.title,
      publicDescription: input.publicDescription,
      areaName: input.areaName,
      latitude: input.latitude,
      longitude: input.longitude,
      eventDate: input.eventDate,
      localPhotoPath: input.localPhotoPath,
      syncStatus: 'draft',
      updatedAt: DateTime(2026, 12, 15, 11, 31),
    );
    savedDrafts.removeWhere((d) => d.clientDraftId == draft.clientDraftId);
    savedDrafts.add(draft);
    return draft;
  }

  @override
  Future<ReportModel> submitFoundReport(FoundReportInput input) async {
    throw UnimplementedError();
  }

  @override
  Future<LocalDraftModel> saveFoundDraft(FoundReportInput input) async {
    throw UnimplementedError();
  }
}

class FakeLocationService extends LocationService {
  const FakeLocationService({required this.result});

  final LocationResult result;

  @override
  Future<LocationResult> getCurrentPositionSafely() async => result;
}

class FailingMediaService extends MediaService {
  @override
  Future<File?> pickAndPersistPhoto(ImageSource source) async {
    throw Exception('Camera permission denied');
  }
}

void main() {
  group('ReportProvider Unit Tests — T04 Lapor Kehilangan', () {
    test('menolak input kosong atau hanya spasi (.trim)', () async {
      final repo = FakeReportRepository();
      final provider = ReportProvider(repository: repo);

      final ok = await provider.submitLostReport(
        userId: 'uid-martha',
        category: 'Kunci',
        title: '   ',
        publicDescription: '     ',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 15),
      );

      expect(ok, isFalse);
      expect(provider.errorMessage, isNotNull);
      expect(repo.submittedReports, isEmpty);
    });

    test('kirim laporan kehilangan valid menyimpan data berstatus open', () async {
      final repo = FakeReportRepository();
      final provider = ReportProvider(repository: repo);

      final ok = await provider.submitLostReport(
        userId: 'uid-martha',
        category: 'Kunci',
        title: '  Kunci motor Honda  ',
        publicDescription: '  Kunci hitam dengan gantungan tali oranye.  ',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 15),
      );

      expect(ok, isTrue);
      expect(provider.submittedReport, isNotNull);
      expect(provider.submittedReport!.type, equals('lost'));
      expect(provider.submittedReport!.status, equals('open'));
      expect(provider.submittedReport!.title, equals('Kunci motor Honda'));
      expect(repo.submittedReports.length, equals(1));
    });

    test('gagal koneksi menandai shouldOfferDraftSave dan bisa simpan draf', () async {
      final repo = FakeReportRepository(simulateNetworkError: true);
      final provider = ReportProvider(repository: repo);

      final submitOk = await provider.submitLostReport(
        userId: 'uid-martha',
        category: 'Dompet',
        title: 'Dompet kulit coklat',
        publicDescription: 'Berisi kartu mahasiswa di saku depan.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 15),
      );

      expect(submitOk, isFalse);
      expect(provider.shouldOfferDraftSave, isTrue);

      final draftOk = await provider.saveLostDraft(
        userId: 'uid-martha',
        category: 'Dompet',
        title: 'Dompet kulit coklat',
        publicDescription: 'Berisi kartu mahasiswa di saku depan.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 15),
      );

      expect(draftOk, isTrue);
      expect(provider.savedDraft, isNotNull);
      expect(provider.savedDraft!.userId, equals('uid-martha'));
      expect(repo.savedDrafts.length, equals(1));
    });

    test('izin GPS ditolak tidak crash dan memberi pesan fallback manual', () async {
      final provider = ReportProvider(
        repository: FakeReportRepository(),
        locationService: const FakeLocationService(
          result: LocationResult(
            errorMessage:
                'Izin lokasi ditolak. Silakan pilih area/gedung kampus secara manual.',
          ),
        ),
      );

      final ok = await provider.fetchCurrentLocation();

      expect(ok, isFalse);
      expect(provider.hasCoordinates, isFalse);
      expect(provider.locationNotice, contains('manual'));
    });

    test('izin kamera/galeri ditolak tidak crash dan tetap bisa lanjut', () async {
      final provider = ReportProvider(
        repository: FakeReportRepository(),
        mediaService: FailingMediaService(),
      );

      await provider.pickPhoto(ImageSource.camera);

      expect(provider.localPhotoPath, isNull);
      expect(provider.errorMessage, contains('tetap dapat dikirim tanpa foto'));
    });
  });

  group('ReportLostScreen Widget Tests — T04', () {
    Widget buildTestScreen({
      required ReportProvider provider,
      String? userId = 'uid-martha',
    }) {
      return ChangeNotifierProvider<ReportProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReportLostScreen(userId: userId),
        ),
      );
    }

    testWidgets('menampilkan EmptyStateView bila sesi userId kosong', (tester) async {
      final provider = ReportProvider(repository: FakeReportRepository());

      await tester.pumpWidget(buildTestScreen(provider: provider, userId: ''));
      await tester.pumpAndSettle();

      expect(find.text('Sesi Akun Tidak Tersedia'), findsOneWidget);
    });

    testWidgets('mengirim laporan kehilangan valid menampilkan status berhasil', (
      tester,
    ) async {
      final repo = FakeReportRepository();
      final provider = ReportProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider: provider));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Kunci motor');
      await tester.enterText(fields.at(1), 'Kunci hitam dengan tali kain oranye.');

      await tester.ensureVisible(find.text('Kirim laporan'));
      await tester.tap(find.text('Kirim laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Laporan Kehilangan Terkirim'), findsOneWidget);
      expect(repo.submittedReports.length, equals(1));
    });

    testWidgets('gagal koneksi menawarkan dialog Simpan ke Draf SQLite', (
      tester,
    ) async {
      final repo = FakeReportRepository(simulateNetworkError: true);
      final provider = ReportProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider: provider));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Tumbler biru');
      await tester.enterText(fields.at(1), 'Tertinggal di meja pojok lab.');

      await tester.ensureVisible(find.text('Kirim laporan'));
      await tester.tap(find.text('Kirim laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Koneksi Gagal'), findsOneWidget);
      expect(find.text('Simpan ke Draf'), findsWidgets);

      await tester.tap(
        find.widgetWithText(FilledButton, 'Simpan ke Draf').last,
      );
      await tester.pumpAndSettle();

      expect(find.text('Draf Kehilangan Tersimpan'), findsOneWidget);
      expect(repo.savedDrafts.length, equals(1));
    });
  });
}
