import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/features/admin_ops/providers/review_claims_provider.dart';
import 'package:campus_lost/features/admin_ops/repositories/review_claims_repository.dart';
import 'package:campus_lost/features/admin_ops/screens/review_claims_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeReviewClaimsRepository implements ReviewClaimsRepository {
  FakeReviewClaimsRepository({
    List<ReviewClaimItem>? initialQueue,
    this.shouldFailLoad = false,
  }) : _items = List<ReviewClaimItem>.from(
          initialQueue ?? <ReviewClaimItem>[],
        );

  final List<ReviewClaimItem> _items;
  bool shouldFailLoad;
  final List<String> autoRejectedIds = <String>[];
  String? lastRequestedNote;
  String? lastRejectedReason;

  @override
  Future<List<ReviewClaimItem>> fetchReviewQueue() async {
    if (shouldFailLoad) {
      throw const ReviewClaimsFailure('Gagal terhubung ke server antrean klaim.');
    }
    return _items
        .where(
          (item) =>
              item.claim.status == 'pending' ||
              item.claim.status == 'need_more_proof',
        )
        .toList();
  }

  @override
  Future<String> approveClaimExclusively({
    required String claimId,
    String? adminNote,
  }) async {
    final idx = _items.indexWhere((e) => e.claim.id == claimId);
    if (idx == -1) {
      throw const ReviewClaimsFailure('Klaim tidak ditemukan.');
    }
    final winner = _items[idx];
    const code = 'CL-8F3A21';

    // Simulasi RPC approve_claim_exclusively: setujui pemenang & tolak klaim lain barang sama.
    _items[idx] = _replaceClaim(
      winner,
      status: 'approved',
      pickupCode: code,
      adminNote: adminNote ?? 'Klaim disetujui.',
    );

    for (var i = 0; i < _items.length; i++) {
      final candidate = _items[i];
      if (candidate.claim.id != claimId &&
          candidate.claim.foundReportId == winner.claim.foundReportId &&
          (candidate.claim.status == 'pending' ||
              candidate.claim.status == 'need_more_proof')) {
        autoRejectedIds.add(candidate.claim.id);
        _items[i] = _replaceClaim(
          candidate,
          status: 'rejected',
          adminNote: 'Barang telah disetujui untuk pemilik lain.',
        );
      }
    }

    return code;
  }

  @override
  Future<void> requestMoreProof({
    required String claimId,
    required String adminNote,
  }) async {
    final idx = _items.indexWhere((e) => e.claim.id == claimId);
    if (idx == -1) {
      throw const ReviewClaimsFailure('Klaim tidak ditemukan.');
    }
    final item = _items[idx];
    if (!item.canRequestMoreProof) {
      throw const ReviewClaimsFailure(
        'Permintaan bukti tambahan hanya diperbolehkan maksimal 1 kali per klaim.',
      );
    }
    lastRequestedNote = adminNote;
    _items[idx] = _replaceClaim(
      item,
      status: 'need_more_proof',
      adminNote: adminNote,
    );
  }

  @override
  Future<void> rejectClaim({
    required String claimId,
    required String reason,
  }) async {
    final idx = _items.indexWhere((e) => e.claim.id == claimId);
    if (idx == -1) {
      throw const ReviewClaimsFailure('Klaim tidak ditemukan.');
    }
    lastRejectedReason = reason;
    _items[idx] = _replaceClaim(
      _items[idx],
      status: 'rejected',
      adminNote: reason,
    );
  }

  ReviewClaimItem _replaceClaim(
    ReviewClaimItem old, {
    required String status,
    String? adminNote,
    String? pickupCode,
  }) {
    return ReviewClaimItem(
      claim: ClaimModel(
        id: old.claim.id,
        foundReportId: old.claim.foundReportId,
        lostReportId: old.claim.lostReportId,
        claimantId: old.claim.claimantId,
        claimedClue: old.claim.claimedClue,
        proofPhotoUrl: old.claim.proofPhotoUrl,
        additionalNote: old.claim.additionalNote,
        additionalProofPhotoUrl: old.claim.additionalProofPhotoUrl,
        additionalProofSubmittedAt: old.claim.additionalProofSubmittedAt,
        status: status,
        adminNote: adminNote ?? old.claim.adminNote,
        pickupCode: pickupCode ?? old.claim.pickupCode,
        createdAt: old.claim.createdAt,
        updatedAt: DateTime(2026, 12, 12, 14, 0),
      ),
      itemTitle: old.itemTitle,
      itemCategory: old.itemCategory,
      itemAreaName: old.itemAreaName,
      itemEventDate: old.itemEventDate,
      itemPublicPhotoUrl: old.itemPublicPhotoUrl,
      secretClue: old.secretClue,
      finderOriginalPhotoSignedUrl: old.finderOriginalPhotoSignedUrl,
      claimantName: old.claimantName,
      claimantNim: old.claimantNim,
      initialProofSignedUrl: old.initialProofSignedUrl,
      additionalProofSignedUrl: old.additionalProofSignedUrl,
    );
  }
}

