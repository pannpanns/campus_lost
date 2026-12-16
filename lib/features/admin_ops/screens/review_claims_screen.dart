import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_staff_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../providers/review_claims_provider.dart';
import '../repositories/review_claims_repository.dart';

/// Layar 14 · Pemeriksaan Klaim (Admin) — mengikuti referensi visual
/// `docs/orbit02/screens/14.png`, `24.png` (Persetujuan klaim),
/// `26.png` (Alasan penolakan), dan `27.png` (Bukti kepemilikan).
class ReviewClaimsScreen extends StatefulWidget {
  const ReviewClaimsScreen({
    super.key,
    required this.adminProfile,
    this.onLogout,
    this.isPreviewMode = false,
  });

  final UserProfile adminProfile;
  final VoidCallback? onLogout;
  final bool isPreviewMode;

  @override
  State<ReviewClaimsScreen> createState() => _ReviewClaimsScreenState();
}

class _ReviewClaimsScreenState extends State<ReviewClaimsScreen> {
  final TextEditingController _adminNoteController = TextEditingController();
  String? _syncedClaimId;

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
        context.read<ReviewClaimsProvider>().loadQueue();
      }
    });
  }

  @override
  void dispose() {
    _adminNoteController.dispose();
    super.dispose();
  }

  void _syncNoteController(ReviewClaimItem? item) {
    if (item == null) {
      _syncedClaimId = null;
      return;
    }
    if (_syncedClaimId != item.claim.id) {
      _syncedClaimId = item.claim.id;
      // Hanya tampilkan catatan lama bila status masih `need_more_proof`;
      // saat kembali `pending` biarkan kosong agar tidak terbawa ke catatan persetujuan.
      _adminNoteController.text =
          item.claim.needsMoreProof ? (item.claim.adminNote ?? '') : '';
    }
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  String _firstName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) {
      return 'Pengaju';
    }
    return trimmed.split(RegExp(r'\s+')).first;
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

  void _openAdminProfileSheet() {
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
                  widget.adminProfile.fullName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Petugas Pos  ·  ID ${widget.adminProfile.nim}',
                  style: const TextStyle(fontSize: 13, color: AppTheme.muted),
                ),
                const SizedBox(height: 16),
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

  void _showProviderFeedback(ReviewClaimsProvider provider) {
    final msg = provider.actionError ?? provider.actionMessage;
    if (msg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor:
              provider.actionError != null ? AppTheme.danger : null,
        ),
      );
      provider.clearActionFeedback();
    }
  }

  /// Membuka Layar 27 · Bukti kepemilikan (foto bukti privat dari `private-evidence`).
  void _openEvidencePhotoViewer(ReviewClaimItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _ClaimEvidenceViewerPage(
          item: item,
          fallbackIcon: _categoryIcon(item.itemCategory),
        ),
      ),
    );
  }

  /// Membuka Layar 24 · Persetujuan klaim (eksklusif).
  Future<void> _openApproveConfirmation(
    ReviewClaimItem item,
    int competingCount,
  ) async {
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => _ApproveClaimConfirmPage(
          item: item,
          firstName: _firstName(item.claimantName),
          competingCount: competingCount,
          fallbackIcon: _categoryIcon(item.itemCategory),
        ),
      ),
    );

    if (confirmed != true || !mounted) {
      return;
    }

    final provider = context.read<ReviewClaimsProvider>();
    final code = await provider.approveClaim(
      item: item,
      adminNote: _adminNoteController.text,
    );
    if (!mounted) {
      return;
    }
    _showProviderFeedback(provider);
    if (code != null) {
      _syncedClaimId = null;
      _adminNoteController.clear();
    }
  }

  /// Menjalankan aksi Minta bukti tambahan (RPC `request_more_claim_proof`, maks. 1x).
  Future<void> _handleRequestMoreProof(ReviewClaimItem item) async {
    FocusScope.of(context).unfocus();
    final provider = context.read<ReviewClaimsProvider>();
    final ok = await provider.requestMoreProof(
      item: item,
      adminNote: _adminNoteController.text,
    );
    if (!mounted) {
      return;
    }
    _showProviderFeedback(provider);
    if (ok) {
      _syncedClaimId = null;
    }
  }

  /// Membuka Layar 26 · Alasan penolakan klaim.
  Future<void> _openRejectReasonPage(ReviewClaimItem item) async {
    final reason = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => _RejectClaimReasonPage(
          item: item,
          subtitle: <String>[
            item.itemAreaName,
            if (item.itemEventDate != null)
              _formatShortDate(item.itemEventDate!),
          ].join('  ·  '),
          initialReason: _adminNoteController.text.trim(),
          fallbackIcon: _categoryIcon(item.itemCategory),
        ),
      ),
    );

    if (reason == null || !mounted) {
      return;
    }

    final provider = context.read<ReviewClaimsProvider>();
    final ok = await provider.rejectClaim(
      item: item,
      reason: reason,
    );
    if (!mounted) {
      return;
    }
    _showProviderFeedback(provider);
    if (ok) {
      _syncedClaimId = null;
      _adminNoteController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReviewClaimsProvider>();
    final selected = provider.selectedClaim;
    _syncNoteController(selected);

    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          OrbitStaffHeader(
            title: 'Pemeriksaan klaim',
            onProfileTap: _openAdminProfileSheet,
          ),
          Expanded(
            child: _buildBody(provider, selected),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    ReviewClaimsProvider provider,
    ReviewClaimItem? selected,
  ) {
    // 1. State Loading
    if (provider.isLoading && provider.queue.isEmpty) {
      return const LoadingView(message: 'Memuat antrean pemeriksaan klaim...');
    }

    // 2. State Error + tombol Coba Lagi
    if (provider.errorMessage != null && provider.queue.isEmpty) {
      return ErrorRetryView(
        message: provider.errorMessage!,
        onRetry: provider.loadQueue,
      );
    }

    // 3. State Empty
    if (selected == null) {
      return RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: provider.loadQueue,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 110),
          children: <Widget>[
            EmptyStateView(
              icon: Icons.verified_user_outlined,
              title: 'Tidak ada klaim menunggu',
              description:
                  'Semua pengajuan klaim mahasiswa telah diperiksa. Tarik ke bawah untuk menyegarkan antrean.',
              actionLabel: 'Muat ulang',
              onAction: provider.loadQueue,
            ),
          ],
        ),
      );
    }

    // 4. State Success — Tampilan Pemeriksaan Klaim (`14.png`)
    final competingCount = provider.competingClaimsCountFor(selected);

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: provider.loadQueue,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
        children: <Widget>[
          if (provider.queue.length > 1) ...<Widget>[
            _buildQueueSelector(provider, selected),
            const SizedBox(height: 16),
          ],
          _buildClaimSummaryCard(selected),
          const SizedBox(height: 16),
          _buildComparisonCard(selected),
          const SizedBox(height: 20),
          const Text(
            'Catatan petugas',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _adminNoteController,
            enabled: !provider.isSubmitting,
            minLines: 2,
            maxLines: 4,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
            decoration: const InputDecoration(
              hintText:
                  'Tulis permintaan bukti tambahan (wajib saat minta bukti) atau catatan persetujuan...',
            ),
          ),
          if (!selected.canRequestMoreProof) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppTheme.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    selected.claim.needsMoreProof
                        ? 'Menunggu pengaju mengirim bukti tambahan. Kamu tetap bisa menyetujui atau menolak klaim ini.'
                        : 'Bukti tambahan sudah pernah diminta & dikirim (batas maks. 1 kali per klaim).',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.muted,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          OrbitButton(
            label: 'Setujui klaim',
            isLoading: provider.isSubmitting,
            onPressed: () =>
                _openApproveConfirmation(selected, competingCount),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              onPressed: (provider.isSubmitting ||
                      !selected.canRequestMoreProof)
                  ? null
                  : () => _handleRequestMoreProof(selected),
              style: OutlinedButton.styleFrom(
                backgroundColor: AppTheme.surface,
                foregroundColor: AppTheme.primary,
                disabledForegroundColor: AppTheme.muted.withValues(alpha: 0.6),
                side: const BorderSide(color: AppTheme.line),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Minta bukti tambahan'),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: provider.isSubmitting
                  ? null
                  : () => _openRejectReasonPage(selected),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.danger,
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('Tolak klaim'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueSelector(
    ReviewClaimsProvider provider,
    ReviewClaimItem selected,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Antrean klaim (${provider.queue.length})',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: provider.queue.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, index) {
              final item = provider.queue[index];
              final isSelected = item.claim.id == selected.claim.id;
              return ChoiceChip(
                selected: isSelected,
                label: Text(
                  '${_firstName(item.claimantName)} · ${item.itemTitle}',
                  overflow: TextOverflow.ellipsis,
                ),
                selectedColor: AppTheme.selected,
                backgroundColor: AppTheme.surface,
                side: BorderSide(
                  color: isSelected ? AppTheme.primary : AppTheme.line,
                ),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? AppTheme.primary : AppTheme.ink,
                ),
                onSelected: (_) => provider.selectClaim(item.claim.id),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildClaimSummaryCard(ReviewClaimItem item) {
    final trimmedPhoto = item.itemPublicPhotoUrl?.trim();
    final hasPhoto = trimmedPhoto != null && trimmedPhoto.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 72,
              height: 72,
              color: AppTheme.selected,
              child: hasPhoto
                  ? Image.network(
                      trimmedPhoto,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        _categoryIcon(item.itemCategory),
                        size: 30,
                        color: AppTheme.primary,
                      ),
                    )
                  : Icon(
                      _categoryIcon(item.itemCategory),
                      size: 30,
                      color: AppTheme.primary,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        item.itemTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(status: item.claim.status),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '${item.claimantName}  ·  ${item.claimantNim}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Kartu perbandingan Ciri dari penemu (rahasia) vs Jawaban & Bukti tambahan pengaju (`14.png`).
  Widget _buildComparisonCard(ReviewClaimItem item) {
    final additionalNote = item.claim.additionalNote?.trim();
    final hasAdditionalNote =
        additionalNote != null && additionalNote.isNotEmpty;
    final hasAnyPrivatePhoto = item.hasClaimantProofPhoto ||
        (item.finderOriginalPhotoSignedUrl?.trim().isNotEmpty ?? false);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _DotSectionLabel(
            color: AppTheme.primary,
            label: 'Ciri dari penemu',
          ),
          const SizedBox(height: 8),
          Text(
            item.secretClue,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          const _DotSectionLabel(
            color: AppTheme.peach,
            label: 'Jawaban pengaju',
          ),
          const SizedBox(height: 8),
          Text(
            item.claim.claimedClue,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
              height: 1.4,
            ),
          ),
          if (hasAdditionalNote ||
              item.claim.additionalProofSubmittedAt != null) ...<Widget>[
            const SizedBox(height: 18),
            const _DotSectionLabel(
              color: AppTheme.gold,
              label: 'Bukti tambahan pengaju',
            ),
            const SizedBox(height: 8),
            Text(
              hasAdditionalNote
                  ? additionalNote
                  : 'Pengaju melampirkan foto bukti tambahan.',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppTheme.ink,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (hasAnyPrivatePhoto)
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _openEvidencePhotoViewer(item),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Lihat foto bukti',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: AppTheme.primary,
                    ),
                  ],
                ),
              ),
            )
          else
            const Text(
              'Tidak ada foto bukti privat yang dilampirkan.',
              style: TextStyle(fontSize: 13, color: AppTheme.muted),
            ),
        ],
      ),
    );
  }
}

