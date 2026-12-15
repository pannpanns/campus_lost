import 'package:campus_lost/app.dart';
import 'package:campus_lost/core/models/user_profile.dart';
import 'package:campus_lost/features/auth_activity/providers/auth_provider.dart';
import 'package:campus_lost/features/auth_activity/repositories/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.initialUser});

  UserProfile? initialUser;
  UserProfile? _activeUser;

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
      expect(provider.errorMessage, equals('Email atau kata sandi tidak cocok.'));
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
  });

  group('AuthGate & LoginScreen Widget Tests', () {
    testWidgets('login student mengarahkan ke Beranda Mahasiswa', (tester) async {
      await tester.pumpWidget(
        CampusLostApp(authRepository: FakeAuthRepository()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang!'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'evan@campus.ac.id');
      await tester.enterText(fields.at(1), 'rahasia123');
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Beranda Mahasiswa'), findsOneWidget);
      expect(find.text('Halo, Putu Evan Jagadish Satriana'), findsOneWidget);
    });

    testWidgets('login admin mengarahkan ke Area Petugas Pos', (tester) async {
      await tester.pumpWidget(
        CampusLostApp(authRepository: FakeAuthRepository()),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'admin@campus.ac.id');
      await tester.enterText(fields.at(1), 'admin123');
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();

      expect(find.text('Petugas pos'), findsOneWidget);
      expect(find.text('Area Operasional Petugas Pos'), findsOneWidget);

      await tester.tap(find.byTooltip('Keluar'));
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang!'), findsOneWidget);
    });
  });
}
