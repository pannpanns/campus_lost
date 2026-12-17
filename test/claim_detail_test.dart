import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/features/claim_pickup/providers/claim_provider.dart';
import 'package:campus_lost/features/claim_pickup/repositories/claim_repository.dart';
import 'package:campus_lost/features/claim_pickup/screens/claim_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeClaimDetailRepository implements ClaimRepository {
  FakeClaimDetailRepository({
    this.detail,
    this.shouldFailLoad = false,
  });

  ClaimDetailData? detail;
  bool shouldFailLoad;
  AdditionalProofInput? lastAdditionalInput;
  int additionalSubmitCount = 0;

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
    throw const ClaimFailure('Tidak digunakan pada pengujian T11.');
  }

  @override
  Future<ClaimDetailData?> fetchClaimDetail(String claimId) async {
    if (shouldFailLoad) {
      throw const ClaimFailure('Gagal terhubung ke server saat memuat klaim.');
    }
    if (detail != null && detail!.claim.id == claimId) {
      return detail;
    }
    return null;
  }

  @override
  Future<ClaimDetailData> submitAdditionalProof(
    AdditionalProofInput input,
  ) async {
    lastAdditionalInput = input;
    final current = detail;
    if (current == null || current.claim.id != input.claimId) {
      throw const ClaimFailure('Klaim tidak ditemukan.');
    }
    if (!current.claim.canSubmitAdditionalProof) {
      throw const ClaimFailure(
        'Bukti tambahan untuk klaim ini sudah pernah dikirim.',
      );
    }

    additionalSubmitCount += 1;
    final oldClaim = current.claim;
    // Simulasi RPC submit_additional_claim_proof: bukti awal tetap utuh, status kembali pending.
    final updatedClaim = ClaimModel(
      id: oldClaim.id,
      foundReportId: oldClaim.foundReportId,
      lostReportId: oldClaim.lostReportId,
      claimantId: oldClaim.claimantId,
      claimedClue: oldClaim.claimedClue,
      proofPhotoUrl: oldClaim.proofPhotoUrl,
      additionalNote: input.additionalNote,
      additionalProofPhotoUrl: input.localPhotoPath != null
          ? 'claims/${input.claimantId}/additional_proof.jpg'
          : null,
      additionalProofSubmittedAt: DateTime(2026, 12, 12, 10, 0),
      status: 'pending',
      adminNote: oldClaim.adminNote,
      pickupCode: oldClaim.pickupCode,
      createdAt: oldClaim.createdAt,
      updatedAt: DateTime(2026, 12, 12, 10, 0),
    );

    detail = ClaimDetailData(
      claim: updatedClaim,
      itemTitle: current.itemTitle,
      itemCategory: current.itemCategory,
      itemAreaName: current.itemAreaName,
      itemEventDate: current.itemEventDate,
      itemPublicPhotoUrl: current.itemPublicPhotoUrl,
      initialProofSignedUrl: current.initialProofSignedUrl,
      additionalProofSignedUrl: updatedClaim.additionalProofPhotoUrl != null
          ? 'https://example.com/signed-additional.jpg'
          : null,
    );
    return detail!;
  }

  @override
  Future<PickupInfoData?> fetchPickupInfo(String claimId) async => null;
}

ClaimDetailData _sampleClaimDetail({
  String status = 'need_more_proof',
  String? adminNote = 'Ada foto lama kunci ini?',
  DateTime? additionalProofSubmittedAt,
}) {
  return ClaimDetailData(
    claim: ClaimModel(
      id: 'claim-1',
      foundReportId: 'found-1',
      claimantId: 'uid-owner',
      claimedClue: 'Ada inisial AL di balik tali oranye.',
      proofPhotoUrl: 'claims/uid-owner/initial.jpg',
      additionalProofSubmittedAt: additionalProofSubmittedAt,
      status: status,
      adminNote: adminNote,
      createdAt: DateTime(2026, 12, 11, 9, 0),
      updatedAt: DateTime(2026, 12, 11, 13, 40),
    ),
    itemTitle: 'Kunci motor',
    itemCategory: 'Kunci',
    itemAreaName: 'Perpustakaan Pusat',
    itemEventDate: DateTime(2026, 12, 11),
  );
}

