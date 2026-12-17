import 'package:campus_lost/core/constants/campus_constants.dart';
import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/handover_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/features/claim_pickup/providers/claim_provider.dart';
import 'package:campus_lost/features/claim_pickup/repositories/claim_repository.dart';
import 'package:campus_lost/features/claim_pickup/screens/my_pickup_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakePickupClaimRepository implements ClaimRepository {
  FakePickupClaimRepository({
    this.pickupInfo,
    this.shouldFailLoad = false,
  });

  PickupInfoData? pickupInfo;
  bool shouldFailLoad;

  @override
  Future<ClaimModel?> fetchExistingClaimForItem({
    required String foundReportId,
    required String claimantId,
  }) async =>
      null;

  @override
  Future<List<ReportModel>> fetchMyOpenLostReports(String claimantId) async =>
      <ReportModel>[];

  @override
  Future<ClaimModel> submitClaim(SubmitClaimInput input) async {
    throw const ClaimFailure('Tidak digunakan pada pengujian T12.');
  }

  @override
  Future<ClaimDetailData?> fetchClaimDetail(String claimId) async => null;

  @override
  Future<ClaimDetailData> submitAdditionalProof(
    AdditionalProofInput input,
  ) async {
    throw const ClaimFailure('Tidak digunakan pada pengujian T12.');
  }

  @override
  Future<PickupInfoData?> fetchPickupInfo(String claimId) async {
    if (shouldFailLoad) {
      throw const ClaimFailure('Koneksi bermasalah saat memuat info pengambilan.');
    }
    if (pickupInfo != null && pickupInfo!.claim.id == claimId) {
      return pickupInfo;
    }
    return null;
  }
}

PickupInfoData _approvedPickupData() {
  return PickupInfoData(
    claim: ClaimModel(
      id: 'claim-approved',
      foundReportId: 'found-1',
      claimantId: 'uid-owner',
      claimedClue: 'Ada inisial AL di balik tali oranye.',
      status: 'approved',
      pickupCode: 'CL-8F3A21',
      adminNote: 'Klaim disetujui. Silakan ambil barang di pos dengan membawa KTM.',
      updatedAt: DateTime(2026, 12, 11, 14, 0),
    ),
    itemTitle: 'Kunci motor',
    itemCategory: 'Kunci',
    itemAreaName: 'Perpustakaan Pusat',
    itemEventDate: DateTime(2026, 12, 11),
  );
}

PickupInfoData _completedPickupData() {
  return PickupInfoData(
    claim: ClaimModel(
      id: 'claim-completed',
      foundReportId: 'found-1',
      claimantId: 'uid-owner',
      claimedClue: 'Ada inisial AL di balik tali oranye.',
      status: 'completed',
      pickupCode: 'CL-8F3A21',
      updatedAt: DateTime(2026, 12, 11, 15, 30),
    ),
    itemTitle: 'Kunci motor',
    itemCategory: 'Kunci',
    itemAreaName: 'Perpustakaan Pusat',
    itemEventDate: DateTime(2026, 12, 11),
    handover: HandoverModel(
      id: 'handover-1',
      claimId: 'claim-completed',
      foundReportId: 'found-1',
      adminId: 'uid-admin',
      receiverName: 'Ayu Lestari',
      receiverNim: '2415051001',
      handedOverAt: DateTime(2026, 12, 11, 15, 30),
      notes: 'KTM telah diverifikasi petugas.',
    ),
    adminName: 'Made Adi',
  );
}

