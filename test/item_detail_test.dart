import 'dart:async';

import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/catalog_match/providers/catalog_provider.dart';
import 'package:campus_lost/features/catalog_match/repositories/catalog_repository.dart';
import 'package:campus_lost/features/catalog_match/screens/item_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'catalog_provider_test.dart';

Widget _wrapItemDetail({
  required CatalogRepository repository,
  required String reportId,
  required String currentUserId,
  ReportModel? initialItem,
  ValueChanged<ReportModel>? onClaimTap,
}) {
  return ChangeNotifierProvider<CatalogProvider>(
    create: (_) => CatalogProvider(repository: repository),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: ItemDetailScreen(
        reportId: reportId,
        currentUserId: currentUserId,
        initialItem: initialItem,
        onClaimTap: onClaimTap,
      ),
    ),
  );
}

void main() {
  group('ItemDetailScreen Widget Tests (T08 / Layar 08)', () {
    testWidgets(
      'menampilkan info publik, placeholder foto tersembunyi, dan tombol Ajukan klaim aktif untuk pengguna lain',
      (tester) async {
        final item = ReportModel(
          id: 'found-pub-1',
          userId: 'uid-penemu-1',
          type: 'found',
          category: 'Kunci',
          title: 'Kunci motor',
          publicDescription: 'Kunci hitam dengan tali kain oranye.',
          areaName: 'Perpustakaan Pusat',
          eventDate: DateTime(2026, 12, 11),
          publicPhotoUrl: null,
          status: 'published',
        );

        ReportModel? claimedItem;

        await tester.pumpWidget(
          _wrapItemDetail(
            repository: FakeCatalogRepository(items: <ReportModel>[item]),
            reportId: item.id,
            currentUserId: 'uid-rafael',
            initialItem: item,
            onClaimTap: (selected) => claimedItem = selected,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tersedia di pos'), findsOneWidget);
        expect(find.text('Kunci motor'), findsOneWidget);
        expect(find.text('Perpustakaan Pusat'), findsOneWidget);
        expect(find.text('Ditemukan 11 Desember 2026'), findsOneWidget);
        expect(
          find.text('Kunci hitam dengan tali kain oranye.'),
          findsOneWidget,
        );
        expect(find.text('Foto publik tidak ditampilkan'), findsOneWidget);

        final claimButton = find.widgetWithText(FilledButton, 'Ajukan klaim');
        expect(claimButton, findsOneWidget);
        await tester.ensureVisible(claimButton);
        await tester.pumpAndSettle();
        await tester.tap(claimButton);
        await tester.pumpAndSettle();

        expect(claimedItem?.id, equals('found-pub-1'));
      },
    );

    testWidgets(
      'menonaktifkan tombol Ajukan klaim jika barang milik penemu sendiri',
      (tester) async {
        final ownItem = ReportModel(
          id: 'found-own-1',
          userId: 'uid-rafael',
          type: 'found',
          category: 'Botol / Tumbler',
          title: 'Tumbler kuning',
          publicDescription: 'Botol kuning dengan tutup perak.',
          areaName: 'Lapangan Olahraga',
          eventDate: DateTime(2026, 12, 10),
          status: 'published',
        );

        var claimTapped = false;

        await tester.pumpWidget(
          _wrapItemDetail(
            repository: FakeCatalogRepository(items: <ReportModel>[ownItem]),
            reportId: ownItem.id,
            currentUserId: 'uid-rafael',
            initialItem: ownItem,
            onClaimTap: (_) => claimTapped = true,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Ini adalah laporan temuanmu sendiri. Tombol Ajukan Klaim dinonaktifkan.',
          ),
          findsOneWidget,
        );

        final buttonWidget = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Ajukan klaim'),
        );
        expect(buttonWidget.onPressed, isNull);
        expect(claimTapped, isFalse);
      },
    );

    testWidgets(
      'menangani kondisi Loading dan Empty saat memuat by reportId',
      (tester) async {
        final completer = Completer<List<ReportModel>>();
        final repo = FakeCatalogRepository(completer: completer);

        await tester.pumpWidget(
          _wrapItemDetail(
            repository: repo,
            reportId: 'found-pub-1',
            currentUserId: 'uid-rafael',
          ),
        );
        await tester.pump();

        expect(find.text('Memuat detail barang...'), findsOneWidget);

        completer.complete(<ReportModel>[]);
        await tester.pumpAndSettle();

        expect(find.text('Barang tidak tersedia'), findsOneWidget);
      },
    );

    testWidgets(
      'menampilkan ErrorRetryView dan pulih saat Coba Lagi ditekan',
      (tester) async {
        final errorRepo = FakeCatalogRepository(shouldFail: true);
        await tester.pumpWidget(
          _wrapItemDetail(
            repository: errorRepo,
            reportId: 'found-pub-1',
            currentUserId: 'uid-rafael',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Terjadi Kendala'), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);

        errorRepo.shouldFail = false;
        await tester.tap(find.text('Coba Lagi'));
        await tester.pumpAndSettle();

        expect(find.text('Kunci motor'), findsOneWidget);
      },
    );
  });
}
