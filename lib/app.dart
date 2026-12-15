import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/campus_constants.dart';
import 'core/models/user_profile.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/empty_state_view.dart';
import 'core/widgets/loading_view.dart';
import 'core/widgets/orbit_student_nav.dart';
import 'core/widgets/status_badge.dart';
import 'features/auth_activity/providers/activity_provider.dart';
import 'features/auth_activity/providers/auth_provider.dart';
import 'features/auth_activity/repositories/activity_repository.dart';
import 'features/auth_activity/repositories/auth_repository.dart';
import 'features/auth_activity/screens/login_screen.dart';
import 'features/auth_activity/screens/my_activity_screen.dart';

class CampusLostApp extends StatelessWidget {
  const CampusLostApp({
    super.key,
    this.authRepository,
    this.activityRepository,
  });

  /// Opsional untuk menyuntikkan Fake Repository saat pengujian otomatis.
  final AuthRepository? authRepository;
  final ActivityRepository? activityRepository;

  @override
  Widget build(BuildContext context) {
    final authRepo = authRepository ?? const SupabaseAuthRepository();
    final actRepo = activityRepository ?? const SupabaseActivityRepository();

    return MultiProvider(
      providers: <ChangeNotifierProvider<dynamic>>[
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(repository: authRepo)..restoreSession(),
        ),
        ChangeNotifierProvider<ActivityProvider>(
          create: (_) => ActivityProvider(repository: actRepo),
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

/// Gerbang utama yang mengarahkan pengguna ke Layar 01, Shell Mahasiswa, atau Shell Petugas Pos.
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

/// Shell utama peran `student` dengan OrbitStudentNav (Katalog 07, Lapor 04-06, Aktivitas 03).
class StudentRoleShell extends StatefulWidget {
  const StudentRoleShell({
    super.key,
    required this.profile,
    this.initialIndex = 0,
    this.isPreviewMode = false,
    this.onExitPreview,
  });

  final UserProfile profile;
  final int initialIndex;
  final bool isPreviewMode;
  final VoidCallback? onExitPreview;

  @override
  State<StudentRoleShell> createState() => _StudentRoleShellState();
}

class _StudentRoleShellState extends State<StudentRoleShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: <Widget>[
          _buildCatalogPlaceholder(),
          _buildReportPlaceholder(),
          MyActivityScreen(
            profile: widget.profile,
            isPreviewMode: widget.isPreviewMode,
            onLogout: widget.isPreviewMode
                ? widget.onExitPreview
                : () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      bottomNavigationBar: OrbitStudentNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }

  Widget _buildCatalogPlaceholder() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 104),
        children: <Widget>[
          const Text(
            'Beranda Mahasiswa',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const StatusBadge(status: 'published'),
                  const SizedBox(height: 12),
                  Text(
                    'Halo, ${widget.profile.fullName}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'NIM ${widget.profile.nim} • ${widget.profile.facultyMajor}',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tab Katalog Temuan (Layar 07) akan diisi oleh Modul 3 (T07–T09). '
                    'Ketuk tab Aktivitas di kanan bawah untuk membuka Layar 03.',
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

  Widget _buildReportPlaceholder() {
    return const SafeArea(
      child: EmptyStateView(
        icon: Icons.add_circle_outline_rounded,
        title: 'Pusat Laporan & Draf',
        description:
            'Form Lapor Kehilangan (04), Lapor Temuan (05), dan Draf Lokal SQLite (06) '
            'akan dihubungkan pada Modul 2 (T04–T06).',
      ),
    );
  }
}

/// Shell sementara untuk peran `admin` (header navy Orbit 02 siap untuk Layar 13, 14, dan 15).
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
