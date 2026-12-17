import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/features/claim_pickup/providers/claim_provider.dart';
import 'package:campus_lost/features/claim_pickup/repositories/claim_repository.dart';
import 'package:campus_lost/features/claim_pickup/screens/submit_claim_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeClaimRepository implements ClaimRepository {
  FakeClaimRepository({
    this.existingClaim,
    this.openLostReports = const <ReportModel>[],
    this.shouldFailLoad = false,
    this.shouldFailSubmitDuplicate = false,
  });

  ClaimModel? existingClaim;
  List<ReportModel> openLostReports;
  bool shouldFailLoad;
  bool shouldFailSubmitDuplicate;
  SubmitClaimInput? lastSubmitInput;
  final List<ClaimModel> createdClaims = <ClaimModel>[];

  @override
  Future<ClaimModel?> fetchExistingClaimForItem({
    required String foundReportId,
    required String claimantId,
  }) async {
    if (shouldFailLoad) {
      throw const ClaimFailure('Koneksi terputus saat memeriksa status klaim.');
    }
    if (existingClaim != null &&
        existingClaim!.foundReportId == foundReportId &&
        existingClaim!.claimantId == claimantId) {
      return existingClaim;
    }
    return null;
  }

  @override
  Future<List<ReportModel>> fetchMyOpenLostReports(String claimantId) async {
    if (shouldFailLoad) {
      throw const ClaimFailure('Gagal memuat laporan kehilangan.');
    }
    return openLostReports;
  }

  @override
  Future<ClaimModel> submitClaim(SubmitClaimInput input) async {
    lastSubmitInput = input;
    if (shouldFailSubmitDuplicate ||
        createdClaims.any(
          (c) =>
              c.foundReportId == input.foundReportId &&
              c.claimantId == input.claimantId,
        )) {
      throw const ClaimFailure(
        'Kamu sudah pernah mengajukan klaim untuk barang ini.',
        isDuplicate: true,
      );
    }

    final created = ClaimModel(
      id: 'claim-${createdClaims.length + 1}',
      foundReportId: input.foundReportId,
      lostReportId: input.lostReportId,
      claimantId: input.claimantId,
      claimedClue: input.claimedClue,
      proofPhotoUrl: input.localPhotoPath != null
          ? 'claims/${input.claimantId}/proof.jpg'
          : null,
      status: 'pending',
    );
    createdClaims.add(created);
    existingClaim = created;
    return created;
  }

  @override
  Future<ClaimDetailData?> fetchClaimDetail(String claimId) async => null;

  @override
  Future<ClaimDetailData> submitAdditionalProof(
    AdditionalProofInput input,
  ) async {
    throw const ClaimFailure('Tidak digunakan pada pengujian T10.');
  }

  @override
  Future<PickupInfoData?> fetchPickupInfo(String claimId) async => null;
}

ReportModel _sampleFoundItem({
  String id = 'found-1',
  String userId = 'uid-finder',
  String status = 'published',
}) {
  return ReportModel(
    id: id,
    userId: userId,
    type: 'found',
    category: 'Kunci',
    title: 'Kunci motor',
    publicDescription: 'Ditemukan kunci motor dengan tali oranye di dekat rak buku.',
    areaName: 'Perpustakaan Pusat',
    eventDate: DateTime(2026, 12, 11),
    status: status,
  );
}

ReportModel _sampleLostReport({
  String id = 'lost-1',
  String userId = 'uid-owner',
  String status = 'open',
  String title = 'Kunci motor',
}) {
  return ReportModel(
    id: id,
    userId: userId,
    type: 'lost',
    category: 'Kunci',
    title: title,
    publicDescription: 'Hilang sekitar area perpustakaan.',
    areaName: 'Perpustakaan Pusat',
    eventDate: DateTime(2026, 12, 10),
    status: status,
  );
}

