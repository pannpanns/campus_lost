import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/constants/campus_constants.dart';
import 'core/models/report_model.dart';
import 'core/models/user_profile.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/loading_view.dart';
import 'core/widgets/orbit_admin_nav.dart';
import 'core/widgets/orbit_staff_header.dart';
import 'core/widgets/orbit_student_nav.dart';
import 'core/widgets/status_badge.dart';
import 'features/admin_ops/providers/handover_provider.dart';
import 'features/admin_ops/providers/receive_items_provider.dart';
import 'features/admin_ops/repositories/handover_repository.dart';
import 'features/admin_ops/repositories/receive_items_repository.dart';
import 'features/admin_ops/screens/handover_screen.dart';
import 'features/admin_ops/screens/receive_items_screen.dart';
import 'features/auth_activity/providers/activity_provider.dart';
import 'features/auth_activity/providers/auth_provider.dart';
import 'features/auth_activity/repositories/activity_repository.dart';
import 'features/auth_activity/repositories/auth_repository.dart';
import 'features/auth_activity/screens/login_screen.dart';
import 'features/auth_activity/screens/my_activity_screen.dart';
import 'features/catalog_match/providers/catalog_provider.dart';
import 'features/catalog_match/providers/match_provider.dart';
import 'features/catalog_match/repositories/catalog_repository.dart';
import 'features/catalog_match/screens/candidate_matches_screen.dart';
import 'features/catalog_match/screens/catalog_screen.dart';
import 'features/catalog_match/screens/item_detail_screen.dart';
import 'features/claim_pickup/providers/claim_provider.dart';
import 'features/claim_pickup/repositories/claim_repository.dart';
import 'features/claim_pickup/screens/claim_detail_screen.dart';
import 'features/claim_pickup/screens/my_pickup_screen.dart';
import 'features/claim_pickup/screens/submit_claim_screen.dart';
import 'features/report_draft/providers/draft_provider.dart';
import 'features/report_draft/providers/report_provider.dart';
import 'features/report_draft/repositories/draft_repository.dart';
import 'features/report_draft/repositories/report_repository.dart';
import 'features/report_draft/screens/local_drafts_screen.dart';
import 'features/report_draft/screens/report_found_screen.dart';
import 'features/report_draft/screens/report_lost_screen.dart';

class CampusLostApp extends StatelessWidget {
  const CampusLostApp({
    super.key,
    this.authRepository,
    this.activityRepository,
    this.catalogRepository,
    this.claimRepository,
    this.handoverRepository,
    this.receiveItemsRepository,
    this.reportRepository,
    this.draftRepository,
  });

  /// Opsional untuk menyuntikkan Fake Repository saat pengujian otomatis.
  final AuthRepository? authRepository;
  final ActivityRepository? activityRepository;
  final CatalogRepository? catalogRepository;
  final ClaimRepository? claimRepository;
  final HandoverRepository? handoverRepository;
  final ReceiveItemsRepository? receiveItemsRepository;
  final ReportRepository? reportRepository;
  final DraftRepository? draftRepository;

