import 'package:campus_lost/app.dart';
import 'package:campus_lost/core/models/report_model.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/features/admin_ops/repositories/handover_repository.dart';
import 'package:campus_lost/features/admin_ops/repositories/receive_items_repository.dart';
import 'package:campus_lost/features/admin_ops/repositories/review_claims_repository.dart';
import 'package:campus_lost/features/auth_activity/providers/auth_provider.dart';
import 'package:campus_lost/features/auth_activity/repositories/activity_repository.dart';
import 'package:campus_lost/features/auth_activity/repositories/auth_repository.dart';
import 'package:campus_lost/features/catalog_match/repositories/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _StubCatalogRepository implements CatalogRepository {
  @override
  Future<List<ReportModel>> fetchPublishedFoundItems({
    String? query,
    String? category,
    String? areaName,
  }) async =>
      <ReportModel>[];

  @override
  Future<ReportModel?> fetchPublishedItemById(String reportId) async => null;

  @override
  Future<List<ReportModel>> fetchMyOpenLostReports(String userId) async =>
      <ReportModel>[];
}

class _StubReceiveItemsRepository implements ReceiveItemsRepository {
  @override
  Future<List<FoundModerationItem>> fetchModerationQueue() async =>
      <FoundModerationItem>[];

  @override
  Future<void> markAsReceived(String reportId) async {}

  @override
  Future<void> publishItem({
    required FoundModerationItem item,
    required String publicDescription,
    required bool showPhotoInCatalog,
    String? replacementLocalPhotoPath,
  }) async {}

  @override
  Future<void> rejectItem({
    required String reportId,
    required String reason,
  }) async {}
}

class _StubReviewClaimsRepository implements ReviewClaimsRepository {
  @override
  Future<List<ReviewClaimItem>> fetchReviewQueue() async =>
      <ReviewClaimItem>[];

  @override
  Future<String> approveClaimExclusively({
    required String claimId,
    String? adminNote,
  }) async =>
      'CL-TEST01';

  @override
  Future<void> requestMoreProof({
    required String claimId,
    required String adminNote,
  }) async {}

  @override
  Future<void> rejectClaim({
    required String claimId,
    required String reason,
  }) async {}
}

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.initialUser});

  UserProfile? initialUser;
  UserProfile? _activeUser;
  final Set<String> _usedNims = <String>{'2415051069'};
  final Set<String> _usedEmails = <String>{
    'evan@campus.ac.id',
    'admin@campus.ac.id',
  };

  static const UserProfile studentProfile = UserProfile(
    id: 'uid-student',
    nim: '2415051069',
    fullName: 'Putu Evan Jagadish Satriana',
    facultyMajor: 'FTK / Ilmu Komputer',
    role: 'student',
  );

  static const UserProfile adminProfile = UserProfile(
    id: 'uid-admin',
    nim: '0000000001',
    fullName: 'Petugas Pos Kampus',
    facultyMajor: 'Pos Keamanan',
    role: 'admin',
  );

  @override
  Future<UserProfile?> getCurrentUserProfile() async {
    _activeUser ??= initialUser;
    return _activeUser;
  }

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    if (email == 'evan@campus.ac.id' && password == 'rahasia123') {
      _activeUser = studentProfile;
      return studentProfile;
    }
    if (email == 'admin@campus.ac.id' && password == 'admin123') {
      _activeUser = adminProfile;
      return adminProfile;
    }
    throw const AuthFailure('Email atau kata sandi tidak cocok.');
  }

  @override
  Future<UserProfile> signUpStudent({
    required String fullName,
    required String nim,
    required String facultyMajor,
    required String email,
    required String password,
  }) async {
    if (_usedEmails.contains(email)) {
      throw const AuthFailure(
        'Email ini sudah terdaftar. Silakan masuk dengan akun Anda.',
        field: 'email',
      );
    }
    if (_usedNims.contains(nim)) {
      throw const AuthFailure(
        'NIM ini sudah terdaftar pada akun lain.',
        field: 'nim',
      );
    }

    _usedEmails.add(email);
    _usedNims.add(nim);

    final created = UserProfile(
      id: 'uid-$nim',
      nim: nim,
      fullName: fullName,
      facultyMajor: facultyMajor,
      role: 'student',
    );
    _activeUser = created;
    return created;
  }

  @override
  Future<void> signOut() async {
    _activeUser = null;
    initialUser = null;
  }
}

