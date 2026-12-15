import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/core/theme/app_theme.dart';
import 'package:campus_lost/features/auth_activity/providers/activity_provider.dart';
import 'package:campus_lost/features/auth_activity/repositories/activity_repository.dart';
import 'package:campus_lost/features/auth_activity/screens/my_activity_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeActivityRepository implements ActivityRepository {
  FakeActivityRepository({
    List<ActivityReportItem>? initialReports,
    List<ActivityClaimItem>? initialClaims,
    this.draftCount = 2,
  }) : _reports = List<ActivityReportItem>.from(
          initialReports ?? _defaultReports(),
        ),
       _claims = List<ActivityClaimItem>.from(
          initialClaims ?? _defaultClaims(),
        );

  final List<ActivityReportItem> _reports;
  final List<ActivityClaimItem> _claims;
  int draftCount;

  static List<ActivityReportItem> _defaultReports() => <ActivityReportItem>[
    ActivityReportItem(
      report: ReportModel(
        id: 'rep-lost-open',
        userId: 'uid-evan',
        type: 'lost',
        category: 'Kunci',
        title: 'Kunci motor',
        publicDescription: 'Hilang di sekitar perpustakaan kampus.',
        areaName: 'Perpustakaan Pusat',
        eventDate: DateTime(2026, 12, 10),
        status: 'open',
      ),
      isLinkedToClaim: false,
      matchingCandidatesCount: 3,
    ),
    ActivityReportItem(
      report: ReportModel(
        id: 'rep-lost-linked',
        userId: 'uid-evan',
        type: 'lost',
        category: 'Dompet',
        title: 'Dompet kulit',
        publicDescription: 'Hilang di kantin kampus.',
        areaName: 'Kantin Kampus',
        eventDate: DateTime(2026, 12, 11),
        status: 'open',
      ),
      isLinkedToClaim: true,
      matchingCandidatesCount: 1,
    ),
    ActivityReportItem(
      report: ReportModel(
        id: 'rep-found-received',
        userId: 'uid-evan',
        type: 'found',
        category: 'Botol / Tumbler',
        title: 'Tumbler biru',
        publicDescription: 'Ditemukan di parkiran utama.',
        areaName: 'Parkiran Utama',
        eventDate: DateTime(2026, 12, 12),
        status: 'received',
      ),
      isLinkedToClaim: false,
      matchingCandidatesCount: 0,
    ),
  ];

  static List<ActivityClaimItem> _defaultClaims() => <ActivityClaimItem>[
    ActivityClaimItem(
      claim: ClaimModel(
        id: 'claim-1',
        foundReportId: 'found-1',
        claimantId: 'uid-evan',
        claimedClue: 'Gantungan kulit oranye',
        status: 'need_more_proof',
        adminNote: 'Sebutkan tulisan di balik gantungan.',
        updatedAt: DateTime(2026, 12, 11),
      ),
      itemTitle: 'Kunci motor',
      itemCategory: 'Kunci',
    ),
    ActivityClaimItem(
      claim: ClaimModel(
        id: 'claim-2',
        foundReportId: 'found-2',
        claimantId: 'uid-evan',
        claimedClue: 'Ada stiker kampus',
        status: 'approved',
        pickupCode: 'CL-1234AB',
        updatedAt: DateTime(2026, 12, 11),
      ),
      itemTitle: 'Tumbler hitam',
      itemCategory: 'Botol / Tumbler',
    ),
  ];

  @override
  Future<List<ActivityReportItem>> fetchMyReports(String userId) async =>
      List<ActivityReportItem>.from(_reports);

  @override
  Future<List<ActivityClaimItem>> fetchMyClaims(String userId) async =>
      List<ActivityClaimItem>.from(_claims);

  @override
  Future<int> countMyLocalDrafts(String userId) async => draftCount;

  @override
  Future<void> updateReport({
    required String reportId,
    required String title,
    required String publicDescription,
  }) async {
    final idx = _reports.indexWhere((e) => e.report.id == reportId);
    if (idx == -1) {
      throw const ActivityFailure('Laporan tidak ditemukan.');
    }
    final old = _reports[idx];
    _reports[idx] = ActivityReportItem(
      report: ReportModel(
        id: old.report.id,
        userId: old.report.userId,
        type: old.report.type,
        category: old.report.category,
        title: title,
        publicDescription: publicDescription,
        areaName: old.report.areaName,
        eventDate: old.report.eventDate,
        status: old.report.status,
      ),
      isLinkedToClaim: old.isLinkedToClaim,
      matchingCandidatesCount: old.matchingCandidatesCount,
    );
  }

  @override
  Future<void> deleteReport(String reportId) async {
    _reports.removeWhere((e) => e.report.id == reportId);
  }
}

