import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_field.dart';
import '../../../core/widgets/orbit_tabs.dart';
import '../providers/activity_provider.dart';
import '../repositories/activity_repository.dart';
import 'about_team_screen.dart';

/// Layar 03 · Aktivitas Saya (mengikuti `docs/orbit02/screens/03.png` & `17.png`).
class MyActivityScreen extends StatefulWidget {
  const MyActivityScreen({
    super.key,
    required this.profile,
    this.onLogout,
    this.onOpenLocalDrafts,
    this.onOpenCandidates,
    this.onOpenClaimDetail,
    this.onOpenPickup,
    this.isPreviewMode = false,
  });

  final UserProfile profile;
  final VoidCallback? onLogout;
  final VoidCallback? onOpenLocalDrafts;
  final ValueChanged<ActivityReportItem>? onOpenCandidates;
  final ValueChanged<ActivityClaimItem>? onOpenClaimDetail;
  final ValueChanged<ActivityClaimItem>? onOpenPickup;
  final bool isPreviewMode;

  @override
  State<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends State<MyActivityScreen> {
  static const List<String> _shortMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ActivityProvider>().loadActivities(widget.profile.id);
      }
    });
  }

  String _initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return 'CL';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  String _formatDate(DateTime date) {
    final month = _shortMonths[date.month - 1];
    return '${date.day} $month ${date.year}';
  }

  String _claimStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Menunggu pemeriksaan';
      case 'need_more_proof':
        return 'Perlu bukti tambahan';
      case 'approved':
        return 'Disetujui';
      case 'rejected':
        return 'Ditolak';
      case 'completed':
        return 'Sudah diambil';
      default:
        return status;
    }
  }

  String _reportSubtitle(ActivityReportItem item) {
    final report = item.report;
    final dateText = _formatDate(report.eventDate);
    if (report.isLost) {
      final statusLabel = report.status == 'resolved' ? 'Selesai' : 'Hilang';
      return '$statusLabel  ·  $dateText';
    }
    final statusLabel = switch (report.status) {
      'pending_pos' => 'Temuan (Menunggu Pos)',
      'received' => 'Temuan (Diterima Pos)',
      'published' => 'Temuan (Tayang)',
      'claimed' => 'Temuan (Diklaim)',
      'handed_over' => 'Temuan (Diserahkan)',
      'rejected' => 'Temuan (Ditolak)',
      _ => 'Temuan',
    };
    return '$statusLabel  ·  $dateText';
  }

  IconData _categoryIcon(String category) {
    final lower = category.toLowerCase();
    if (lower.contains('kunci')) {
      return Icons.key_rounded;
    }
    if (lower.contains('botol') || lower.contains('tumbler')) {
      return Icons.local_drink_outlined;
    }
    if (lower.contains('elektronik') || lower.contains('hp')) {
      return Icons.devices_outlined;
    }
    if (lower.contains('dompet')) {
      return Icons.account_balance_wallet_outlined;
    }
    if (lower.contains('ktm') || lower.contains('kartu')) {
      return Icons.badge_outlined;
    }
    return Icons.inventory_2_outlined;
  }

  void _showComingSoon(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openProfileSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.profile.fullName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'NIM ${widget.profile.nim}  ·  ${widget.profile.facultyMajor}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.info_outline_rounded,
                    color: AppTheme.primary,
                  ),
                  title: const Text('Tentang tim'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutTeamScreen(),
                      ),
                    );
                  },
                ),
                if (widget.onLogout != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.logout_rounded,
                      color: AppTheme.danger,
                    ),
                    title: Text(
                      widget.isPreviewMode ? 'Tutup pratinjau' : 'Keluar akun',
                      style: const TextStyle(
                        color: AppTheme.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      widget.onLogout!();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openEditReportDialog(ActivityReportItem item) async {
    final titleController = TextEditingController(text: item.report.title);
    final descController = TextEditingController(
      text: item.report.publicDescription,
    );
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Ubah laporan'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  OrbitField(
                    label: 'Nama barang',
                    controller: titleController,
                    validator: (value) {
                      if ((value ?? '').trim().length < 3) {
                        return 'Minimal 3 karakter.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  OrbitField(
                    label: 'Deskripsi publik',
                    controller: descController,
                    validator: (value) {
                      if ((value ?? '').trim().length < 5) {
                        return 'Minimal 5 karakter.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.of(dialogContext).pop(true);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final provider = context.read<ActivityProvider>();
      await provider.editReport(
        userId: widget.profile.id,
        item: item,
        title: titleController.text,
        publicDescription: descController.text,
      );
      if (mounted && provider.actionMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.actionMessage!)),
        );
        provider.clearActionMessage();
      }
    }

    titleController.dispose();
    descController.dispose();
  }

  Future<void> _confirmDeleteReport(ActivityReportItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text('Hapus laporan?'),
          content: Text(
            'Laporan "${item.report.title}" akan dihapus permanen. '
            'Tindakan ini hanya diizinkan sebelum barang diterima pos atau dipakai klaim.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      final provider = context.read<ActivityProvider>();
      await provider.deleteReport(userId: widget.profile.id, item: item);
      if (mounted && provider.actionMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.actionMessage!)),
        );
        provider.clearActionMessage();
      }
    }
  }

  void _handleClaimTap(ActivityClaimItem item) {
    if (item.claim.isApproved || item.claim.isCompleted) {
      if (widget.onOpenPickup != null) {
        widget.onOpenPickup!(item);
      } else {
        _showComingSoon(
          'Tiket pengambilan (${item.claim.pickupCode ?? 'Sudah diambil'}) '
          'terhubung ke Layar 12 pada T12.',
        );
      }
      return;
    }

    if (widget.onOpenClaimDetail != null) {
      widget.onOpenClaimDetail!(item);
    } else {
      _showComingSoon(
        'Detail & tindak lanjut klaim "${item.itemTitle}" terhubung ke Layar 11 pada T11.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ActivityProvider>();

    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Aktivitas saya',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _openProfileSheet,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFDE2D2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _initials(widget.profile.fullName),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: OrbitTabs(
              firstLabel: 'Laporan saya',
              secondLabel: 'Klaim saya',
              selectedIndex: provider.selectedTabIndex,
              onChanged: provider.setTab,
            ),
          ),
          if (widget.isPreviewMode)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.selected,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Mode Pratinjau UI Offline (data contoh) — otomatis hilang saat --dart-define Supabase diisi.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Expanded(
            child: _buildBody(provider),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ActivityProvider provider) {
    if (provider.isLoading) {
      return const LoadingView(message: 'Memuat aktivitas Anda...');
    }

    if (provider.errorMessage != null) {
      return ErrorRetryView(
        message: provider.errorMessage!,
        onRetry: () => provider.loadActivities(widget.profile.id),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.loadActivities(widget.profile.id),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 104),
        children: <Widget>[
          if (provider.selectedTabIndex == 0)
            ..._buildReportsTab(provider)
          else
            ..._buildClaimsTab(provider),
          const SizedBox(height: 18),
          _buildAboutTeamLink(),
        ],
      ),
    );
  }

  List<Widget> _buildClaimsTab(ActivityProvider provider) {
    final highlight = provider.highlightedClaim;
    final history = provider.historyClaims;

    if (provider.claims.isEmpty) {
      return <Widget>[
        const EmptyStateView(
          icon: Icons.assignment_turned_in_outlined,
          title: 'Belum ada klaim',
          description:
              'Klaim barang yang kamu ajukan dari katalog akan muncul di sini beserta keputusan petugas pos.',
        ),
      ];
    }

    return <Widget>[
      if (highlight != null) ...<Widget>[
        _buildHighlightCard(highlight),
        const SizedBox(height: 22),
      ],
      const Text(
        'Riwayat klaim',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppTheme.ink,
        ),
      ),
      const SizedBox(height: 12),
      if (history.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'Belum ada riwayat klaim lainnya.',
            style: TextStyle(fontSize: 14, color: AppTheme.muted),
          ),
        )
      else
        ...history.map((item) => _buildClaimRow(item)),
    ];
  }

  Widget _buildHighlightCard(ActivityClaimItem item) {
    final isNeedProof = item.claim.needsMoreProof;
    final subtitle = isNeedProof
        ? 'Petugas meminta bukti tambahan untuk klaimmu.'
        : 'Klaim disetujui! Siap diambil di pos pengambilan.';
    final actionText = isNeedProof ? 'Lihat permintaan' : 'Lihat pengambilan';

    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => _handleClaimTap(item),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.navy,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.itemTitle,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: Color(0xFFD6DEFA),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        actionText,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.gold,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: AppTheme.gold,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            _buildThumbnail(
              photoUrl: item.itemPhotoUrl,
              category: item.itemCategory,
              size: 84,
              darkBackground: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClaimRow(ActivityClaimItem item) {
    final date = item.claim.updatedAt ?? item.claim.createdAt ?? DateTime.now();
    final statusLabel = _claimStatusLabel(item.claim.status);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _handleClaimTap(item),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.line),
            ),
            child: Row(
              children: <Widget>[
                _buildThumbnail(
                  photoUrl: item.itemPhotoUrl,
                  category: item.itemCategory,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.itemTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$statusLabel  ·  ${_formatDate(date)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: item.claim.status == 'rejected'
                              ? AppTheme.danger
                              : AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildReportsTab(ActivityProvider provider) {
    return <Widget>[
      if (provider.reports.isEmpty)
        const EmptyStateView(
          icon: Icons.description_outlined,
          title: 'Belum ada laporan',
          description:
              'Laporan kehilangan maupun temuan barang yang kamu kirim akan tampil di sini.',
        )
      else
        ...provider.reports.map((item) => _buildReportCard(item)),
      const SizedBox(height: 18),
      const Text(
        'Draf lokal',
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppTheme.ink,
        ),
      ),
      const SizedBox(height: 12),
      Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            if (widget.onOpenLocalDrafts != null) {
              widget.onOpenLocalDrafts!();
            } else {
              _showComingSoon(
                'Daftar draf lokal SQLite terhubung ke Layar 06 (Modul 2).',
              );
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.line),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.folder_outlined,
                  color: AppTheme.primary,
                  size: 24,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    '${provider.localDraftCount} draf di perangkat ini',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildReportCard(ActivityReportItem item) {
    final report = item.report;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildThumbnail(
                  photoUrl: report.publicPhotoUrl,
                  category: report.category,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        report.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _reportSubtitle(item),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.canModify) ...<Widget>[
                  IconButton(
                    tooltip: 'Ubah laporan',
                    onPressed: () => _openEditReportDialog(item),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: AppTheme.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Hapus laporan',
                    onPressed: () => _confirmDeleteReport(item),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: AppTheme.danger,
                    ),
                  ),
                ],
              ],
            ),
            if (report.isLost && report.status == 'open') ...<Widget>[
              const SizedBox(height: 14),
              Text(
                item.matchingCandidatesCount > 0
                    ? '${item.matchingCandidatesCount} barang serupa ditemukan'
                    : 'Belum ada kandidat temuan berkategori sama',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              OrbitButton(
                label: 'Lihat kandidat',
                onPressed: () {
                  if (widget.onOpenCandidates != null) {
                    widget.onOpenCandidates!(item);
                  } else {
                    _showComingSoon(
                      'Kandidat untuk "${report.title}" terhubung ke Layar 09 (Modul 3).',
                    );
                  }
                },
              ),
            ] else if (!item.canModify) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                item.isLinkedToClaim
                    ? 'Terkunci karena sudah ditautkan ke pengajuan klaim.'
                    : 'Terkunci karena sudah diproses di pos pengambilan.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail({
    required String? photoUrl,
    required String category,
    required double size,
    bool darkBackground = false,
  }) {
    final bgColor = darkBackground
        ? Colors.white.withValues(alpha: 0.14)
        : AppTheme.selected;
    final iconColor = darkBackground ? Colors.white : AppTheme.primary;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: size,
        height: size,
        child: photoUrl != null && photoUrl.trim().isNotEmpty
            ? Image.network(
                photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: bgColor,
                  child: Icon(
                    _categoryIcon(category),
                    color: iconColor,
                    size: size * 0.45,
                  ),
                ),
              )
            : Container(
                color: bgColor,
                child: Icon(
                  _categoryIcon(category),
                  color: iconColor,
                  size: size * 0.45,
                ),
              ),
      ),
    );
  }

  Widget _buildAboutTeamLink() {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AboutTeamScreen(),
          ),
        );
      },
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.info_outline_rounded,
              color: AppTheme.primary,
              size: 24,
            ),
            SizedBox(width: 12),
            Text(
              'Tentang tim',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
