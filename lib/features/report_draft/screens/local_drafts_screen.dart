import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/models/local_draft_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../auth_activity/providers/auth_provider.dart';
import '../providers/draft_provider.dart';
import 'report_found_screen.dart';
import 'report_lost_screen.dart';

/// Layar 06 · Draf Lokal SQLite per Akun + Layar 32 Foto Tidak Tersedia
/// (mengikuti referensi visual `docs/orbit02/screens/06.png` & `32.png`).
class LocalDraftsScreen extends StatefulWidget {
  const LocalDraftsScreen({
    super.key,
    this.userId,
    this.onBack,
    this.onOpenDraft,
  });

  /// ID akun mahasiswa aktif. Jika null, dibaca otomatis dari `AuthProvider`.
  final String? userId;

  /// Callback opsional tombol kembali.
  final VoidCallback? onBack;

  /// Callback opsional saat membuka draf untuk diedit.
  final ValueChanged<LocalDraftModel>? onOpenDraft;

  @override
  State<LocalDraftsScreen> createState() => _LocalDraftsScreenState();
}

class _LocalDraftsScreenState extends State<LocalDraftsScreen> {
  String? _loadedForUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadIfNeeded();
    });
  }

  @override
  void didUpdateWidget(covariant LocalDraftsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _loadIfNeeded(force: true);
    }
  }

  String? _resolveUserId(BuildContext context) {
    final explicit = widget.userId?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    try {
      return context.read<AuthProvider>().currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  void _loadIfNeeded({bool force = false}) {
    if (!mounted) {
      return;
    }
    final userId = _resolveUserId(context);
    if (userId == null || userId.isEmpty) {
      return;
    }
    if (!force && _loadedForUserId == userId) {
      return;
    }
    _loadedForUserId = userId;
    context.read<DraftProvider>().loadDrafts(userId);
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _handleOpenDraft(LocalDraftModel draft) async {
    if (widget.onOpenDraft != null) {
      widget.onOpenDraft!(draft);
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => draft.isFound
            ? ReportFoundScreen(userId: draft.userId, initialDraft: draft)
            : ReportLostScreen(userId: draft.userId, initialDraft: draft),
      ),
    );

    if (mounted) {
      _loadIfNeeded(force: true);
    }
  }

  Future<void> _handleResend(LocalDraftModel draft) async {
    final provider = context.read<DraftProvider>();
    final outcome = await provider.resendDraft(draft);
    if (!mounted) {
      return;
    }

    switch (outcome) {
      case DraftResendOutcome.sent:
      case DraftResendOutcome.failed:
        break;
      case DraftResendOutcome.requiresFoundPhotoReplacement:
        final updated = await Navigator.of(context).push<LocalDraftModel>(
          MaterialPageRoute<LocalDraftModel>(
            builder: (_) => _MissingFoundPhotoScreen(draft: draft),
          ),
        );
        if (updated != null && mounted) {
          _loadIfNeeded(force: true);
        }
        break;
      case DraftResendOutcome.confirmLostWithoutPhoto:
        await _showLostWithoutPhotoDialog(draft);
        break;
    }
  }

  Future<void> _showLostWithoutPhotoDialog(LocalDraftModel draft) async {
    final provider = context.read<DraftProvider>();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Foto Tidak Ditemukan',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          content: const Text(
            'File foto lokal untuk laporan kehilangan ini sudah terhapus. '
            'Anda tetap dapat mengirim laporan tanpa foto, atau buka draf untuk memilih foto baru.',
            style: TextStyle(fontSize: 14, color: AppTheme.muted),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _handleOpenDraft(draft);
              },
              child: const Text('Buka draf'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                provider.resendDraft(draft, allowLostWithoutMissingPhoto: true);
              },
              child: const Text('Kirim Tanpa Foto'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDeleteDraft(LocalDraftModel draft) async {
    final provider = context.read<DraftProvider>();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Hapus Draf?',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          content: Text(
            'Draf “${draft.title}” akan dihapus permanen dari perangkat ini.',
            style: const TextStyle(fontSize: 14, color: AppTheme.muted),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                provider.deleteDraft(
                  clientDraftId: draft.clientDraftId,
                  userId: draft.userId,
                );
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DraftProvider>();
    final userId = _resolveUserId(context);

    if (userId == null || userId.isEmpty) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: EmptyStateView(
            icon: Icons.person_off_outlined,
            title: 'Sesi Akun Tidak Tersedia',
            description:
                'Masuk terlebih dahulu untuk melihat draf laporan milik akun Anda.',
            actionLabel: 'Kembali',
            onAction: _handleBack,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: _buildHeader(),
            ),
            Expanded(
              child: _buildBody(provider, userId),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 48,
          height: 48,
          child: Material(
            color: AppTheme.surface,
            shape: const CircleBorder(
              side: BorderSide(color: AppTheme.line),
            ),
            child: IconButton(
              tooltip: 'Kembali',
              onPressed: _handleBack,
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppTheme.ink,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            'Draf lokal',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(DraftProvider provider, String userId) {
    if (provider.isLoading) {
      return const LoadingView(message: 'Memuat draf lokal...');
    }

    if (provider.errorMessage != null) {
      return ErrorRetryView(
        message: provider.errorMessage!,
        onRetry: () => provider.loadDrafts(userId),
      );
    }

    if (provider.drafts.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => provider.loadDrafts(userId),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: <Widget>[
            if (provider.successMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: _buildSuccessBanner(provider),
              ),
            const SizedBox(height: 48),
            const EmptyStateView(
              icon: Icons.folder_open_rounded,
              title: 'Belum Ada Draf Lokal',
              description:
                  'Laporan kehilangan atau temuan yang disimpan saat offline akan muncul di sini sesuai akun aktif.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => provider.loadDrafts(userId),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: <Widget>[
          Text(
            '${provider.drafts.length} laporan tersimpan di perangkat ini',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: AppTheme.muted,
            ),
          ),
          if (provider.successMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            _buildSuccessBanner(provider),
          ],
          if (provider.actionErrorMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            _buildActionErrorBanner(provider),
          ],
          const SizedBox(height: 16),
          ...provider.drafts.map(
            (draft) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _DraftCard(
                draft: draft,
                hasValidPhoto: provider.hasValidLocalPhoto(draft),
                showMissingPhotoNotice: provider.isPhotoMissingNotice(draft),
                isResendingThis: provider.isResending &&
                    provider.activeDraftId == draft.clientDraftId,
                isAnyResending: provider.isResending,
                onResend: () => _handleResend(draft),
                onEdit: () => _handleOpenDraft(draft),
                onDelete: () => _confirmDeleteDraft(draft),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessBanner(DraftProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.selected,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.check_circle_outline_rounded,
            color: AppTheme.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              provider.successMessage!,
              style: const TextStyle(
                color: AppTheme.ink,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tutup pesan',
            onPressed: provider.clearMessages,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildActionErrorBanner(DraftProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.danger.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.danger,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              provider.actionErrorMessage!,
              style: const TextStyle(
                color: AppTheme.danger,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tutup pesan',
            onPressed: provider.clearMessages,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.draft,
    required this.hasValidPhoto,
    required this.showMissingPhotoNotice,
    required this.isResendingThis,
    required this.isAnyResending,
    required this.onResend,
    required this.onEdit,
    required this.onDelete,
  });

  final LocalDraftModel draft;
  final bool hasValidPhoto;
  final bool showMissingPhotoNotice;
  final bool isResendingThis;
  final bool isAnyResending;
  final VoidCallback onResend;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 95,
                  height: 99,
                  color: hasValidPhoto
                      ? AppTheme.selected
                      : const Color(0xFFEFF3F9),
                  child: hasValidPhoto && draft.localPhotoPath != null
                      ? Image.file(
                          File(draft.localPhotoPath!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.image_outlined,
                            color: AppTheme.muted,
                            size: 28,
                          ),
                        )
                      : const Icon(
                          Icons.image_outlined,
                          color: AppTheme.muted,
                          size: 28,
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
                            draft.isFound ? 'Temuan' : 'Kehilangan',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.muted,
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Opsi draf',
                          enabled: !isAnyResending,
                          icon: const Icon(
                            Icons.more_horiz_rounded,
                            color: AppTheme.muted,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') {
                              onEdit();
                            } else if (value == 'delete') {
                              onDelete();
                            }
                          },
                          itemBuilder: (_) => const <PopupMenuEntry<String>>[
                            PopupMenuItem<String>(
                              value: 'edit',
                              child: Text('Edit draf'),
                            ),
                            PopupMenuItem<String>(
                              value: 'delete',
                              child: Text('Hapus draf'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Text(
                      draft.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      showMissingPhotoNotice
                          ? 'Foto tidak tersedia'
                          : draft.areaName,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: showMissingPhotoNotice
                            ? AppTheme.warningText
                            : AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: FilledButton(
                    onPressed: isAnyResending ? null : onResend,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.selected,
                      foregroundColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: isResendingThis
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          )
                        : Text(
                            draft.isFound && showMissingPhotoNotice
                                ? 'Ganti foto & kirim'
                                : 'Kirim ulang',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: isAnyResending ? null : onEdit,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.ink,
                    side: const BorderSide(color: AppTheme.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    'Buka draf',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Layar 32 · Foto Tidak Tersedia (`docs/orbit02/screens/32.png`)
/// khusus draf Lapor Temuan (`found`) yang file foto lokalnya terhapus.
class _MissingFoundPhotoScreen extends StatelessWidget {
  const _MissingFoundPhotoScreen({required this.draft});

  final LocalDraftModel draft;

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

  String _formatDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  Future<void> _pickReplacementPhoto(BuildContext context) async {
    final provider = context.read<DraftProvider>();
    final nav = Navigator.of(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'Ganti foto asli barang temuan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppTheme.primary,
                  ),
                  title: const Text('Ambil dari Kamera'),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final updated = await provider.replacePhotoFromSource(
                      draft: draft,
                      source: ImageSource.camera,
                    );
                    if (updated != null && context.mounted) {
                      nav.pop(updated);
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppTheme.primary,
                  ),
                  title: const Text('Pilih dari Galeri'),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final updated = await provider.replacePhotoFromSource(
                      draft: draft,
                      source: ImageSource.gallery,
                    );
                    if (updated != null && context.mounted) {
                      nav.pop(updated);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DraftProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Material(
                      color: AppTheme.surface,
                      shape: const CircleBorder(
                        side: BorderSide(color: AppTheme.line),
                      ),
                      child: IconButton(
                        tooltip: 'Kembali',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Foto tidak tersedia',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF3F9),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.image_not_supported_outlined,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              draft.title,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Draf temuan · ${_formatDate(draft.eventDate)}',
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
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
                decoration: BoxDecoration(
                  color: AppTheme.selected,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: AppTheme.surface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.photo_camera_outlined,
                        color: AppTheme.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Foto asli perlu diganti',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Isian drafmu masih tersimpan. Tambahkan foto baru sebelum mengirim laporan.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppTheme.ink,
                  height: 1.45,
                ),
              ),
              const Spacer(),
              OrbitButton(
                label: 'Ganti foto',
                isLoading: provider.isUpdatingPhoto,
                onPressed: () => _pickReplacementPhoto(context),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Kembali ke draf',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