void main() {
  group('ClaimProvider Unit Tests (T10)', () {
    test('menolak ciri khusus kosong, hanya spasi, atau kurang dari 3 karakter',
        () async {
      final repo = FakeClaimRepository();
      final provider = ClaimProvider(repository: repo);
      final foundItem = _sampleFoundItem();

      final r1 = await provider.submitClaim(
        foundItem: foundItem,
        claimantId: 'uid-owner',
        claimedClue: '    ',
      );
      expect(r1, isNull);
      expect(provider.submitError, contains('wajib diisi'));

      final r2 = await provider.submitClaim(
        foundItem: foundItem,
        claimantId: 'uid-owner',
        claimedClue: ' ab ',
      );
      expect(r2, isNull);
      expect(provider.submitError, contains('minimal 3 karakter'));
      expect(repo.lastSubmitInput, isNull);
    });

    test('hanya menawarkan laporan kehilangan open milik pengaju sendiri',
        () async {
      final repo = FakeClaimRepository(
        openLostReports: <ReportModel>[
          _sampleLostReport(id: 'lost-open', userId: 'uid-owner', status: 'open'),
          _sampleLostReport(
            id: 'lost-resolved',
            userId: 'uid-owner',
            status: 'resolved',
          ),
          _sampleLostReport(
            id: 'lost-other-user',
            userId: 'uid-other',
            status: 'open',
          ),
        ],
      );
      final provider = ClaimProvider(repository: repo);

      await provider.prepareClaimForm(
        foundReportId: 'found-1',
        claimantId: 'uid-owner',
      );

      expect(provider.myOpenLostReports.length, equals(1));
      expect(provider.myOpenLostReports.first.id, equals('lost-open'));
    });

    test('mengirim klaim valid dengan trim, tautan lost_report_id, dan blokir klaim ganda',
        () async {
      final repo = FakeClaimRepository(
        openLostReports: <ReportModel>[
          _sampleLostReport(id: 'lost-1', userId: 'uid-owner', status: 'open'),
        ],
      );
      final provider = ClaimProvider(repository: repo);
      final foundItem = _sampleFoundItem();

      await provider.prepareClaimForm(
        foundReportId: foundItem.id,
        claimantId: 'uid-owner',
      );

      final created = await provider.submitClaim(
        foundItem: foundItem,
        claimantId: 'uid-owner',
        claimedClue: '  Ada inisial AL di balik tali oranye.  ',
        lostReportId: 'lost-1',
      );

      expect(created, isNotNull);
      expect(created?.status, equals('pending'));
      expect(repo.lastSubmitInput?.claimedClue,
          equals('Ada inisial AL di balik tali oranye.'));
      expect(repo.lastSubmitInput?.lostReportId, equals('lost-1'));

      // Percobaan klaim kedua pada barang sama langsung ditolak
      final second = await provider.submitClaim(
        foundItem: foundItem,
        claimantId: 'uid-owner',
        claimedClue: 'Percobaan kedua',
      );
      expect(second, isNull);
      expect(provider.submitError, contains('sudah pernah mengajukan klaim'));
    });

    test('menolak klaim pada barang temuan milik diri sendiri', () async {
      final repo = FakeClaimRepository();
      final provider = ClaimProvider(repository: repo);
      final ownItem = _sampleFoundItem(userId: 'uid-owner');

      final result = await provider.submitClaim(
        foundItem: ownItem,
        claimantId: 'uid-owner',
        claimedClue: 'Ciri rahasia milik sendiri',
      );

      expect(result, isNull);
      expect(provider.submitError, contains('temuanmu sendiri'));
    });
  });

  group('SubmitClaimScreen Widget Tests (T10 / Layar 10)', () {
    Widget buildTestApp(
      FakeClaimRepository repo, {
      ReportModel? foundItem,
      VoidCallback? onViewActivity,
    }) {
      return ChangeNotifierProvider<ClaimProvider>(
        create: (_) => ClaimProvider(repository: repo),
        child: MaterialApp(
          home: SubmitClaimScreen(
            foundItem: foundItem ?? _sampleFoundItem(),
            claimantId: 'uid-owner',
            onViewActivity: onViewActivity,
          ),
        ),
      );
    }

    testWidgets('menampilkan error + Coba Lagi saat gagal memuat, lalu pulih',
        (tester) async {
      final repo = FakeClaimRepository(shouldFailLoad: true);
      await tester.pumpWidget(buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.shouldFailLoad = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Kunci motor'), findsOneWidget);
      expect(find.text('Kirim klaim'), findsOneWidget);
    });

    testWidgets('menolak spasi kosong lalu berhasil kirim klaim ke layar sukses',
        (tester) async {
      var activityOpened = false;
      final repo = FakeClaimRepository(
        openLostReports: <ReportModel>[
          _sampleLostReport(id: 'lost-1', userId: 'uid-owner'),
        ],
      );

      await tester.pumpWidget(
        buildTestApp(
          repo,
          onViewActivity: () => activityOpened = true,
        ),
      );
      await tester.pumpAndSettle();

      // Uji validasi input hanya spasi
      await tester.enterText(find.byType(TextFormField), '    ');
      await tester.ensureVisible(find.text('Kirim klaim'));
      await tester.tap(find.text('Kirim klaim'));
      await tester.pumpAndSettle();

      expect(find.text('Ciri khusus barang wajib diisi.'), findsOneWidget);
      expect(repo.createdClaims, isEmpty);

      // Isi ciri khusus valid lalu kirim
      await tester.enterText(
        find.byType(TextFormField),
        'Ada inisial AL di balik tali oranye.',
      );
      await tester.ensureVisible(find.text('Kirim klaim'));
      await tester.tap(find.text('Kirim klaim'));
      await tester.pumpAndSettle();

      expect(find.text('Klaim terkirim'), findsOneWidget);
      expect(find.text('Menunggu pemeriksaan'), findsOneWidget);
      expect(repo.createdClaims.length, equals(1));

      await tester.tap(find.text('Lihat aktivitas'));
      await tester.pumpAndSettle();
      expect(activityOpened, isTrue);
    });

    testWidgets('memblokir form jika mahasiswa sudah pernah mengklaim barang sama',
        (tester) async {
      final repo = FakeClaimRepository(
        existingClaim: const ClaimModel(
          id: 'claim-existing',
          foundReportId: 'found-1',
          claimantId: 'uid-owner',
          claimedClue: 'Sudah pernah klaim',
          status: 'pending',
        ),
      );

      await tester.pumpWidget(buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Klaim sudah pernah diajukan'), findsOneWidget);
      expect(find.text('Kirim klaim'), findsNothing);
    });
  });
}
