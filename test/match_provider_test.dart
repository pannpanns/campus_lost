import 'dart:async';

import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/catalog_match/providers/match_provider.dart';
import 'package:campus_lost/features/catalog_match/repositories/catalog_repository.dart';
import 'package:campus_lost/features/catalog_match/screens/candidate_matches_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'catalog_provider_test.dart';

List<ReportModel> _sampleMatchingDataset() => <ReportModel>[
      ReportModel(
        id: 'lost-key-1',
        userId: 'uid-rafael',
        type: 'lost',
        category: 'Kunci',
        title: 'Kunci motor hilang',
        publicDescription: 'Hilang di sekitar meja baca lantai 1.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 10),
        status: 'open',
      ),
      ReportModel(
        id: 'lost-tumbler-1',
        userId: 'uid-rafael',
        type: 'lost',
        category: 'Botol / Tumbler',
        title: 'Tumbler abu-abu',
        publicDescription: 'Tertinggal di kantin.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 11),
        status: 'open',
      ),
      // Skor +1 (tanggal dekat: selisih 2 hari, beda area) -> urutan ke-3
      ReportModel(
        id: 'found-key-date-only',
        userId: 'uid-penemu-3',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci hitam',
        publicDescription: 'Ditemukan di kantin.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 12),
        status: 'published',
      ),
      // Skor +2 (area sama, tanggal > 3 hari) -> urutan ke-2
      ReportModel(
        id: 'found-key-area-only',
        userId: 'uid-penemu-2',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci loker',
        publicDescription: 'Ditemukan di ruang baca.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 15),
        status: 'published',
      ),
      // Skor +3 (area sama + tanggal dekat selisih 1 hari) -> urutan ke-1
      ReportModel(
        id: 'found-key-best',
        userId: 'uid-penemu-1',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci motor oranye',
        publicDescription: 'Ditemukan dekat meja baca.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 11),
        status: 'published',
      ),
      // Skor 0 (kategori sama, beda area & > 3 hari) -> urutan ke-4
      ReportModel(
        id: 'found-key-cat-only',
        userId: 'uid-penemu-4',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci pagar',
        publicDescription: 'Ditemukan di parkiran.',
        areaName: 'Parkiran Utama',
        eventDate: DateTime(2026, 12, 1),
        status: 'published',
      ),
      // Beda kategori -> tidak boleh muncul untuk laporan Kunci
      ReportModel(
        id: 'found-tumbler-1',
        userId: 'uid-penemu-5',
        type: 'found',
        category: 'Botol / Tumbler',
        title: 'Tumbler perak',
        publicDescription: 'Botol minum di kantin.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 11),
        status: 'published',
      ),
      // Belum published -> tidak boleh muncul
      ReportModel(
        id: 'found-key-pending',
        userId: 'uid-penemu-6',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci pending pos',
        publicDescription: 'Belum tayang di pos.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 10),
        status: 'pending_pos',
      ),
    ];

Widget _wrapCandidatesScreen({
  required CatalogRepository repository,
  ReportModel? initialLostReport,
  ValueChanged<ReportModel>? onSelectCandidate,
  VoidCallback? onCreateLostReport,
}) {
  return ChangeNotifierProvider<MatchProvider>(
    create: (_) => MatchProvider(repository: repository),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: CandidateMatchesScreen(
        userId: 'uid-rafael',
        initialLostReport: initialLostReport,
        onSelectCandidate: onSelectCandidate,
        onCreateLostReport: onCreateLostReport,
      ),
    ),
  );
}