const UserProfile _adminProfile = UserProfile(
  id: 'uid-admin',
  nim: '0000000001',
  fullName: 'Made Adi',
  facultyMajor: 'Pos Keamanan',
  role: 'admin',
);

ReviewClaimItem _sampleReviewItem({
  String id = 'claim-a',
  String foundReportId = 'found-1',
  String claimantId = 'uid-ayu',
  String claimantName = 'Ayu Lestari',
  String claimantNim = '2415051001',
  String claimedClue = 'Ada inisial AL di balik tali oranye.',
  String status = 'pending',
  String? proofPhotoUrl = 'claims/uid-ayu/proof.jpg',
  String? additionalNote,
  DateTime? additionalProofSubmittedAt,
}) {
  return ReviewClaimItem(
    claim: ClaimModel(
      id: id,
      foundReportId: foundReportId,
      claimantId: claimantId,
      claimedClue: claimedClue,
      proofPhotoUrl: proofPhotoUrl,
      additionalNote: additionalNote,
      additionalProofSubmittedAt: additionalProofSubmittedAt,
      status: status,
      createdAt: DateTime(2026, 12, 11, 10, 0),
    ),
    itemTitle: 'Kunci motor',
    itemCategory: 'Kunci',
    itemAreaName: 'Perpustakaan Pusat',
    itemEventDate: DateTime(2026, 12, 11),
    secretClue: 'Inisial AL di balik tali oranye.',
    claimantName: claimantName,
    claimantNim: claimantNim,
  );
}