class _DotSectionLabel extends StatelessWidget {
  const _DotSectionLabel({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
      ],
    );
  }
}

/// Layar 24 · Persetujuan klaim (konfirmasi eksklusif sebelum panggil `approve_claim_exclusively`).
class _ApproveClaimConfirmPage extends StatelessWidget {
  const _ApproveClaimConfirmPage({
    required this.item,
    required this.firstName,
    required this.competingCount,
    required this.fallbackIcon,
  });

  final ReviewClaimItem item;
  final String firstName;
  final int competingCount;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final trimmedPhoto = item.itemPublicPhotoUrl?.trim();
    final hasPhoto = trimmedPhoto != null && trimmedPhoto.isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _SimpleOrbitHeader(
              title: 'Persetujuan klaim',
              onBack: () => Navigator.of(context).pop(false),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              width: 72,
                              height: 72,
                              color: AppTheme.selected,
                              child: hasPhoto
                                  ? Image.network(
                                      trimmedPhoto,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => Icon(
                                        fallbackIcon,
                                        size: 30,
                                        color: AppTheme.primary,
                                      ),
                                    )
                                  : Icon(
                                      fallbackIcon,
                                      size: 30,
                                      color: AppTheme.primary,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  item.itemTitle,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${item.claimantName}  ·  ${item.claimantNim}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      'Setujui klaim $firstName?',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Setelah disetujui, kode pengambilan akan tersedia untuk $firstName.',
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0D4),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        competingCount > 0
                            ? 'Ada $competingCount klaim lain untuk barang ini yang masih menunggu dan akan otomatis ditolak.'
                            : 'Klaim lain untuk barang ini yang masih menunggu akan otomatis ditolak.',
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.warningText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: <Widget>[
                  OrbitButton(
                    label: 'Ya, setujui klaim',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(
                      'Batal',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Layar 26 · Alasan penolakan klaim (wajib `.trim()` min. 3 karakter).
class _RejectClaimReasonPage extends StatefulWidget {
  const _RejectClaimReasonPage({
    required this.item,
    required this.subtitle,
    required this.initialReason,
    required this.fallbackIcon,
  });

  final ReviewClaimItem item;
  final String subtitle;
  final String initialReason;
  final IconData fallbackIcon;

  @override
  State<_RejectClaimReasonPage> createState() => _RejectClaimReasonPageState();
}

class _RejectClaimReasonPageState extends State<_RejectClaimReasonPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _reasonController;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(text: widget.initialReason);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _confirmReject() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_reasonController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final trimmedPhoto = widget.item.itemPublicPhotoUrl?.trim();
    final hasPhoto = trimmedPhoto != null && trimmedPhoto.isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _SimpleOrbitHeader(
              title: 'Alasan penolakan',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: AppTheme.line),
                        ),
                        child: Row(
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                width: 72,
                                height: 72,
                                color: AppTheme.selected,
                                child: hasPhoto
                                    ? Image.network(
                                        trimmedPhoto,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Icon(
                                          widget.fallbackIcon,
                                          size: 30,
                                          color: AppTheme.primary,
                                        ),
                                      )
                                    : Icon(
                                        widget.fallbackIcon,
                                        size: 30,
                                        color: AppTheme.primary,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    widget.item.itemTitle,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.subtitle,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Alasan untuk pelapor atau pengaju',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _reasonController,
                        minLines: 4,
                        maxLines: 6,
                        validator: (value) {
                          final trimmed = value?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Alasan penolakan wajib diisi.';
                          }
                          if (trimmed.length < 3) {
                            return 'Tuliskan alasan minimal 3 karakter.';
                          }
                          return null;
                        },
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.ink,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Tulis alasan dengan jelas',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Alasan ini akan terlihat di Aktivitas saya.',
                        style: TextStyle(
                          fontSize: 14,
                          color: AppTheme.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: <Widget>[
                  OrbitButton(
                    label: 'Konfirmasi penolakan',
                    backgroundColor: AppTheme.danger,
                    onPressed: _confirmReject,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Batal',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Layar 27 · Bukti kepemilikan (menampilkan foto privat via signed URL dari `private-evidence`).
class _ClaimEvidenceViewerPage extends StatelessWidget {
  const _ClaimEvidenceViewerPage({
    required this.item,
    required this.fallbackIcon,
  });

  final ReviewClaimItem item;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final photoSections = <({String label, String? url})>[
      if (item.claim.proofPhotoUrl?.trim().isNotEmpty ?? false)
        (
          label: 'Foto privat dari pengaju (bukti awal)',
          url: item.initialProofSignedUrl,
        ),
      if (item.claim.additionalProofPhotoUrl?.trim().isNotEmpty ?? false)
        (
          label: 'Foto privat dari pengaju (bukti tambahan)',
          url: item.additionalProofSignedUrl,
        ),
      if (item.finderOriginalPhotoSignedUrl?.trim().isNotEmpty ?? false)
        (
          label: 'Foto asli barang dari penemu (privat)',
          url: item.finderOriginalPhotoSignedUrl,
        ),
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _SimpleOrbitHeader(
              title: 'Bukti kepemilikan',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: <Widget>[
                  ...photoSections.map(
                    (section) => Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              width: double.infinity,
                              height: 260,
                              color: AppTheme.selected,
                              child: (section.url != null &&
                                      section.url!.trim().isNotEmpty)
                                  ? Image.network(
                                      section.url!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          _buildFallbackPhoto(),
                                    )
                                  : _buildFallbackPhoto(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 18,
                                color: AppTheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  section.label,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.claimantName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.claim.claimedClue,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: AppTheme.muted,
                    ),
                  ),
                  if (item.claim.additionalNote?.trim().isNotEmpty ??
                      false) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      'Tambahan: ${item.claim.additionalNote!.trim()}',
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: AppTheme.ink,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: OrbitButton(
                label: 'Kembali ke pemeriksaan',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackPhoto() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(fallbackIcon, size: 42, color: AppTheme.primary),
          const SizedBox(height: 8),
          const Text(
            'Foto privat tidak dapat dimuat',
            style: TextStyle(fontSize: 13, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }
}

class _SimpleOrbitHeader extends StatelessWidget {
  const _SimpleOrbitHeader({
    required this.title,
    required this.onBack,
  });

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 42,
            height: 42,
            child: Material(
              color: AppTheme.surface,
              shape: const CircleBorder(
                side: BorderSide(color: AppTheme.line),
              ),
              child: IconButton(
                tooltip: 'Kembali',
                padding: EdgeInsets.zero,
                onPressed: onBack,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: AppTheme.ink,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
