import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/handover_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/admin_ops/providers/handover_provider.dart';
import 'package:campus_lost/features/admin_ops/repositories/handover_repository.dart';
import 'package:campus_lost/features/admin_ops/screens/handover_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeHandoverRepository implements HandoverRepository {
  FakeHandoverRepository()
    : _approved = <ApprovedPickupItem>[
        ApprovedPickupItem(
          claim: ClaimModel(
            id: 'claim-approved-1',
            foundReportId: 'found-1',
            claimantId: 'uid-ayu',
            claimedClue: 'Gantungan kulit oranye',
            status: 'approved',
            pickupCode: 'CL-8F3A21',
            updatedAt: DateTime(2026, 12, 11, 14, 0),
          ),
          itemTitle: 'Kunci motor',
          itemCategory: 'Kunci',
          itemAreaName: 'Perpustakaan Pusat',
          receiverName: 'Ayu Lestari',
          receiverNim: '2415051001',
        ),
        ApprovedPickupItem(
          claim: ClaimModel(
            id: 'claim-approved-2',
            foundReportId: 'found-2',
            claimantId: 'uid-budi',
            claimedClue: 'Stiker kecil di tutup',
            status: 'approved',
            pickupCode: 'CL-99AA12',
            updatedAt: DateTime(2026, 12, 12, 10, 0),
          ),
          itemTitle: 'Tumbler abu-abu',
          itemCategory: 'Botol / Tumbler',
          itemAreaName: 'Kantin Kampus',
          receiverName: 'Budi Santoso',
          receiverNim: '2415051055',
        ),
      ],
      _history = <HandoverHistoryItem>[];

  final List<ApprovedPickupItem> _approved;
  final List<HandoverHistoryItem> _history;

  @override
  Future<List<ApprovedPickupItem>> fetchApprovedPickups() async =>
      List<ApprovedPickupItem>.from(_approved);

  @override
  Future<List<HandoverHistoryItem>> fetchHandoverHistory() async =>
      List<HandoverHistoryItem>.from(_history);

  @override
  Future<String> completeHandover({
    required String claimId,
    required String receiverName,
    required String receiverNim,
    String? notes,
  }) async {
    final idx = _approved.indexWhere((e) => e.claim.id == claimId);
    if (idx == -1) {
      throw const HandoverFailure('Klaim sudah pernah diserahkan.');
    }
    final item = _approved.removeAt(idx);
    const handoverId = 'handover-new-1';
    _history.insert(
      0,
      HandoverHistoryItem(
        handover: HandoverModel(
          id: handoverId,
          claimId: item.claim.id,
          foundReportId: item.claim.foundReportId,
          adminId: 'uid-admin',
          receiverName: receiverName,
          receiverNim: receiverNim,
          handedOverAt: DateTime(2026, 12, 15, 11, 30),
          notes: notes,
        ),
        itemTitle: item.itemTitle,
        itemCategory: item.itemCategory,
        adminName: 'Petugas Pos',
      ),
    );
    return handoverId;
  }
}

void main() {
  const adminProfile = UserProfile(
    id: 'uid-admin',
    nim: '0000000001',
    fullName: 'Petugas Pos Kampus',
    facultyMajor: 'Pos Keamanan',
    role: 'admin',
  );

  group('HandoverProvider Unit Tests (FakeHandoverRepository)', () {
    test('menyaring daftar pengambilan berdasarkan kode, nama, dan NIM', () async {
      final provider = HandoverProvider(repository: FakeHandoverRepository());
      await provider.loadData();

      expect(provider.filteredPickups.length, equals(2));

      provider.setSearchQuery('CL-8F3A21');
      expect(provider.filteredPickups.length, equals(1));
      expect(provider.filteredPickups.first.receiverName, equals('Ayu Lestari'));

      provider.setSearchQuery('2415051055');
      expect(provider.filteredPickups.length, equals(1));
      expect(provider.filteredPickups.first.itemTitle, equals('Tumbler abu-abu'));
    });

    test('menolak serah terima bila KTM belum dicentang', () async {
      final provider = HandoverProvider(repository: FakeHandoverRepository());
      await provider.loadData();

      final ok = await provider.confirmHandover(
        item: provider.approvedPickups.first,
        ktmVerified: false,
      );

      expect(ok, isFalse);
      expect(provider.approvedPickups.length, equals(2));
      expect(provider.history, isEmpty);
    });

    test('confirmHandover memindahkan barang dari Pengambilan ke Riwayat', () async {
      final provider = HandoverProvider(repository: FakeHandoverRepository());
      await provider.loadData();

      final ok = await provider.confirmHandover(
        item: provider.approvedPickups.first,
        ktmVerified: true,
        notes: 'KTM cocok',
      );

      expect(ok, isTrue);
      expect(provider.approvedPickups.length, equals(1));
      expect(provider.history.length, equals(1));
      expect(provider.history.first.itemTitle, equals('Kunci motor'));
      expect(provider.selectedTabIndex, equals(1));
    });
  });

  group('HandoverScreen Widget Tests', () {
    testWidgets('cari kode, centang KTM, konfirmasi, dan tampil di Riwayat', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<HandoverProvider>(
          create: (_) => HandoverProvider(repository: FakeHandoverRepository()),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: HandoverScreen(adminProfile: adminProfile),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Serah terima'), findsOneWidget);
      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('Ayu Lestari'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Identitas sesuai KTM'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Identitas sesuai KTM'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Konfirmasi serah terima'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Konfirmasi serah terima'));
      await tester.pumpAndSettle();

      // Setelah konfirmasi, berpindah ke tab Riwayat dan menampilkan badge Sudah diambil
      expect(find.text('Sudah diambil'), findsOneWidget);
      expect(find.text('Kunci motor'), findsOneWidget);
    });
  });
}