void main() {
  group('ClaimProvider T12 Unit Tests (Pengambilan Saya)', () {
    test('memuat data pengambilan approved lengkap dengan pickup_code', () async {
      final repo = FakePickupClaimRepository(pickupInfo: _approvedPickupData());
      final provider = ClaimProvider(repository: repo);

      await provider.loadPickupInfo('claim-approved');

      expect(provider.pickupError, isNull);
      expect(provider.selectedPickupInfo?.claim.isApproved, isTrue);
      expect(provider.selectedPickupInfo?.claim.pickupCode, equals('CL-8F3A21'));
    });

    test('memuat bukti serah terima completed lengkap dengan handover & petugas',
        () async {
      final repo = FakePickupClaimRepository(pickupInfo: _completedPickupData());
      final provider = ClaimProvider(repository: repo);

      await provider.loadPickupInfo('claim-completed');

      expect(provider.pickupError, isNull);
      expect(provider.selectedPickupInfo?.claim.isCompleted, isTrue);
      expect(
        provider.selectedPickupInfo?.handover?.receiverName,
        equals('Ayu Lestari'),
      );
      expect(provider.selectedPickupInfo?.adminName, equals('Made Adi'));
    });
  });

  group('MyPickupScreen Widget Tests (T12 / Layar 12)', () {
    Widget buildTestApp(
      FakePickupClaimRepository repo, {
      required String claimId,
      VoidCallback? onBackToActivity,
      VoidCallback? onBackToCatalog,
    }) {
      return ChangeNotifierProvider<ClaimProvider>(
        create: (_) => ClaimProvider(repository: repo),
        child: MaterialApp(
          home: MyPickupScreen(
            claimId: claimId,
            onBackToActivity: onBackToActivity,
            onBackToCatalog: onBackToCatalog,
          ),
        ),
      );
    }

    testWidgets('menampilkan ErrorRetryView saat gagal muat lalu pulih saat retry',
        (tester) async {
      final repo = FakePickupClaimRepository(
        pickupInfo: _approvedPickupData(),
        shouldFailLoad: true,
      );

      await tester.pumpWidget(buildTestApp(repo, claimId: 'claim-approved'));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.shouldFailLoad = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('CL-8F3A21'), findsOneWidget);
    });

    testWidgets(
      'status approved menampilkan kode pengambilan, lokasi pos, jam layanan, dan kembali ke aktivitas',
      (tester) async {
        var returnedToActivity = false;
        final repo = FakePickupClaimRepository(
          pickupInfo: _approvedPickupData(),
        );

        await tester.pumpWidget(
          buildTestApp(
            repo,
            claimId: 'claim-approved',
            onBackToActivity: () => returnedToActivity = true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pengambilan saya'), findsOneWidget);
        expect(find.text('Klaim disetujui'), findsOneWidget);
        expect(find.text('CL-8F3A21'), findsOneWidget);
        expect(find.text('Kunci motor'), findsOneWidget);
        expect(find.text(CampusConstants.pickupPostLocation), findsOneWidget);
        expect(find.text(CampusConstants.pickupPostHours), findsOneWidget);
        expect(find.text('Bawa KTM asli'), findsOneWidget);

        await tester.ensureVisible(find.text('Kembali ke aktivitas'));
        await tester.tap(find.text('Kembali ke aktivitas'));
        await tester.pumpAndSettle();
        expect(returnedToActivity, isTrue);
      },
    );

    testWidgets(
      'status completed menampilkan bukti serah terima (penerima, NIM, petugas, waktu)',
      (tester) async {
        var returnedToCatalog = false;
        final repo = FakePickupClaimRepository(
          pickupInfo: _completedPickupData(),
        );

        await tester.pumpWidget(
          buildTestApp(
            repo,
            claimId: 'claim-completed',
            onBackToCatalog: () => returnedToCatalog = true,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bukti pengambilan'), findsOneWidget);
        expect(find.text('Barang sudah diambil'), findsOneWidget);
        expect(find.text('Ayu Lestari'), findsOneWidget);
        expect(find.text('2415051001'), findsOneWidget);
        expect(find.text('Made Adi'), findsOneWidget);
        expect(find.text(CampusConstants.pickupPostLocation), findsOneWidget);
        expect(find.textContaining('11 Des 2026'), findsWidgets);

        await tester.tap(find.text('Kembali ke katalog'));
        await tester.pumpAndSettle();
        expect(returnedToCatalog, isTrue);
      },
    );

    testWidgets('status pending menampilkan empty guard Belum siap diambil',
        (tester) async {
      final repo = FakePickupClaimRepository(
        pickupInfo: PickupInfoData(
          claim: const ClaimModel(
            id: 'claim-pending',
            foundReportId: 'found-1',
            claimantId: 'uid-owner',
            claimedClue: 'Ciri rahasia',
            status: 'pending',
          ),
          itemTitle: 'Kunci motor',
          itemCategory: 'Kunci',
          itemAreaName: 'Perpustakaan Pusat',
        ),
      );

      await tester.pumpWidget(buildTestApp(repo, claimId: 'claim-pending'));
      await tester.pumpAndSettle();

      expect(find.text('Belum siap diambil'), findsOneWidget);
    });
  });
}