void main() {
  group('ReviewClaimsProvider Unit Tests (T14)', () {
    test(
      'approveClaim menghasilkan pickup_code dan otomatis menolak klaim pesaing pada barang sama',
      () async {
        final claimA = _sampleReviewItem(id: 'claim-a', claimantName: 'Ayu Lestari');
        final claimC = _sampleReviewItem(
          id: 'claim-c',
          claimantId: 'uid-c',
          claimantName: 'Budi Santoso',
          claimantNim: '2415051099',
          claimedClue: 'Tebakan kurang tepat',
        );
        final repo = FakeReviewClaimsRepository(
          initialQueue: <ReviewClaimItem>[claimA, claimC],
        );
        final provider = ReviewClaimsProvider(repository: repo);

        await provider.loadQueue();
        expect(provider.queue.length, equals(2));
        expect(provider.competingClaimsCountFor(claimA), equals(1));

        final code = await provider.approveClaim(item: claimA);

        expect(code, equals('CL-8F3A21'));
        expect(repo.autoRejectedIds, contains('claim-c'));
        expect(provider.queue, isEmpty);
      },
    );

    test(
      'requestMoreProof menolak catatan spasi dan membatasi maks. 1 kali per klaim',
      () async {
        final claimOnce = _sampleReviewItem(
          id: 'claim-1',
          additionalProofSubmittedAt: DateTime(2026, 12, 12, 9, 0),
          additionalNote: 'Ini foto kunci minggu lalu.',
        );
        final claimFresh = _sampleReviewItem(id: 'claim-2');
        final repo = FakeReviewClaimsRepository(
          initialQueue: <ReviewClaimItem>[claimFresh, claimOnce],
        );
        final provider = ReviewClaimsProvider(repository: repo);
        await provider.loadQueue();

        // Tolak catatan hanya spasi
        final bad = await provider.requestMoreProof(
          item: claimFresh,
          adminNote: '   ',
        );
        expect(bad, isFalse);
        expect(provider.actionError, contains('Isi catatan petugas'));

        // Berhasil pertama kali
        final ok = await provider.requestMoreProof(
          item: claimFresh,
          adminNote: 'Ada foto lama kunci ini?',
        );
        expect(ok, isTrue);
        expect(repo.lastRequestedNote, equals('Ada foto lama kunci ini?'));

        // Ditolak jika bukti tambahan sudah pernah dikirim (maks. 1x)
        final secondAttempt = await provider.requestMoreProof(
          item: claimOnce,
          adminNote: 'Minta bukti kedua kalinya',
        );
        expect(secondAttempt, isFalse);
        expect(provider.actionError, contains('maksimal 1 kali'));
      },
    );

    test('rejectClaim menolak alasan kosong dan mencatat alasan valid', () async {
      final claim = _sampleReviewItem(id: 'claim-r');
      final repo = FakeReviewClaimsRepository(
        initialQueue: <ReviewClaimItem>[claim],
      );
      final provider = ReviewClaimsProvider(repository: repo);
      await provider.loadQueue();

      final bad = await provider.rejectClaim(item: claim, reason: '  ');
      expect(bad, isFalse);
      expect(provider.actionError, contains('wajib diisi'));

      final ok = await provider.rejectClaim(
        item: claim,
        reason: 'Ciri rahasia tidak cocok dengan barang temuan.',
      );
      expect(ok, isTrue);
      expect(
        repo.lastRejectedReason,
        equals('Ciri rahasia tidak cocok dengan barang temuan.'),
      );
      expect(provider.queue, isEmpty);
    });
  });

  group('ReviewClaimsScreen Widget Tests (T14 / Layar 14)', () {
    Widget buildTestApp(FakeReviewClaimsRepository repo) {
      return ChangeNotifierProvider<ReviewClaimsProvider>(
        create: (_) => ReviewClaimsProvider(repository: repo),
        child: const MaterialApp(
          home: Scaffold(
            body: ReviewClaimsScreen(adminProfile: _adminProfile),
          ),
        ),
      );
    }

    testWidgets('menampilkan ErrorRetryView saat gagal muat lalu pulih',
        (tester) async {
      final repo = FakeReviewClaimsRepository(
        initialQueue: <ReviewClaimItem>[_sampleReviewItem()],
        shouldFailLoad: true,
      );

      await tester.pumpWidget(buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(find.text('Coba Lagi'), findsOneWidget);

      repo.shouldFailLoad = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Inisial AL di balik tali oranye.'), findsOneWidget);
      expect(find.text('Ada inisial AL di balik tali oranye.'), findsOneWidget);
    });

    testWidgets(
      'membuka Layar 27 foto bukti, lalu menyetujui klaim eksklusif lewat Layar 24',
      (tester) async {
        final claimA = _sampleReviewItem(id: 'claim-a');
        final claimC = _sampleReviewItem(
          id: 'claim-c',
          claimantId: 'uid-c',
          claimantName: 'Budi Santoso',
          claimantNim: '2415051099',
        );
        final repo = FakeReviewClaimsRepository(
          initialQueue: <ReviewClaimItem>[claimA, claimC],
        );

        await tester.pumpWidget(buildTestApp(repo));
        await tester.pumpAndSettle();

        // Buka Layar 27 · Bukti kepemilikan
        await tester.ensureVisible(find.text('Lihat foto bukti'));
        await tester.tap(find.text('Lihat foto bukti'));
        await tester.pumpAndSettle();
        expect(find.text('Bukti kepemilikan'), findsOneWidget);

        await tester.tap(find.text('Kembali ke pemeriksaan'));
        await tester.pumpAndSettle();

        // Setujui klaim → buka Layar 24 Persetujuan klaim
        await tester.ensureVisible(find.text('Setujui klaim'));
        await tester.tap(find.text('Setujui klaim'));
        await tester.pumpAndSettle();

        expect(find.text('Persetujuan klaim'), findsOneWidget);
        expect(find.text('Setujui klaim Ayu?'), findsOneWidget);

        await tester.tap(find.text('Ya, setujui klaim'));
        await tester.pumpAndSettle();

        expect(repo.autoRejectedIds, contains('claim-c'));
        expect(find.text('Tidak ada klaim menunggu'), findsOneWidget);
      },
    );

    testWidgets(
      'menolak klaim membuka Layar 26 Alasan penolakan, tolak spasi, lalu konfirmasi',
      (tester) async {
        final repo = FakeReviewClaimsRepository(
          initialQueue: <ReviewClaimItem>[_sampleReviewItem(id: 'claim-x')],
        );

        await tester.pumpWidget(buildTestApp(repo));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Tolak klaim'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Tolak klaim'));
        await tester.pumpAndSettle();

        expect(find.text('Alasan penolakan'), findsOneWidget);

        await tester.enterText(find.byType(TextFormField), '   ');
        await tester.tap(find.text('Konfirmasi penolakan'));
        await tester.pumpAndSettle();
        expect(find.text('Alasan penolakan wajib diisi.'), findsOneWidget);

        await tester.enterText(
          find.byType(TextFormField),
          'Jawaban tidak sesuai ciri rahasia penemu.',
        );
        await tester.tap(find.text('Konfirmasi penolakan'));
        await tester.pumpAndSettle();

        expect(
          repo.lastRejectedReason,
          equals('Jawaban tidak sesuai ciri rahasia penemu.'),
        );
        expect(find.text('Tidak ada klaim menunggu'), findsOneWidget);
      },
    );
  });
}