void main() {
  const profile = UserProfile(
    id: 'uid-evan',
    nim: '2415051069',
    fullName: 'Putu Evan Jagadish Satriana',
    facultyMajor: 'Teknik dan Kejuruan - Ilmu Komputer',
    role: 'student',
  );

  group('ActivityProvider Unit Tests (FakeActivityRepository)', () {
    test('memuat laporan, klaim, draf lokal, dan aturan kunci canModify', () async {
      final provider = ActivityProvider(repository: FakeActivityRepository());
      await provider.loadActivities(profile.id);

      expect(provider.reports.length, equals(3));
      expect(provider.claims.length, equals(2));
      expect(provider.localDraftCount, equals(2));

      // Laporan kehilangan open & belum dipakai klaim -> boleh diubah/dihapus
      expect(provider.reports[0].canModify, isTrue);
      // Laporan kehilangan open tapi sudah dipakai klaim -> terkunci (Review #1)
      expect(provider.reports[1].canModify, isFalse);
      // Laporan temuan sudah received di pos -> terkunci (Review #2)
      expect(provider.reports[2].canModify, isFalse);

      // Sorotan notifikasi memprioritaskan need_more_proof
      expect(provider.highlightedClaim?.claim.id, equals('claim-1'));
      expect(provider.historyClaims.length, equals(1));
    });

    test('editReport menolak input spasi dan memblokir laporan terkunci', () async {
      final provider = ActivityProvider(repository: FakeActivityRepository());
      await provider.loadActivities(profile.id);

      final invalidSpace = await provider.editReport(
        userId: profile.id,
        item: provider.reports[0],
        title: '   ',
        publicDescription: 'Deskripsi valid minimal 5 huruf',
      );
      expect(invalidSpace, isFalse);

      final lockedEdit = await provider.editReport(
        userId: profile.id,
        item: provider.reports[1],
        title: 'Dompet baru',
        publicDescription: 'Coba ubah laporan yang sudah dipakai klaim',
      );
      expect(lockedEdit, isFalse);

      final validEdit = await provider.editReport(
        userId: profile.id,
        item: provider.reports[0],
        title: 'Kunci motor Honda',
        publicDescription: 'Hilang dekat pintu perpustakaan',
      );
      expect(validEdit, isTrue);
      expect(provider.reports[0].report.title, equals('Kunci motor Honda'));
    });

    test('deleteReport menghapus laporan yang belum terkunci', () async {
      final provider = ActivityProvider(repository: FakeActivityRepository());
      await provider.loadActivities(profile.id);

      final ok = await provider.deleteReport(
        userId: profile.id,
        item: provider.reports[0],
      );
      expect(ok, isTrue);
      expect(provider.reports.length, equals(2));
    });
  });

  group('MyActivityScreen & AboutTeamScreen Widget Tests', () {
    testWidgets('berpindah tab Klaim/Laporan dan membuka Tentang Tim (4 NIM)', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<ActivityProvider>(
          create: (_) => ActivityProvider(repository: FakeActivityRepository()),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: MyActivityScreen(profile: profile),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default tab Klaim saya (sesuai 03.png)
      expect(find.text('Aktivitas saya'), findsOneWidget);
      expect(
        find.text('Petugas meminta bukti tambahan untuk klaimmu.'),
        findsOneWidget,
      );
      expect(find.text('Riwayat klaim'), findsOneWidget);

      // Pindah ke tab Laporan saya (sesuai 17.png)
      await tester.tap(find.text('Laporan saya'));
      await tester.pumpAndSettle();

      expect(find.text('3 barang serupa ditemukan'), findsOneWidget);
      expect(find.text('Lihat kandidat'), findsNWidgets(2));

      await tester.scrollUntilVisible(
        find.text('2 draf di perangkat ini'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('2 draf di perangkat ini'), findsOneWidget);

      // Buka halaman Tentang tim (sesuai 21.png dengan 4 NIM resmi)
      await tester.scrollUntilVisible(
        find.text('Tentang tim'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Tentang tim'));
      await tester.pumpAndSettle();

      expect(find.text('Putu Evan Jagadish Satriana'), findsOneWidget);
      expect(find.text('2415051069  ·  01–03, 15'), findsOneWidget);
      expect(find.text('I Putu Agus Martha Jaya'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('I Putu Anggara Rega Daffiary'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Moch Rafael Firzallah'), findsOneWidget);
      expect(find.text('I Putu Anggara Rega Daffiary'), findsOneWidget);
    });
  });
}
