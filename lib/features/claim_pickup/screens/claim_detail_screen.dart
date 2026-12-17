import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../core/models/claim_model.dart';
import '../../../core/services/media_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../providers/claim_provider.dart';
import '../repositories/claim_repository.dart';

/// Layar 11 · Detail & Tindak Lanjut Klaim (mengikuti referensi visual
/// `docs/orbit02/screens/11.png` dan konfirmasi terkirim `23.png`).
class ClaimDetailScreen extends StatefulWidget {
  const ClaimDetailScreen({
    super.key,
    required this.claimId,
    required this.claimantId,
    this.initialDetail,
    this.mediaService,
    this.onViewActivity,
    this.onOpenPickup,
  });

  final String claimId;
  final String claimantId;
  final ClaimDetailData? initialDetail;
  final MediaService? mediaService;
  final VoidCallback? onViewActivity;
  final ValueChanged<ClaimDetailData>? onOpenPickup;

  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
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
  final TextEditingController _additionalNoteController =
      TextEditingController();

  late final MediaService _mediaService;
  String? _localAdditionalPhotoPath;

  @override
  void initState() {
    super.initState();
    _mediaService = widget.mediaService ?? MediaService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadDetail();
      }
    });
  }

  @override
  void dispose() {
    _additionalNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    await context.read<ClaimProvider>().loadClaimDetail(
          widget.claimId,
          initialDetail: widget.initialDetail,
        );
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  String _formatDateTime(DateTime date) {
    final local = date.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${_shortMonths[local.month - 1]}, $hh.$mm';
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
                  'Pilih foto bukti tambahan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Foto susulan dikompresi otomatis dan disimpan aman di bucket privat.',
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
        _localAdditionalPhotoPath = file.path;
      });
      context.read<ClaimProvider>().clearAdditionalProofError();
    } catch (_) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Izin kamera/galeri ditolak atau tidak tersedia. '
            'Kamu tetap dapat mengirim catatan tambahan.',
          ),
        ),
      );
    }
  }

  Future<void> _handleSubmitAdditionalProof() async {
    final provider = context.read<ClaimProvider>();
    provider.clearAdditionalProofError();

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    await provider.submitAdditionalProof(
      claimantId: widget.claimantId,
      additionalNote: _additionalNoteController.text,
      localPhotoPath: _localAdditionalPhotoPath,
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
    final detail = provider.selectedClaimDetail;

    if (provider.additionalProofSubmitted && detail != null) {
      return _buildAdditionalProofSuccessScreen(detail);
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _ClaimDetailTopBar(
              title: 'Detail klaim',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: _buildBody(provider, detail),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ClaimProvider provider, ClaimDetailData? detail) {
    // 1. Loading State
    if (provider.isLoadingDetail && detail == null) {
      return const LoadingView(message: 'Memuat detail klaim...');
    }

    // 2. Error State + Coba Lagi
    if (provider.detailError != null && detail == null) {
      return ErrorRetryView(
        message: provider.detailError!,
        onRetry: _loadDetail,
      );
    }

    // 3. Empty State
    if (detail == null) {
      return EmptyStateView(
        icon: Icons.assignment_outlined,
        title: 'Detail klaim tidak ditemukan',
        description:
            'Data klaim ini tidak tersedia atau tidak dapat diakses oleh akunmu.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).pop(),
      );
    }

    final claim = detail.claim;

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _loadDetail,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildItemHeaderCard(detail),
            const SizedBox(height: 18),
            _buildStatusDecisionCard(claim),
            const SizedBox(height: 24),
            _buildInitialProofSection(detail),
            if (claim.additionalProofSubmittedAt != null) ...<Widget>[
              const SizedBox(height: 22),
              _buildSubmittedAdditionalProofSection(detail),
            ],
            if (claim.canSubmitAdditionalProof) ...<Widget>[
              const SizedBox(height: 24),
              _buildAdditionalProofForm(provider),
            ],
            if (claim.status == 'rejected') ...<Widget>[
              const SizedBox(height: 22),
              _buildRejectedNotice(),
            ],
            if ((claim.isApproved || claim.isCompleted) &&
                widget.onOpenPickup != null) ...<Widget>[
              const SizedBox(height: 24),
              OrbitButton(
                label: claim.isCompleted
                    ? 'Lihat bukti serah terima'
                    : 'Lihat petunjuk pengambilan',
                onPressed: () => widget.onOpenPickup!(detail),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemHeaderCard(ClaimDetailData detail) {
    final trimmedPhoto = detail.itemPublicPhotoUrl?.trim();
    final hasPhoto = trimmedPhoto != null && trimmedPhoto.isNotEmpty;
    final subtitleParts = <String>[
      detail.itemAreaName,
      if (detail.itemEventDate != null) _formatShortDate(detail.itemEventDate!),
    ];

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
              width: 72,
              height: 72,
              color: AppTheme.selected,
              child: hasPhoto
                  ? Image.network(
                      trimmedPhoto,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Icon(
                        _categoryIcon(detail.itemCategory),
                        size: 30,
                        color: AppTheme.primary,
                      ),
                    )
                  : Icon(
                      _categoryIcon(detail.itemCategory),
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
                  detail.itemTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitleParts.join('  ·  '),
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

  Widget _buildStatusDecisionCard(ClaimModel claim) {
    final updatedAt = claim.updatedAt ?? claim.createdAt;
    final adminNote = claim.adminNote?.trim();

    if (claim.needsMoreProof) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.navy,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFECC4),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Perlu bukti',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.warningText,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              (adminNote != null && adminNote.isNotEmpty)
                  ? adminNote
                  : 'Petugas pos meminta bukti tambahan untuk memverifikasi kepemilikanmu.',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.3,
              ),
            ),
            if (updatedAt != null) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                'Petugas pos · ${_formatDateTime(updatedAt)}',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFFBFC8E0),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (claim.status == 'rejected') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.danger.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppTheme.danger.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            StatusBadge(status: claim.status),
            const SizedBox(height: 12),
            const Text(
              'Alasan petugas pos',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.danger,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              (adminNote != null && adminNote.isNotEmpty)
                  ? adminNote
                  : 'Klaim tidak memenuhi kriteria verifikasi kepemilikan.',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
                height: 1.4,
              ),
            ),
            if (updatedAt != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                'Diperbarui ${_formatDateTime(updatedAt)}',
                style: const TextStyle(fontSize: 12, color: AppTheme.muted),
              ),
            ],
          ],
        ),
      );
    }

    final defaultHeadline = switch (claim.status) {
      'approved' =>
        'Klaim disetujui. Silakan ambil barang di pos dengan membawa KTM.',
      'completed' => 'Barang telah diserahkan kepada pemilik di pos.',
      _ =>
        'Klaimmu sedang dalam antrean pemeriksaan petugas pos. Pantau pembaruannya di sini.',
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          StatusBadge(status: claim.status),
          const SizedBox(height: 12),
          Text(
            (adminNote != null && adminNote.isNotEmpty)
                ? adminNote
                : defaultHeadline,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
              height: 1.45,
            ),
          ),
          if (updatedAt != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'Diperbarui ${_formatDateTime(updatedAt)}',
              style: const TextStyle(fontSize: 12, color: AppTheme.muted),
            ),
          ],
        ],
      ),
    );
  }

  /// Menampilkan jawaban & foto bukti awal dalam mode read-only (tidak dapat diubah).
  Widget _buildInitialProofSection(ClaimDetailData detail) {
    final claim = detail.claim;
    final hasInitialPhoto =
        (claim.proofPhotoUrl?.trim().isNotEmpty ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Jawaban awal',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          claim.claimedClue,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppTheme.ink,
            height: 1.45,
          ),
        ),
        if (hasInitialPhoto) ...<Widget>[
          const SizedBox(height: 12),
          _PrivatePhotoPreviewCard(
            label: 'Bukti foto awal (privat · tidak dapat diubah)',
            signedUrl: detail.initialProofSignedUrl,
          ),
        ],
      ],
    );
  }

  Widget _buildSubmittedAdditionalProofSection(ClaimDetailData detail) {
    final claim = detail.claim;
    final note = claim.additionalNote?.trim();
    final hasPhoto =
        (claim.additionalProofPhotoUrl?.trim().isNotEmpty ?? false);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.check_circle_outline_rounded,
                size: 18,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Bukti tambahan telah dikirim',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              if (claim.additionalProofSubmittedAt != null)
                Text(
                  _formatDateTime(claim.additionalProofSubmittedAt!),
                  style: const TextStyle(fontSize: 12, color: AppTheme.muted),
                ),
            ],
          ),
          if (note != null && note.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              note,
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.ink,
                height: 1.45,
              ),
            ),
          ],
          if (hasPhoto) ...<Widget>[
            const SizedBox(height: 12),
            _PrivatePhotoPreviewCard(
              label: 'Foto bukti susulan (privat)',
              signedUrl: detail.additionalProofSignedUrl,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAdditionalProofForm(ClaimProvider provider) {
    final hasPhoto =
        _localAdditionalPhotoPath != null &&
        _localAdditionalPhotoPath!.isNotEmpty;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Catatan tambahan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _additionalNoteController,
            enabled: !provider.isSubmittingAdditionalProof,
            minLines: 3,
            maxLines: 5,
            validator: (value) => provider.validateAdditionalNote(
              value,
              hasPhoto: hasPhoto,
            ),
            onChanged: (_) => provider.clearAdditionalProofError(),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
            decoration: const InputDecoration(
              hintText: 'Contoh: Ini foto kunci saya minggu lalu.',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          _buildAdditionalPhotoPicker(provider.isSubmittingAdditionalProof),
          const SizedBox(height: 16),
          const Text(
            'Bukti tambahan bisa dikirim satu kali.',
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.muted,
            ),
          ),
          if (provider.additionalProofError != null) ...<Widget>[
            const SizedBox(height: 14),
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
                      provider.additionalProofError!,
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
          const SizedBox(height: 20),
          OrbitButton(
            label: 'Kirim bukti tambahan',
            isLoading: provider.isSubmittingAdditionalProof,
            onPressed: _handleSubmitAdditionalProof,
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalPhotoPicker(bool disabled) {
    final photoPath = _localAdditionalPhotoPath;
    if (photoPath == null || photoPath.isEmpty) {
      return InkWell(
        onTap: disabled ? null : _showPhotoSourceSheet,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const <Widget>[
              Icon(
                Icons.image_outlined,
                color: AppTheme.primary,
                size: 22,
              ),
              SizedBox(width: 12),
              Text(
                'Lampirkan foto',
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

    final file = File(photoPath);
    final fileExists = file.existsSync();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 56,
              height: 56,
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
                  'Foto bukti susulan siap dikirim',
                  style: TextStyle(
                    fontSize: 13,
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
                                _localAdditionalPhotoPath = null;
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

  Widget _buildRejectedNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.muted),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Klaim yang ditolak tidak dapat diajukan ulang pada barang yang sama.',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.muted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalProofSuccessScreen(ClaimDetailData detail) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _ClaimDetailTopBar(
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
                      'Bukti tambahan terkirim',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Bukti susulanmu telah ditambahkan tanpa mengubah jawaban awal. '
                      'Petugas akan memeriksa ulang klaimmu.',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 24),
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
                            child: Text(
                              detail.itemTitle,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          StatusBadge(status: detail.claim.status),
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

class _ClaimDetailTopBar extends StatelessWidget {
  const _ClaimDetailTopBar({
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

class _PrivatePhotoPreviewCard extends StatelessWidget {
  const _PrivatePhotoPreviewCard({
    required this.label,
    required this.signedUrl,
  });

  final String label;
  final String? signedUrl;

  @override
  Widget build(BuildContext context) {
    final trimmed = signedUrl?.trim();
    final hasUrl = trimmed != null && trimmed.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: AppTheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
              ),
            ],
          ),
          if (hasUrl) ...<Widget>[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                trimmed,
                width: double.infinity,
                height: 180,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 90,
                  color: AppTheme.selected,
                  alignment: Alignment.center,
                  child: const Text(
                    'Pratinjau foto privat tidak dapat dimuat',
                    style: TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                ),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 6),
            const Text(
              'Foto bukti tersimpan aman di bucket privat.',
              style: TextStyle(fontSize: 12, color: AppTheme.muted),
            ),
          ],
        ],
      ),
    );
  }
}