  @override
  Widget build(BuildContext context) {
    final authRepo = authRepository ?? const SupabaseAuthRepository();
    final actRepo = activityRepository ?? const SupabaseActivityRepository();
    final catRepo = catalogRepository ?? const SupabaseCatalogRepository();
    final clRepo = claimRepository ?? const SupabaseClaimRepository();
    final handRepo = handoverRepository ?? const SupabaseHandoverRepository();
    final receiveRepo =
        receiveItemsRepository ?? const SupabaseReceiveItemsRepository();
    final repRepo = reportRepository ?? const SupabaseReportRepository();
    final drRepo = draftRepository ?? const SupabaseDraftRepository();

    return MultiProvider(
      providers: <ChangeNotifierProvider<dynamic>>[
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(repository: authRepo)..restoreSession(),
        ),
        ChangeNotifierProvider<ActivityProvider>(
          create: (_) => ActivityProvider(repository: actRepo),
        ),
        ChangeNotifierProvider<CatalogProvider>(
          create: (_) => CatalogProvider(repository: catRepo),
        ),
        ChangeNotifierProvider<MatchProvider>(
          create: (_) => MatchProvider(repository: catRepo),
        ),
        ChangeNotifierProvider<ClaimProvider>(
          create: (_) => ClaimProvider(repository: clRepo),
        ),
        ChangeNotifierProvider<HandoverProvider>(
          create: (_) => HandoverProvider(repository: handRepo),
        ),
        ChangeNotifierProvider<ReceiveItemsProvider>(
          create: (_) => ReceiveItemsProvider(repository: receiveRepo),
        ),
        ChangeNotifierProvider<ReportProvider>(
          create: (_) => ReportProvider(repository: repRepo),
        ),
        ChangeNotifierProvider<DraftProvider>(
          create: (_) => DraftProvider(repository: drRepo),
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
          CatalogScreen(
            profile: widget.profile,
            onCreateLostReport: _openReportLost,
            onItemTap: _openItemDetail,
            onProfileTap: () {
              setState(() {
                _currentIndex = 2;
              });
            },
          ),
          _buildReportPlaceholder(),
          MyActivityScreen(
            profile: widget.profile,
            isPreviewMode: widget.isPreviewMode,
            onOpenLocalDrafts: _openLocalDrafts,
            onOpenCandidates: (item) => _openCandidates(item.report),
            onOpenClaimDetail: _openClaimDetail,
            onOpenPickup: _openPickup,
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

  void _openCandidates(ReportModel lostReport) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CandidateMatchesScreen(
          userId: widget.profile.id,
          initialLostReport: lostReport,
          onSelectCandidate: (candidate) => _openItemDetail(
            candidate,
            initialLostReportId: lostReport.id,
          ),
          onCreateLostReport: _openReportLost,
        ),
      ),
    );
  }

  void _openItemDetail(ReportModel item, {String? initialLostReportId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemDetailScreen(
          reportId: item.id,
          currentUserId: widget.profile.id,
          initialItem: item,
          onClaimTap: (foundItem) => _openSubmitClaim(
            foundItem,
            initialLostReportId: initialLostReportId,
          ),
        ),
      ),
    );
  }

