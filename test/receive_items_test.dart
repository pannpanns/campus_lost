import 'dart:io';

import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/core/services/media_service.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/admin_ops/providers/receive_items_provider.dart';
import 'package:campus_lost/features/admin_ops/repositories/receive_items_repository.dart';
import 'package:campus_lost/features/admin_ops/screens/receive_items_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeReceiveItemsRepository implements ReceiveItemsRepository {
  FakeReceiveItemsRepository({
    List<FoundModerationItem>? initialItems,
    this.throwOnFetch = false,
  }) : _items = List<FoundModerationItem>.from(
         initialItems ?? _defaultItems(),
       );

  final List<FoundModerationItem> _items;
  bool throwOnFetch;
  final List<ReportModel> publishedHistory = <ReportModel>[];
  final List<ReportModel> rejectedHistory = <ReportModel>[];

  static List<FoundModerationItem> _defaultItems() => <FoundModerationItem>[
    FoundModerationItem(
      report: ReportModel(
        id: 'found-pending-1',
        userId: 'uid-bima',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci motor',
        publicDescription: 'Kunci hitam ditemukan dekat rak buku.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 11),
        status: 'pending_pos',
      ),
      finderName: 'Bima Putra',
      finderNim: '2415051002',
      secretClue: 'Inisial AL di balik tali oranye.',
      originalPhotoPath: 'found/uid-bima/draft-1.jpg',
      originalPhotoSignedUrl: null,
    ),
    FoundModerationItem(
      report: ReportModel(
        id: 'found-received-1',
        userId: 'uid-bima',
        type: 'found',
        category: 'Botol / Tumbler',
        title: 'Tumbler stainless',
        publicDescription: 'Botol minum biru di meja lab.',
        areaName: 'FTK / Lab Komputer',
        eventDate: DateTime(2026, 12, 12),
        status: 'received',
      ),
      finderName: 'Bima Putra',
      finderNim: '2415051002',
      secretClue: 'Ada stiker kampus di bagian bawah.',
      originalPhotoPath: 'found/uid-bima/draft-2.jpg',
      originalPhotoSignedUrl: null,
    ),
  ];

  @override
  Future<List<FoundModerationItem>> fetchModerationQueue() async {
    if (throwOnFetch) {
      throw const ReceiveItemsFailure('Gagal memuat antrean dari server.');
    }
    return _items
        .where((e) => e.isPendingPos || e.isReceived)
        .toList();
  }

  @override
  Future<void> markAsReceived(String reportId) async {
    final idx = _items.indexWhere((e) => e.report.id == reportId);
    if (idx == -1) {
      throw const ReceiveItemsFailure('Laporan tidak ditemukan.');
    }
    final old = _items[idx];
    _items[idx] = FoundModerationItem(
      report: ReportModel(
        id: old.report.id,
        userId: old.report.userId,
        type: old.report.type,
        category: old.report.category,
        title: old.report.title,
        publicDescription: old.report.publicDescription,
        areaName: old.report.areaName,
        eventDate: old.report.eventDate,
        publicPhotoUrl: old.report.publicPhotoUrl,
        status: 'received',
      ),
      finderName: old.finderName,
      finderNim: old.finderNim,
      secretClue: old.secretClue,
      originalPhotoPath: old.originalPhotoPath,
      originalPhotoSignedUrl: old.originalPhotoSignedUrl,
    );
  }

  @override
  Future<void> publishItem({
    required FoundModerationItem item,
    required String publicDescription,
    required bool showPhotoInCatalog,
    String? replacementLocalPhotoPath,
  }) async {
    final idx = _items.indexWhere((e) => e.report.id == item.report.id);
    if (idx == -1) {
      throw const ReceiveItemsFailure('Laporan tidak ditemukan.');
    }
    final publicUrl = showPhotoInCatalog
        ? (replacementLocalPhotoPath != null
              ? 'https://public-item-photos/found_public/${item.report.id}/replaced.jpg'
              : 'https://public-item-photos/found_public/${item.report.id}/photo.jpg')
        : null;

    final updatedReport = ReportModel(
      id: item.report.id,
      userId: item.report.userId,
      type: item.report.type,
      category: item.report.category,
      title: item.report.title,
      publicDescription: publicDescription,
      areaName: item.report.areaName,
      eventDate: item.report.eventDate,
      publicPhotoUrl: publicUrl,
      status: 'published',
    );
    publishedHistory.add(updatedReport);
    _items.removeAt(idx);
  }

  @override
  Future<void> rejectItem({
    required String reportId,
    required String reason,
  }) async {
    final idx = _items.indexWhere((e) => e.report.id == reportId);
    if (idx == -1) {
      throw const ReceiveItemsFailure('Laporan tidak ditemukan.');
    }
    final old = _items[idx];
    rejectedHistory.add(
      ReportModel(
        id: old.report.id,
        userId: old.report.userId,
        type: old.report.type,
        category: old.report.category,
        title: old.report.title,
        publicDescription: old.report.publicDescription,
        areaName: old.report.areaName,
        eventDate: old.report.eventDate,
        status: 'rejected',
        adminNote: reason,
      ),
    );
    _items.removeAt(idx);
  }
}