void main() {
  group('AuthProvider Unit Tests (FakeAuthRepository)', () {
    test('menolak email atau kata sandi yang hanya berisi spasi', () async {
      final provider = AuthProvider(repository: FakeAuthRepository());
      await provider.restoreSession();

      final result = await provider.login(email: '   ', password: '   ');

      expect(result, isFalse);
      expect(provider.currentUser, isNull);
      expect(provider.errorMessage, isNotNull);
    });

    test('menampilkan pesan error saat kredensial salah', () async {
      final provider = AuthProvider(repository: FakeAuthRepository());
      await provider.restoreSession();

      final result = await provider.login(
        email: 'salah@campus.ac.id',
        password: 'wrong',
      );

      expect(result, isFalse);
      expect(provider.currentUser, isNull);
      expect(
        provider.errorMessage,
        equals('Email atau kata sandi tidak cocok.'),
      );
    });

    test('login student berhasil dan logout mengosongkan sesi', () async {
      final provider = AuthProvider(repository: FakeAuthRepository());
      await provider.restoreSession();

      final ok = await provider.login(
        email: 'evan@campus.ac.id',
        password: 'rahasia123',
      );
      expect(ok, isTrue);
      expect(provider.currentUser?.isStudent, isTrue);

      await provider.logout();
      expect(provider.currentUser, isNull);
    });

    test('registrasi menolak NIM duplikat pada bidang nimError', () async {
      final provider = AuthProvider(repository: FakeAuthRepository());
      await provider.restoreSession();

      final ok = await provider.registerStudent(
        fullName: 'Ayu Lestari',
        nim: '2415051069',
        facultyMajor: 'Teknik dan Kejuruan - Ilmu Komputer',
        email: 'ayu.baru@example.com',
        password: 'password123',
      );

      expect(ok, isFalse);
      expect(provider.nimError, contains('sudah terdaftar'));
      expect(provider.emailError, isNull);
    });

    test('registrasi menolak email duplikat pada bidang emailError', () async {
      final provider = AuthProvider(repository: FakeAuthRepository());
      await provider.restoreSession();

      final ok = await provider.registerStudent(
        fullName: 'Ayu Lestari',
        nim: '2415051999',
        facultyMajor: 'Teknik dan Kejuruan - Ilmu Komputer',
        email: 'evan@campus.ac.id',
        password: 'password123',
      );

      expect(ok, isFalse);
      expect(provider.emailError, contains('sudah terdaftar'));
      expect(provider.nimError, isNull);
    });

    test('registrasi mahasiswa valid membuat profil ber-role student', () async {
      final provider = AuthProvider(repository: FakeAuthRepository());
      await provider.restoreSession();

      final ok = await provider.registerStudent(
        fullName: 'Ayu Lestari',
        nim: '2415051001',
        facultyMajor: 'Teknik dan Kejuruan - Pendidikan Teknik Informatika',
        email: 'ayu@example.com',
        password: 'password123',
      );

      expect(ok, isTrue);
      expect(provider.currentUser?.role, equals('student'));
      expect(provider.currentUser?.nim, equals('2415051001'));
    });
  });

  group('AuthGate, LoginScreen & RegisterScreen Widget Tests', () {
    testWidgets('login student mengarahkan ke Layar 07 Katalog Temuan', (tester) async {
      await tester.pumpWidget(
        CampusLostApp(
          authRepository: FakeAuthRepository(),
          activityRepository: PreviewActivityRepository(),
          catalogRepository: _StubCatalogRepository(),
          handoverRepository: PreviewHandoverRepository(),
          receiveItemsRepository: _StubReceiveItemsRepository(),
          reviewClaimsRepository: _StubReviewClaimsRepository(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang!'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'evan@campus.ac.id');
      await tester.enterText(fields.at(1), 'rahasia123');
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('CampusLost'), findsOneWidget);
      expect(find.text('Barangmu\nhilang?'), findsOneWidget);
      expect(find.text('PE'), findsOneWidget);
    });

    testWidgets('login admin mengarahkan ke Area Petugas Pos', (tester) async {
      await tester.pumpWidget(
        CampusLostApp(
          authRepository: FakeAuthRepository(),
          activityRepository: PreviewActivityRepository(),
          catalogRepository: _StubCatalogRepository(),
          handoverRepository: PreviewHandoverRepository(),
          receiveItemsRepository: _StubReceiveItemsRepository(),
          reviewClaimsRepository: _StubReviewClaimsRepository(),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'admin@campus.ac.id');
      await tester.enterText(fields.at(1), 'admin123');
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Petugas pos'), findsWidgets);
      expect(find.text('Penerimaan'), findsWidgets);

      await tester.tap(find.byIcon(Icons.person_outline_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar akun'));
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang!'), findsOneWidget);
    });

    testWidgets('navigasi ke Layar 02 dan daftar mahasiswa baru berhasil', (
      tester,
    ) async {
      await tester.pumpWidget(
        CampusLostApp(
          authRepository: FakeAuthRepository(),
          activityRepository: PreviewActivityRepository(),
          catalogRepository: _StubCatalogRepository(),
          handoverRepository: PreviewHandoverRepository(),
          receiveItemsRepository: _StubReceiveItemsRepository(),
          reviewClaimsRepository: _StubReviewClaimsRepository(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Belum punya akun? Daftar'));
      await tester.tap(find.text('Belum punya akun? Daftar'));
      await tester.pumpAndSettle();

      expect(find.text('Buat akun'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Ayu Lestari');
      await tester.enterText(fields.at(1), '2415051001');
      await tester.enterText(fields.at(2), 'ayu@example.com');
      await tester.enterText(fields.at(3), 'rahasia123');

      await tester.ensureVisible(find.text('Daftar'));
      await tester.tap(find.text('Daftar'));
      await tester.pumpAndSettle();

      expect(find.text('CampusLost'), findsOneWidget);
      expect(find.text('Barangmu\nhilang?'), findsOneWidget);
      expect(find.text('AL'), findsOneWidget);
    });
  });
}
