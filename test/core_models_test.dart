import 'package:campus_lost/core/config/app_env.dart';
import 'package:campus_lost/core/models/claim_model.dart';
import 'package:campus_lost/core/models/local_draft_model.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Core Models & Config Tests', () {
    test('AppEnv isConfigured false tanpa --dart-define', () {
      expect(AppEnv.isConfigured, isFalse);
    });

    test('UserProfile.fromJson mengenali peran student dan admin', () {
      final student = UserProfile.fromJson(<String, dynamic>{
        'id': 'uid-1',
        'nim': '2415051069',
        'full_name': 'Putu Evan Jagadish Satriana',
        'faculty_major': 'FTK / Ilmu Komputer',
        'role': 'student',
      });
      expect(student.isStudent, isTrue);
      expect(student.isAdmin, isFalse);

      final admin = UserProfile.fromJson(<String, dynamic>{
        'id': 'uid-admin',
        'nim': '0000000001',
        'full_name': 'Petugas Pos',
        'faculty_major': 'Pos Keamanan',
        'role': 'admin',
      });
      expect(admin.isAdmin, isTrue);
    });

    test('ReportModel membedakan status found dan published', () {
      final report = ReportModel.fromJson(<String, dynamic>{
        'id': 'rep-1',
        'user_id': 'uid-2',
        'type': 'found',
        'category': 'Kunci',
        'title': 'Kunci motor Honda',
        'public_description': 'Ditemukan di dekat rak buku',
        'area_name': 'Perpustakaan Pusat',
        'event_date': '2026-12-15',
        'status': 'published',
      });
      expect(report.isFound, isTrue);
      expect(report.isPublished, isTrue);
    });

    test('ClaimModel canSubmitAdditionalProof hanya aktif 1 kali', () {
      final canSubmit = ClaimModel.fromJson(<String, dynamic>{
        'id': 'cl-1',
        'found_report_id': 'rep-1',
        'claimant_id': 'uid-1',
        'claimed_clue': 'Gantungan warna biru',
        'status': 'need_more_proof',
        'additional_proof_submitted_at': null,
      });
      expect(canSubmit.canSubmitAdditionalProof, isTrue);

      final alreadySubmitted = ClaimModel.fromJson(<String, dynamic>{
        'id': 'cl-2',
        'found_report_id': 'rep-1',
        'claimant_id': 'uid-1',
        'claimed_clue': 'Gantungan warna biru',
        'status': 'need_more_proof',
        'additional_proof_submitted_at': '2026-12-15T08:00:00Z',
      });
      expect(alreadySubmitted.canSubmitAdditionalProof, isFalse);
    });

    test('LocalDraftModel menyimpan dan memulihkan user_id dengan tepat', () {
      final draft = LocalDraftModel(
        clientDraftId: 'draft-uuid-1',
        userId: 'uid-2415051069',
        type: 'found',
        category: 'Kunci',
        title: 'Kunci motor',
        publicDescription: 'Ditemukan di parkiran',
        secretClue: 'Tulisan Bali di gantungan',
        areaName: 'Parkiran Utama',
        eventDate: DateTime(2026, 12, 15),
        localPhotoPath: '/docs/draft_photos/abc.jpg',
        syncStatus: 'draft',
        updatedAt: DateTime(2026, 12, 15, 9, 30),
      );

      final restored = LocalDraftModel.fromMap(draft.toMap());
      expect(restored.userId, equals('uid-2415051069'));
      expect(restored.clientDraftId, equals('draft-uuid-1'));
      expect(restored.secretClue, equals('Tulisan Bali di gantungan'));
      expect(restored.isFound, isTrue);
      expect(restored.isSent, isFalse);
    });
  });
}
