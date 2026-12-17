import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../core/models/claim_model.dart';
import '../../../core/models/report_model.dart';
import '../../../core/services/media_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../providers/claim_provider.dart';

/// Layar 10 · Ajukan Klaim (mengikuti referensi visual `docs/orbit02/screens/10.png`
/// dan layar konfirmasi terkirim `docs/orbit02/screens/23.png`).
class SubmitClaimScreen extends StatefulWidget {
  const SubmitClaimScreen({
    super.key,
    required this.foundItem,
    required this.claimantId,
    this.initialLostReportId,
    this.mediaService,
    this.onViewActivity,
  });

  final ReportModel foundItem;
  final String claimantId;
  final String? initialLostReportId;
  final MediaService? mediaService;
  final VoidCallback? onViewActivity;

  @override
  State<SubmitClaimScreen> createState() => _SubmitClaimScreenState();
}

class _SubmitClaimScreenState extends State<SubmitClaimScreen> {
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

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _clueController = TextEditingController();

  late final MediaService _mediaService;
  String? _selectedLostReportId;
  String? _localPhotoPath;
  bool _hasAppliedInitialLostReport = false;

  @override
  void initState() {
    super.initState();
    _mediaService = widget.mediaService ?? MediaService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadFormPrerequisites();
      }
    });
  }

  @override
  void dispose() {
    _clueController.dispose();
    super.dispose();
  }

  Future<void> _loadFormPrerequisites() async {
    await context.read<ClaimProvider>().prepareClaimForm(
          foundReportId: widget.foundItem.id,
          claimantId: widget.claimantId,
        );

    if (!mounted) {
      return;
    }

    if (!_hasAppliedInitialLostReport && widget.initialLostReportId != null) {
      final openReports = context.read<ClaimProvider>().myOpenLostReports;
      final matched = openReports.any(
        (report) => report.id == widget.initialLostReportId,
      );
      if (matched) {
        setState(() {
          _selectedLostReportId = widget.initialLostReportId;
          _hasAppliedInitialLostReport = true;
        });
      }
    }
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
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
    if (lower.contains('buku') || lower.contains('tulis')) {
      return Icons.menu_book_outlined;
    }
    return Icons.inventory_2_outlined;
  }

  Future<void> _showPhotoSourceSheet() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pilih sumber bukti foto',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Foto akan dikompresi otomatis dan disimpan di bucket privat.',
                  style: TextStyle(fontSize: 13, color: AppTheme.muted),
                ),
                const SizedBox(height: 14),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.selected,
                    foregroundColor: AppTheme.primary,
                    child: Icon(Icons.camera_alt_outlined),
                  ),
                  title: const Text(
                    'Ambil foto dari Kamera',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.selected,
                    foregroundColor: AppTheme.primary,
                    child: Icon(Icons.photo_library_outlined),
                  ),
                  title: const Text(
                    'Pilih dari Galeri',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null || !mounted) {
      return;
    }

    try {
      final file = await _mediaService.pickAndPersistPhoto(source);
      if (!mounted || file == null) {
        return;
      }
      setState(() {
        _localPhotoPath = file.path;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Izin kamera/galeri ditolak atau tidak tersedia. '
            'Kamu tetap dapat mengirim klaim tanpa foto bukti.',
          ),
        ),
      );
    }
  }

  Future<void> _handleSubmit() async {
    final provider = context.read<ClaimProvider>();
    provider.clearSubmitError();

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    await provider.submitClaim(
      foundItem: widget.foundItem,
      claimantId: widget.claimantId,
      claimedClue: _clueController.text,
      lostReportId: _selectedLostReportId,
      localPhotoPath: _localPhotoPath,
    );
  }

  void _handleFinishToActivity() {
    if (widget.onViewActivity != null) {
      widget.onViewActivity!();
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ClaimProvider>();

    if (provider.submittedClaim != null) {
      return _buildSuccessScreen(context, provider.submittedClaim!);
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _OrbitTopBar(
              title: 'Ajukan klaim',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: _buildBody(context, provider),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ClaimProvider provider) {
    // 1. State Loading
    if (provider.isLoadingForm) {
      return const LoadingView(message: 'Menyiapkan formulir klaim...');
    }

    // 2. State Error + tombol Coba Lagi
    if (provider.formLoadError != null) {
      return ErrorRetryView(
        message: provider.formLoadError!,
        onRetry: _loadFormPrerequisites,
      );
    }

    // 3. State Diblokir / Empty Guard (milik sendiri, tidak tayang, atau klaim ganda)
    if (widget.foundItem.userId == widget.claimantId) {
      return EmptyStateView(
        icon: Icons.info_outline_rounded,
        title: 'Tidak dapat mengklaim laporan sendiri',
        description:
            'Barang ini tercatat sebagai laporan temuan milik akunmu sendiri.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).pop(),
      );
    }

    if (!widget.foundItem.isPublished) {
      return EmptyStateView(
        icon: Icons.lock_outline_rounded,
        title: 'Barang tidak tersedia untuk diklaim',
        description:
            'Status barang ini sudah bukan tayang di katalog sehingga klaim baru tidak dapat diajukan.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).pop(),
      );
    }

    if (provider.hasExistingClaim) {
      return _buildDuplicateClaimBlockedView(provider.existingClaim!);
    }

    // 4. Form Ajukan Klaim (sesuai Orbit 02 Layar 10)
    final openLostReports = provider.myOpenLostReports;
    final effectiveSelectedLostId = openLostReports.any(
      (report) => report.id == _selectedLostReportId,
    )
        ? _selectedLostReportId
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _FoundItemSummaryCard(
              item: widget.foundItem,
              fallbackIcon: _categoryIcon(widget.foundItem.category),
            ),
            const SizedBox(height: 24),
            const Text(
              'Laporan terkait (opsional)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              key: ValueKey<String?>(effectiveSelectedLostId),
              initialValue: effectiveSelectedLostId,
              isExpanded: true,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppTheme.muted,
              ),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppTheme.ink,
              ),
              decoration: const InputDecoration(
                constraints: BoxConstraints(minHeight: 50),
              ),
              items: <DropdownMenuItem<String?>>[
                DropdownMenuItem<String?>(
                  value: null,
                  child: Text(
                    openLostReports.isEmpty
                        ? 'Tidak ditautkan (belum ada laporan kehilangan aktif)'
                        : 'Tidak menautkan laporan kehilangan',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.muted,
                    ),
                  ),
                ),
                ...openLostReports.map(
                  (report) => DropdownMenuItem<String?>(
                    value: report.id,
                    child: Text(
                      '${report.title} · ${_formatShortDate(report.eventDate)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: provider.isSubmitting
                  ? null
                  : (value) {
                      setState(() {
                        _selectedLostReportId = value;
                      });
                    },
            ),
            const SizedBox(height: 22),
            const Text(
              'Ciri khusus barang',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _clueController,
              enabled: !provider.isSubmitting,
              minLines: 4,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              validator: provider.validateClaimedClue,
              onChanged: (_) => provider.clearSubmitError(),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppTheme.ink,
              ),
              decoration: const InputDecoration(
                hintText:
                    'Sebutkan ciri rahasia yang hanya pemilik tahu, misal: inisial di balik gantungan atau isi bagian dalam.',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 22),
            _buildProofPhotoSection(provider.isSubmitting),
            const SizedBox(height: 24),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    size: 20,
                    color: AppTheme.muted,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Hanya kamu dan petugas yang bisa melihat bukti. '
                    'Setiap barang hanya bisa kamu klaim satu kali.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: AppTheme.muted,
                    ),
                  ),
                ),
              ],
            ),
            if (provider.submitError != null) ...<Widget>[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.danger.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: AppTheme.danger,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        provider.submitError!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),
            OrbitButton(
              label: 'Kirim klaim',
              isLoading: provider.isSubmitting,
              onPressed: _handleSubmit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProofPhotoSection(bool disabled) {
    final photoPath = _localPhotoPath;
    final hasPhoto = photoPath != null && photoPath.isNotEmpty;

    if (!hasPhoto) {
      return InkWell(
        onTap: disabled ? null : _showPhotoSourceSheet,
        borderRadius: BorderRadius.circular(19),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
          decoration: BoxDecoration(
            color: AppTheme.selected,
            borderRadius: BorderRadius.circular(19),
          ),
          child: const Row(
            children: <Widget>[
              Icon(
                Icons.camera_alt_outlined,
                color: AppTheme.primary,
                size: 22,
              ),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Tambahkan bukti foto (opsional)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final file = File(photoPath);
    final fileExists = file.existsSync();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 64,
              height: 64,
              color: AppTheme.selected,
              child: fileExists
                  ? Image.file(
                      file,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.image_outlined,
                        color: AppTheme.primary,
                      ),
                    )
                  : const Icon(
                      Icons.image_outlined,
                      color: AppTheme.primary,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Bukti foto terlampir',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  p.basename(photoPath),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  children: <Widget>[
                    GestureDetector(
                      onTap: disabled ? null : _showPhotoSourceSheet,
                      child: const Text(
                        'Ganti foto',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: disabled
                          ? null
                          : () {
                              setState(() {
                                _localPhotoPath = null;
                              });
                            },
                      child: const Text(
                        'Hapus',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDuplicateClaimBlockedView(ClaimModel existingClaim) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.selected,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    size: 32,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                StatusBadge(status: existingClaim.status),
                const SizedBox(height: 12),
                const Text(
                  'Klaim sudah pernah diajukan',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Kamu sudah mengajukan klaim untuk "${widget.foundItem.title}". '
                  'Setiap mahasiswa hanya dapat mengajukan 1 klaim per barang temuan. '
                  'Pantau perkembangannya melalui menu Aktivitas Saya.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 20),
                OrbitButton(
                  label: 'Lihat aktivitas',
                  onPressed: _handleFinishToActivity,
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Kembali ke detail barang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Layar konfirmasi sukses sesuai `docs/orbit02/screens/23.png`.
  Widget _buildSuccessScreen(BuildContext context, ClaimModel claim) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _OrbitTopBar(
              title: 'Status klaim',
              onBack: _handleFinishToActivity,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: double.infinity,
                      height: 210,
                      decoration: BoxDecoration(
                        color: AppTheme.primary,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Image.asset(
                          'assets/images/mascot.png',
                          height: 155,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 80,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'Klaim terkirim',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Petugas akan memeriksa jawabanmu.\n'
                      'Cek perkembangannya di Aktivitas saya.',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.history_rounded,
                            color: AppTheme.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                const Text(
                                  'Menunggu pemeriksaan',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.foundItem.title,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(status: claim.status),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: OrbitButton(
                label: 'Lihat aktivitas',
                onPressed: _handleFinishToActivity,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitTopBar extends StatelessWidget {
  const _OrbitTopBar({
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

class _FoundItemSummaryCard extends StatelessWidget {
  const _FoundItemSummaryCard({
    required this.item,
    required this.fallbackIcon,
  });

  final ReportModel item;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final trimmedPhoto = item.publicPhotoUrl?.trim();
    final hasPhoto = trimmedPhoto != null && trimmedPhoto.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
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
              width: 84,
              height: 84,
              color: AppTheme.selected,
              child: hasPhoto
                  ? Image.network(
                      trimmedPhoto,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        fallbackIcon,
                        size: 32,
                        color: AppTheme.primary,
                      ),
                    )
                  : Icon(
                      fallbackIcon,
                      size: 32,
                      color: AppTheme.primary,
                    ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.areaName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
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
}
