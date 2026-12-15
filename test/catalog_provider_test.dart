import 'dart:async';

import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/catalog_match/providers/catalog_provider.dart';
import 'package:campus_lost/features/catalog_match/repositories/catalog_repository.dart';
import 'package:campus_lost/features/catalog_match/screens/catalog_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeCatalogRepository implements CatalogRepository {
  FakeCatalogRepository({
    List<ReportModel>? items,
    this.shouldFail = false,
    this.completer,
  }) : _items = items ?? _defaultItems();

  List<ReportModel> _items;
  bool shouldFail;
  Completer<List<ReportModel>>? completer;

  static List<ReportModel> _defaultItems() => <ReportModel>[
        ReportModel(
          id: 'found-pub-1',
          userId: 'uid-penemu-1',
          type: 'found',
          category: 'Kunci',
          title: 'Kunci motor',
          publicDescription: 'Ditemukan dekat meja baca lantai 1.',
          areaName: 'Perpustakaan Pusat',
          eventDate: DateTime(2026, 12, 11),
          status: 'published',
        ),
        ReportModel(
          id: 'found-pub-2',
          userId: 'uid-penemu-2',
          type: 'found',
          category: 'Elektronik / HP',
          title: 'Earbuds putih',
          publicDescription: 'Kotak pengisi daya putih tanpa stiker.',
          areaName: 'Kantin Kampus',
          eventDate: DateTime(2026, 12, 11),
          status: 'published',
        ),
        ReportModel(
          id: 'found-pub-3',
          userId: 'uid-penemu-3',
          type: 'found',
          category: 'Botol / Tumbler',
          title: 'Tumbler kuning',
          publicDescription: 'Botol minum warna kuning di pinggir lapangan.',
          areaName: 'Lapangan Olahraga',
          eventDate: DateTime(2026, 12, 10),
          status: 'published',
        ),
        ReportModel(
          id: 'found-pending',
          userId: 'uid-penemu-4',
          type: 'found',
          category: 'Dompet',
          title: 'Dompet belum diserahkan',
          publicDescription: 'Belum diterima petugas pos.',
          areaName: 'Parkiran Utama',
          eventDate: DateTime(2026, 12, 12),
          status: 'pending_pos',
        ),
        ReportModel(
          id: 'found-received',
          userId: 'uid-penemu-5',
          type: 'found',
          category: 'Aksesoris',
          title: 'Jam tangan masih moderasi',
          publicDescription: 'Sedang dimoderasi di pos.',
          areaName: 'Gedung Rektorat',
          eventDate: DateTime(2026, 12, 12),
          status: 'received',
        ),
        ReportModel(
          id: 'lost-open',
          userId: 'uid-pemilik-1',
          type: 'lost',
          category: 'Kunci',
          title: 'Laporan kehilangan kunci',
          publicDescription: 'Ini laporan kehilangan, bukan barang temuan.',
          areaName: 'Perpustakaan Pusat',
          eventDate: DateTime(2026, 12, 10),
          status: 'open',
        ),
      ];

  void setItems(List<ReportModel> newItems) {
    _items = newItems;
  }

  @override
  Future<List<ReportModel>> fetchPublishedFoundItems({
    String? query,
    String? category,
    String? areaName,
  }) async {
    if (completer != null) {
      return completer!.future;
    }
    if (shouldFail) {
      throw const CatalogFailure('Gagal memuat katalog temuan dari server.');
    }
    return List<ReportModel>.from(_items);
  }

  @override
  Future<ReportModel?> fetchPublishedItemById(String reportId) async {
    if (completer != null) {
      final items = await completer!.future;
      for (final item in items) {
        if (item.id == reportId && item.isPublished) {
          return item;
        }
      }
      return null;
    }
    if (shouldFail) {
      throw const CatalogFailure('Gagal memuat detail barang dari server.');
    }
    for (final item in _items) {
      if (item.id == reportId && item.isPublished) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<List<ReportModel>> fetchMyOpenLostReports(String userId) async {
    if (completer != null) {
      final items = await completer!.future;
      return items
          .where((item) => item.userId == userId && item.isLost && item.status == 'open')
          .toList();
    }
    if (shouldFail) {
      throw const CatalogFailure('Gagal memuat laporan kehilangan dari server.');
    }
    return _items
        .where((item) => item.userId == userId && item.isLost && item.status == 'open')
        .toList();
  }
}

Widget _wrapCatalogScreen({
  required CatalogRepository repository,
  VoidCallback? onCreateLostReport,
  ValueChanged<ReportModel>? onItemTap,
}) {
  const profile = UserProfile(
    id: 'uid-rafael',
    nim: '2415051083',
    fullName: 'Moch Rafael Firzallah',
    facultyMajor: 'FTK / Pendidikan Teknik Informatika',
    role: 'student',
  );

  return ChangeNotifierProvider<CatalogProvider>(
    create: (_) => CatalogProvider(repository: repository),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: CatalogScreen(
          profile: profile,
          onCreateLostReport: onCreateLostReport,
          onItemTap: onItemTap,
        ),
      ),
    ),
  );
}