class FakeAdminMediaService extends MediaService {
  FakeAdminMediaService(this.file);

  final File file;

  @override
  Future<File?> pickAndPersistPhoto(ImageSource source) async => file;
}

void main() {
  const adminProfile = UserProfile(
    id: 'uid-admin',
    nim: '0000000001',
    fullName: 'Petugas Pos Kampus',
    facultyMajor: 'Pos Keamanan',
    role: 'admin',
  );

  group('ReceiveItemsProvider Unit Tests — T13 Penerimaan Barang Admin', () {
    test('memisahkan antrean pending_pos dan received serta mencatat penerimaan', () async {
      final repo = FakeReceiveItemsRepository();
      final provider = ReceiveItemsProvider(repository: repo);

      await provider.loadQueue();
      expect(provider.pendingItems.length, equals(1));
      expect(provider.receivedItems.length, equals(1));
      expect(provider.selectedItem!.report.id, equals('found-pending-1'));

      final ok = await provider.markAsReceived(provider.selectedItem!);
      expect(ok, isTrue);
      expect(provider.selectedTabIndex, equals(1));
      expect(provider.pendingItems, isEmpty);
      expect(provider.receivedItems.length, equals(2));
    });

    test('terbitkan dengan sembunyikan foto menghasilkan publicPhotoUrl null', () async {
      final repo = FakeReceiveItemsRepository();
      final provider = ReceiveItemsProvider(repository: repo);
      await provider.loadQueue();
      provider.setTab(1);
      provider.setShowPhotoInCatalog(false);

      final item = provider.selectedItem!;
      final ok = await provider.publishItem(
        item: item,
        publicDescription: '  Tumbler biru polos ditemukan di lab komputer.  ',
      );

      expect(ok, isTrue);
      expect(repo.publishedHistory.single.status, equals('published'));
      expect(repo.publishedHistory.single.publicPhotoUrl, isNull);
      expect(
        repo.publishedHistory.single.publicDescription,
        equals('Tumbler biru polos ditemukan di lab komputer.'),
      );
    });

    test('tolak laporan menolak alasan kosong/spasi dan menyimpan adminNote', () async {
      final repo = FakeReceiveItemsRepository();
      final provider = ReceiveItemsProvider(repository: repo);
      await provider.loadQueue();

      final bad = await provider.rejectItem(
        item: provider.selectedItem!,
        reason: '   ',
      );
      expect(bad, isFalse);
      expect(repo.rejectedHistory, isEmpty);

      final ok = await provider.rejectItem(
        item: provider.selectedItem!,
        reason: '  Barang tidak sesuai deskripsi saat dibawa ke pos.  ',
      );
      expect(ok, isTrue);
      expect(repo.rejectedHistory.single.status, equals('rejected'));
      expect(
        repo.rejectedHistory.single.adminNote,
        equals('Barang tidak sesuai deskripsi saat dibawa ke pos.'),
      );
    });
  });

  group('ReceiveItemsScreen Widget Tests — T13', () {
    Widget buildTestScreen(ReceiveItemsProvider provider) {
      return ChangeNotifierProvider<ReceiveItemsProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ReceiveItemsScreen(adminProfile: adminProfile),
        ),
      );
    }

    testWidgets('menampilkan ErrorRetryView saat gagal muat dan pulih saat Coba Lagi', (
      tester,
    ) async {
      final repo = FakeReceiveItemsRepository(throwOnFetch: true);
      final provider = ReceiveItemsProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.throwOnFetch = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Penerimaan barang'), findsOneWidget);
      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('Periksa barang fisik'), findsOneWidget);
    });

    testWidgets('terima barang lalu moderasi deskripsi, sembunyikan foto & terbitkan', (
      tester,
    ) async {
      final repo = FakeReceiveItemsRepository();
      final provider = ReceiveItemsProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Terima barang'));
      await tester.tap(find.text('Terima barang'));
      await tester.pumpAndSettle();

      // Otomatis pindah ke tab Diterima dengan ciri rahasia & kontrol moderasi.
      expect(find.text('Ciri rahasia'), findsOneWidget);
      expect(find.text('Inisial AL di balik tali oranye.'), findsOneWidget);

      // Sembunyikan foto di katalog via Switch
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Terbitkan'));
      await tester.tap(find.text('Terbitkan'));
      await tester.pumpAndSettle();

      expect(repo.publishedHistory.length, equals(1));
      expect(repo.publishedHistory.single.publicPhotoUrl, isNull);
    });

    testWidgets('menolak laporan membuka Layar 26 Alasan penolakan', (
      tester,
    ) async {
      final repo = FakeReceiveItemsRepository();
      final provider = ReceiveItemsProvider(repository: repo);

      await tester.pumpWidget(buildTestScreen(provider));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(TextButton, 'Tolak laporan'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Tolak laporan'));
      await tester.pumpAndSettle();

      expect(find.text('Alasan penolakan'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField),
        'Barang belum diserahkan ke pos.',
      );
      await tester.ensureVisible(find.text('Konfirmasi penolakan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Konfirmasi penolakan'));
      await tester.pumpAndSettle();

      expect(repo.rejectedHistory.length, equals(1));
      expect(repo.rejectedHistory.single.status, equals('rejected'));
    });
  });
}