  void _openSubmitClaim(ReportModel foundItem, {String? initialLostReportId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SubmitClaimScreen(
          foundItem: foundItem,
          claimantId: widget.profile.id,
          initialLostReportId: initialLostReportId,
          onViewActivity: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            setState(() => _currentIndex = 2);
            context.read<ActivityProvider>().loadActivities(widget.profile.id);
          },
        ),
      ),
    );
  }

  Future<void> _openClaimDetail(ActivityClaimItem item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClaimDetailScreen(
          claimId: item.claim.id,
          claimantId: widget.profile.id,
          initialDetail: ClaimDetailData(
            claim: item.claim,
            itemTitle: item.itemTitle,
            itemCategory: item.itemCategory,
            itemAreaName: '-',
            itemPublicPhotoUrl: item.itemPhotoUrl,
          ),
          onViewActivity: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            setState(() => _currentIndex = 2);
            context.read<ActivityProvider>().loadActivities(widget.profile.id);
          },
          onOpenPickup: (detail) {
            _openPickupByData(
              claimId: detail.claim.id,
              initialPickup: PickupInfoData(
                claim: detail.claim,
                itemTitle: detail.itemTitle,
                itemCategory: detail.itemCategory,
                itemAreaName: detail.itemAreaName,
                itemEventDate: detail.itemEventDate,
                itemPublicPhotoUrl: detail.itemPublicPhotoUrl,
              ),
            );
          },
        ),
      ),
    );
    if (mounted) {
      context.read<ActivityProvider>().loadActivities(widget.profile.id);
    }
  }

  Future<void> _openPickup(ActivityClaimItem item) async {
    await _openPickupByData(
      claimId: item.claim.id,
      initialPickup: PickupInfoData(
        claim: item.claim,
        itemTitle: item.itemTitle,
        itemCategory: item.itemCategory,
        itemAreaName: '-',
        itemPublicPhotoUrl: item.itemPhotoUrl,
      ),
    );
  }

  Future<void> _openPickupByData({
    required String claimId,
    PickupInfoData? initialPickup,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyPickupScreen(
          claimId: claimId,
          initialPickup: initialPickup,
          onBackToActivity: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            setState(() => _currentIndex = 2);
            context.read<ActivityProvider>().loadActivities(widget.profile.id);
          },
          onBackToCatalog: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            setState(() => _currentIndex = 0);
            context.read<CatalogProvider>().loadCatalog();
            context.read<ActivityProvider>().loadActivities(widget.profile.id);
          },
        ),
      ),
    );
    if (mounted) {
      context.read<ActivityProvider>().loadActivities(widget.profile.id);
    }
  }

  void _openReportLost() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportLostScreen(
          userId: widget.profile.id,
          onSuccess: () {
            Navigator.of(context).pop();
            setState(() => _currentIndex = 2);
            context.read<ActivityProvider>().loadActivities(widget.profile.id);
          },
        ),
      ),
    );
  }

  Future<void> _openLocalDrafts() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LocalDraftsScreen(userId: widget.profile.id),
      ),
    );
    if (mounted) {
      context.read<ActivityProvider>().loadActivities(widget.profile.id);
    }
  }

  Widget _buildReportPlaceholder() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 104),
        children: <Widget>[
          const Text(
            'Buat laporan',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Pilih jenis laporan atau kelola draf offline di perangkat ini.',
            style: TextStyle(fontSize: 15, color: AppTheme.muted),
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(
                backgroundColor: AppTheme.selected,
                foregroundColor: AppTheme.primary,
                child: Icon(Icons.search_rounded),
              ),
              title: const Text(
                'Lapor Kehilangan (Layar 04)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Laporkan barang milikmu yang hilang untuk memantau kandidat.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _openReportLost,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(
                backgroundColor: AppTheme.selected,
                foregroundColor: AppTheme.primary,
                child: Icon(Icons.inventory_2_outlined),
              ),
              title: const Text(
                'Lapor Temuan (Layar 05)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Laporkan barang yang kamu temukan lengkap dengan foto & ciri rahasia.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReportFoundScreen(
                      userId: widget.profile.id,
                      onSuccess: () {
                        Navigator.of(context).pop();
                        setState(() => _currentIndex = 2);
                        context
                            .read<ActivityProvider>()
                            .loadActivities(widget.profile.id);
                      },
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(
                backgroundColor: AppTheme.selected,
                foregroundColor: AppTheme.primary,
                child: Icon(Icons.folder_outlined),
              ),
              title: const Text(
                'Draf Lokal SQLite (Layar 06)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Buka, ubah, hapus, atau kirim ulang draf offline per akun.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _openLocalDrafts,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shell utama peran `admin` dengan OrbitAdminNav (Penerimaan 13, Klaim 14, Serah Terima 15).
class AdminRoleShell extends StatefulWidget {
  const AdminRoleShell({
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
  State<AdminRoleShell> createState() => _AdminRoleShellState();
}

class _AdminRoleShellState extends State<AdminRoleShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  VoidCallback _logoutAction(BuildContext context) {
    return widget.isPreviewMode
        ? (widget.onExitPreview ?? () {})
        : () => context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final logoutCallback = _logoutAction(context);

    return Scaffold(
      backgroundColor: AppTheme.background,
      extendBody: true,
      body: IndexedStack(
        index: _currentIndex,
        children: <Widget>[
          ReceiveItemsScreen(
            adminProfile: widget.profile,
            isPreviewMode: widget.isPreviewMode,
            onLogout: logoutCallback,
          ),
          _buildAdminPlaceholder(
            title: 'Pemeriksaan klaim',
            heading: 'Antrean Pemeriksaan Klaim',
            description:
                'Layar 14 (Pemeriksaan Klaim & Perbandingan Ciri Rahasia) '
                'dikerjakan pada T14.',
            onLogout: logoutCallback,
          ),
          HandoverScreen(
            adminProfile: widget.profile,
            isPreviewMode: widget.isPreviewMode,
            onLogout: logoutCallback,
          ),
        ],
      ),
      bottomNavigationBar: OrbitAdminNav(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
      ),
    );
  }

  Widget _buildAdminPlaceholder({
    required String title,
    required String heading,
    required String description,
    required VoidCallback onLogout,
  }) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: <Widget>[
          OrbitStaffHeader(
            title: title,
            onProfileTap: onLogout,
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const StatusBadge(status: 'received'),
                    const SizedBox(height: 12),
                    Text(
                      heading,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