void main() {
  group('CatalogProvider Unit Tests (T07)', () {
    test('hanya menyaring dan menampilkan temuan berstatus published', () async {
      final provider = CatalogProvider(repository: FakeCatalogRepository());

      await provider.loadCatalog();

      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.allPublishedItems.length, equals(3));
      expect(
        provider.items.every((item) => item.isFound && item.status == 'published'),
        isTrue,
      );
      expect(
        provider.items.map((e) => e.title),
        containsAll(<String>['Kunci motor', 'Earbuds putih', 'Tumbler kuning']),
      );
    });

    test('pencarian teks + trim dan filter kategori/area bekerja akurat', () async {
      final provider = CatalogProvider(repository: FakeCatalogRepository());
      await provider.loadCatalog();

      // Spasi saja tidak memfilter katalog.
      provider.setSearchQuery('   ');
      expect(provider.items.length, equals(3));

      // Pencarian teks berdasarkan area/judul.
      provider.setSearchQuery('  perpustakaan ');
      expect(provider.items.length, equals(1));
      expect(provider.items.first.title, equals('Kunci motor'));

      // Reset pencarian, uji filter kategori & area.
      provider.clearSearch();
      provider.applyFilters(
        category: 'Elektronik / HP',
        areaName: 'Kantin Kampus',
      );
      expect(provider.hasActiveFilter, isTrue);
      expect(provider.items.length, equals(1));
      expect(provider.items.first.title, equals('Earbuds putih'));

      // Reset filter mengembalikan semua temuan published.
      provider.resetFilters();
      expect(provider.hasActiveFilter, isFalse);
      expect(provider.items.length, equals(3));
    });

    test('error saat loadCatalog menyimpan pesan error dan pulih saat retry', () async {
      final repo = FakeCatalogRepository(shouldFail: true);
      final provider = CatalogProvider(repository: repo);

      await provider.loadCatalog();
      expect(provider.errorMessage, contains('Gagal memuat katalog'));
      expect(provider.items, isEmpty);

      repo.shouldFail = false;
      await provider.loadCatalog();
      expect(provider.errorMessage, isNull);
      expect(provider.items.length, equals(3));
    });
  });

  group('CatalogScreen Widget Tests (Layar 07)', () {
    testWidgets('menampilkan loading lalu daftar barang published', (tester) async {
      final completer = Completer<List<ReportModel>>();
      final repo = FakeCatalogRepository(completer: completer);

      await tester.pumpWidget(_wrapCatalogScreen(repository: repo));
      await tester.pump();

      expect(find.text('Memuat katalog temuan...'), findsOneWidget);

      completer.complete(
        FakeCatalogRepository().fetchPublishedFoundItems(),
      );
      await tester.pumpAndSettle();

      expect(find.text('CampusLost'), findsOneWidget);
      expect(find.text('Baru ditemukan'), findsOneWidget);
      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('Earbuds putih'), findsOneWidget);
      expect(find.text('Tumbler kuning'), findsOneWidget);
      expect(find.text('Dompet belum diserahkan'), findsNothing);
    });

    testWidgets('menampilkan empty state saat pencarian tidak cocok dan bisa reset', (tester) async {
      final repo = FakeCatalogRepository();
      var createLostTapped = false;

      await tester.pumpWidget(
        _wrapCatalogScreen(
          repository: repo,
          onCreateLostReport: () => createLostTapped = true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Kacamata hitam');
      await tester.pumpAndSettle();

      expect(find.text('Barang belum ditemukan'), findsOneWidget);
      expect(find.text('Buat laporan kehilangan'), findsOneWidget);

      await tester.ensureVisible(find.text('Buat laporan kehilangan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buat laporan kehilangan'));
      await tester.pumpAndSettle();
      expect(createLostTapped, isTrue);

      await tester.ensureVisible(find.text('Hapus pencarian'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus pencarian'));
      await tester.pumpAndSettle();

      expect(find.text('Kunci motor'), findsOneWidget);
    });

    testWidgets('filter kategori & area lewat sheet menyaring daftar katalog', (tester) async {
      final repo = FakeCatalogRepository();

      await tester.pumpWidget(_wrapCatalogScreen(repository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Filter area'));
      await tester.pumpAndSettle();

      expect(find.text('Filter katalog'), findsOneWidget);

      final dropdowns = find.byType(DropdownButtonFormField<String?>);
      await tester.tap(dropdowns.at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kunci').last);
      await tester.pumpAndSettle();

      await tester.tap(dropdowns.at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perpustakaan Pusat').last);
      await tester.pumpAndSettle();

      expect(find.text('Hasil yang sesuai (1)'), findsOneWidget);

      await tester.ensureVisible(find.text('Lihat barang'));
      await tester.tap(find.text('Lihat barang'));
      await tester.pumpAndSettle();

      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('Earbuds putih'), findsNothing);
    });

    testWidgets('menampilkan ErrorRetryView dan bisa Coba Lagi saat gagal muat', (tester) async {
      final repo = FakeCatalogRepository(shouldFail: true);

      await tester.pumpWidget(_wrapCatalogScreen(repository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Terjadi Kendala'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.shouldFail = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Kunci motor'), findsOneWidget);
    });
  });
}