void main() {
  group('MatchProvider Unit Tests (T09)', () {
    test(
      'mengurutkan kandidat published berkategori sama berdasarkan prioritas area (+2) & tanggal <= 3 hari (+1)',
      () async {
        final repo = FakeCatalogRepository(items: _sampleMatchingDataset());
        final provider = MatchProvider(repository: repo);

        await provider.loadCandidates(
          userId: 'uid-rafael',
          initialLostReportId: 'lost-key-1',
        );

        expect(provider.errorMessage, isNull);
        expect(provider.selectedLostReport?.id, equals('lost-key-1'));
        expect(provider.candidates.length, equals(4));

        // Urutan skor: 3 -> 2 -> 1 -> 0
        expect(provider.candidates[0].foundItem.id, equals('found-key-best'));
        expect(provider.candidates[0].score, equals(3));
        expect(
          provider.candidates[0].matchReasons,
          equals(<String>['Area sama', 'Tanggal dekat']),
        );

        expect(
          provider.candidates[1].foundItem.id,
          equals('found-key-area-only'),
        );
        expect(provider.candidates[1].score, equals(2));
        expect(provider.candidates[1].matchReasons, equals(<String>['Area sama']));

        expect(
          provider.candidates[2].foundItem.id,
          equals('found-key-date-only'),
        );
        expect(provider.candidates[2].score, equals(1));
        expect(
          provider.candidates[2].matchReasons,
          equals(<String>['Tanggal dekat']),
        );

        expect(
          provider.candidates[3].foundItem.id,
          equals('found-key-cat-only'),
        );
        expect(provider.candidates[3].score, equals(0));
        expect(
          provider.candidates[3].matchReasons,
          equals(<String>['Kategori sama']),
        );
      },
    );

    test('mengganti laporan kehilangan aktif langsung memperbarui daftar kandidat', () async {
      final repo = FakeCatalogRepository(items: _sampleMatchingDataset());
      final provider = MatchProvider(repository: repo);

      await provider.loadCandidates(userId: 'uid-rafael');
      expect(provider.candidates.length, equals(4));

      final tumblerReport = provider.myLostReports
          .firstWhere((item) => item.id == 'lost-tumbler-1');
      provider.selectLostReport(tumblerReport);

      expect(provider.candidates.length, equals(1));
      expect(provider.candidates.first.foundItem.id, equals('found-tumbler-1'));
      expect(provider.candidates.first.score, equals(3));
    });
  });

  group('CandidateMatchesScreen Widget Tests (Layar 09)', () {
    testWidgets(
      'menampilkan laporan terpilih, jumlah kandidat, label alasan kecocokan, dan membuka detail saat diketuk',
      (tester) async {
        final repo = FakeCatalogRepository(items: _sampleMatchingDataset());
        ReportModel? selectedCandidate;

        await tester.pumpWidget(
          _wrapCandidatesScreen(
            repository: repo,
            onSelectCandidate: (item) => selectedCandidate = item,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Kandidat barang'), findsOneWidget);
        expect(find.text('Laporan saya'), findsOneWidget);
        expect(find.text('4 kemungkinan cocok'), findsOneWidget);
        expect(find.text('Kunci motor oranye'), findsOneWidget);
        expect(find.text('Area sama'), findsWidgets);
        expect(find.text('Tanggal dekat'), findsWidgets);

        await tester.tap(find.text('Kunci motor oranye'));
        await tester.pumpAndSettle();

        expect(selectedCandidate?.id, equals('found-key-best'));
      },
    );

    testWidgets(
      'dapat memilih laporan kehilangan lain lewat sheet pemilih laporan',
      (tester) async {
        final repo = FakeCatalogRepository(items: _sampleMatchingDataset());

        await tester.pumpWidget(_wrapCandidatesScreen(repository: repo));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Laporan saya'));
        await tester.pumpAndSettle();

        expect(find.text('Pilih laporan kehilangan'), findsOneWidget);
        await tester.tap(find.text('Tumbler abu-abu'));
        await tester.pumpAndSettle();

        expect(find.text('1 kemungkinan cocok'), findsOneWidget);
        expect(find.text('Tumbler perak'), findsOneWidget);
      },
    );

    testWidgets('menangani Loading, Empty, dan Error + Coba Lagi', (tester) async {
      final completer = Completer<List<ReportModel>>();
      final loadingRepo = FakeCatalogRepository(completer: completer);

      await tester.pumpWidget(_wrapCandidatesScreen(repository: loadingRepo));
      await tester.pump();

      expect(find.text('Mencari kandidat yang cocok...'), findsOneWidget);

      completer.complete(<ReportModel>[]);
      await tester.pumpAndSettle();

      expect(find.text('Belum ada laporan kehilangan aktif'), findsOneWidget);

      final errorRepo = FakeCatalogRepository(
        items: _sampleMatchingDataset(),
        shouldFail: true,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider<MatchProvider>(
          key: const ValueKey<String>('error-match-screen'),
          create: (_) => MatchProvider(repository: errorRepo),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CandidateMatchesScreen(userId: 'uid-rafael'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Terjadi Kendala'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      errorRepo.shouldFail = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('4 kemungkinan cocok'), findsOneWidget);
    });
  });
}