void main() {
  group('ClaimProvider T11 Unit Tests (Detail & Bukti Tambahan)', () {
    test('menolak catatan tambahan kosong/spasi jika tidak ada foto', () async {
      final repo = FakeClaimDetailRepository(detail: _sampleClaimDetail());
      final provider = ClaimProvider(repository: repo);
      await provider.loadClaimDetail('claim-1');

      final result = await provider.submitAdditionalProof(
        claimantId: 'uid-owner',
        additionalNote: '    ',
      );

      expect(result, isNull);
      expect(provider.additionalProofError, contains('Isi catatan tambahan'));
      expect(repo.additionalSubmitCount, equals(0));
    });

    test(
      'kirim bukti tambahan saat need_more_proof mengembalikan status ke pending tanpa ubah jawaban awal dan hanya 1x',
      () async {
        final repo = FakeClaimDetailRepository(detail: _sampleClaimDetail());
        final provider = ClaimProvider(repository: repo);
        await provider.loadClaimDetail('claim-1');

        final updated = await provider.submitAdditionalProof(
          claimantId: 'uid-owner',
          additionalNote: '  Ini foto kunci saya minggu lalu.  ',
        );

        expect(updated, isNotNull);
        expect(updated?.claim.status, equals('pending'));
        expect(
          updated?.claim.claimedClue,
          equals('Ada inisial AL di balik tali oranye.'),
        );
        expect(
          updated?.claim.proofPhotoUrl,
          equals('claims/uid-owner/initial.jpg'),
        );
        expect(
          updated?.claim.additionalNote,
          equals('Ini foto kunci saya minggu lalu.'),
        );
        expect(updated?.claim.canSubmitAdditionalProof, isFalse);

        // Percobaan kirim kedua kalinya ditolak
        final secondTry = await provider.submitAdditionalProof(
          claimantId: 'uid-owner',
          additionalNote: 'Bukti kedua',
        );
        expect(secondTry, isNull);
        expect(repo.additionalSubmitCount, equals(1));
      },
    );

    test('menolak kirim bukti tambahan saat status rejected', () async {
      final repo = FakeClaimDetailRepository(
        detail: _sampleClaimDetail(
          status: 'rejected',
          adminNote: 'Ciri rahasia tidak cocok dengan barang temuan.',
        ),
      );
      final provider = ClaimProvider(repository: repo);
      await provider.loadClaimDetail('claim-1');

      final res = await provider.submitAdditionalProof(
        claimantId: 'uid-owner',
        additionalNote: 'Coba kirim lagi',
      );

      expect(res, isNull);
      expect(provider.additionalProofError, contains('Perlu Bukti'));
    });
  });

  group('ClaimDetailScreen Widget Tests (T11 / Layar 11)', () {
    Widget buildTestApp(
      FakeClaimDetailRepository repo, {
      VoidCallback? onViewActivity,
    }) {
      return ChangeNotifierProvider<ClaimProvider>(
        create: (_) => ClaimProvider(repository: repo),
        child: MaterialApp(
          home: ClaimDetailScreen(
            claimId: 'claim-1',
            claimantId: 'uid-owner',
            onViewActivity: onViewActivity,
          ),
        ),
      );
    }

    testWidgets('menampilkan ErrorRetryView saat gagal muat lalu pulih saat retry',
        (tester) async {
      final repo = FakeClaimDetailRepository(
        detail: _sampleClaimDetail(),
        shouldFailLoad: true,
      );
      await tester.pumpWidget(buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.shouldFailLoad = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('Ada foto lama kunci ini?'), findsOneWidget);
    });

    testWidgets(
      'status need_more_proof tampilkan jawaban awal read-only, tolak spasi, dan kirim bukti tambahan sukses',
      (tester) async {
        var activityOpened = false;
        final repo = FakeClaimDetailRepository(detail: _sampleClaimDetail());
        await tester.pumpWidget(
          buildTestApp(repo, onViewActivity: () => activityOpened = true),
        );
        await tester.pumpAndSettle();

        expect(find.text('Perlu bukti'), findsOneWidget);
        expect(find.text('Ada foto lama kunci ini?'), findsOneWidget);
        expect(
          find.text('Ada inisial AL di balik tali oranye.'),
          findsOneWidget,
        );

        // Hanya 1 TextFormField (catatan tambahan) — jawaban awal bersifat read-only Text
        expect(find.byType(TextFormField), findsOneWidget);

        await tester.enterText(find.byType(TextFormField), '   ');
        await tester.ensureVisible(find.text('Kirim bukti tambahan'));
        await tester.tap(find.text('Kirim bukti tambahan'));
        await tester.pumpAndSettle();

        expect(
          find.text('Isi catatan tambahan atau lampirkan foto bukti susulan.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byType(TextFormField),
          'Ini foto kunci saya minggu lalu.',
        );
        await tester.ensureVisible(find.text('Kirim bukti tambahan'));
        await tester.tap(find.text('Kirim bukti tambahan'));
        await tester.pumpAndSettle();

        expect(find.text('Bukti tambahan terkirim'), findsOneWidget);
        expect(repo.additionalSubmitCount, equals(1));

        await tester.tap(find.text('Lihat aktivitas'));
        await tester.pumpAndSettle();
        expect(activityOpened, isTrue);
      },
    );

    testWidgets(
      'status rejected tampilkan alasan admin tanpa tombol kirim bukti atau klaim ulang',
      (tester) async {
        final repo = FakeClaimDetailRepository(
          detail: _sampleClaimDetail(
            status: 'rejected',
            adminNote: 'Barang telah disetujui untuk pemilik lain.',
          ),
        );
        await tester.pumpWidget(buildTestApp(repo));
        await tester.pumpAndSettle();

        expect(find.text('Ditolak'), findsOneWidget);
        expect(
          find.text('Barang telah disetujui untuk pemilik lain.'),
          findsOneWidget,
        );
        expect(
          find.text('Ada inisial AL di balik tali oranye.'),
          findsOneWidget,
        );
        expect(find.text('Kirim bukti tambahan'), findsNothing);
        expect(find.text('Ajukan klaim'), findsNothing);
        expect(find.byType(TextFormField), findsNothing);
      },
    );
  });
}
