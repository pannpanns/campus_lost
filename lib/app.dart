import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/campus_constants.dart';
import 'core/models/user_profile.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/loading_view.dart';
import 'core/widgets/status_badge.dart';
import 'features/auth_activity/providers/auth_provider.dart';
import 'features/auth_activity/repositories/auth_repository.dart';
import 'features/auth_activity/screens/login_screen.dart';

class CampusLostApp extends StatelessWidget {
  const CampusLostApp({
    super.key,
    this.authRepository,
  });

  /// Opsional untuk menyuntikkan FakeAuthRepository saat pengujian otomatis.
  final AuthRepository? authRepository;

  @override
  Widget build(BuildContext context) {
    final repo = authRepository ?? const SupabaseAuthRepository();

    return MultiProvider(
      providers: <ChangeNotifierProvider<dynamic>>[
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(repository: repo)..restoreSession(),
        ),
      ],
      child: MaterialApp(
        title: CampusConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
      ),
    );
  }
}

/// Gerbang utama yang mengarahkan pengguna ke Layar 01, Beranda Mahasiswa, atau Beranda Petugas Pos.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    if (authProvider.isInitializing) {
      return const Scaffold(
        body: LoadingView(message: 'Memeriksa sesi akun...'),
      );
    }

    final user = authProvider.currentUser;
    if (user == null) {
      return const LoginScreen();
    }

    if (user.isAdmin) {
      return AdminRoleShell(profile: user);
    }

    return StudentRoleShell(profile: user);
  }
}

/// Shell sementara untuk peran `student` setelah berhasil login pada T01
/// (akan diisi Tab Katalog 07, Lapor 04-06, dan Aktivitas Saya 03).
class StudentRoleShell extends StatelessWidget {
  const StudentRoleShell({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Mahasiswa'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Keluar',
            onPressed: authProvider.isLoading
                ? null
                : () => context.read<AuthProvider>().logout(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const StatusBadge(status: 'published'),
                  const SizedBox(height: 12),
                  Text(
                    'Halo, ${profile.fullName}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'NIM ${profile.nim} • ${profile.facultyMajor}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Routing peran Mahasiswa (student) berhasil aktif. '
                    'Layar Katalog (07), Lapor (04–06), dan Aktivitas Saya (03) '
                    'akan dihubungkan pada task berikutnya.',
                    style: TextStyle(fontSize: 13, color: AppTheme.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shell sementara untuk peran `admin` setelah berhasil login pada T01
/// (header navy Orbit 02 siap untuk Layar 13, 14, dan 15).
class AdminRoleShell extends StatelessWidget {
  const AdminRoleShell({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.navy,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Row(
                          children: <Widget>[
                            Icon(
                              Icons.shield_outlined,
                              size: 16,
                              color: AppTheme.gold,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Petugas pos',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFFD6DEFA),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          profile.fullName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: IconButton.filled(
                      tooltip: 'Keluar',
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: authProvider.isLoading
                          ? null
                          : () => context.read<AuthProvider>().logout(),
                      icon: const Icon(Icons.logout_rounded, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const StatusBadge(status: 'received'),
                    const SizedBox(height: 12),
                    const Text(
                      'Area Operasional Petugas Pos',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Akun admin (${profile.nim}) berhasil diarahkan ke shell petugas. '
                      'Tab Penerimaan (13), Klaim (14), dan Serah Terima (15) akan '
                      'dihubungkan di sini.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
