import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../providers/claim_provider.dart';
import '../repositories/claim_repository.dart';

/// Layar 12 · Pengambilan Saya (mengikuti referensi visual `docs/orbit02/screens/12.png`
/// untuk status `approved` dan `docs/orbit02/screens/18.png` untuk status `completed`).
class MyPickupScreen extends StatefulWidget {
  const MyPickupScreen({
    super.key,
    required this.claimId,
    this.initialPickup,
    this.onBackToActivity,
    this.onBackToCatalog,
  });

  final String claimId;
  final PickupInfoData? initialPickup;
  final VoidCallback? onBackToActivity;
  final VoidCallback? onBackToCatalog;

  @override
  State<MyPickupScreen> createState() => _MyPickupScreenState();
}

class _MyPickupScreenState extends State<MyPickupScreen> {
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
        _loadPickup();
      }
    });
  }

  Future<void> _loadPickup() async {
    await context.read<ClaimProvider>().loadPickupInfo(
          widget.claimId,
          initialPickup: widget.initialPickup,
        );
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  String _formatDateTimeWita(DateTime date) {
    final local = date.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${_formatShortDate(local)}  ·  $hh.$mm WITA';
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

  Future<void> _copyPickupCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Kode pengambilan $code disalin.')),
    );
  }

  void _handleBackToActivity() {
    if (widget.onBackToActivity != null) {
      widget.onBackToActivity!();
      return;
    }
    Navigator.of(context).pop();
  }

  void _handleBackToCatalog() {
    if (widget.onBackToCatalog != null) {
      widget.onBackToCatalog!();
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ClaimProvider>();
    final info = provider.selectedPickupInfo;
    final isCompleted = info?.claim.isCompleted == true;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _PickupTopBar(
              title: isCompleted ? 'Bukti pengambilan' : 'Pengambilan saya',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: _buildBody(provider, info),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ClaimProvider provider, PickupInfoData? info) {
    // 1. State Loading
    if (provider.isLoadingPickup && info == null) {
      return const LoadingView(message: 'Memuat informasi pengambilan...');
    }

    // 2. State Error + tombol Coba Lagi
    if (provider.pickupError != null && info == null) {
      return ErrorRetryView(
        message: provider.pickupError!,
        onRetry: _loadPickup,
      );
    }

    // 3. State Empty / Klaim belum disetujui
    if (info == null) {
      return EmptyStateView(
        icon: Icons.confirmation_number_outlined,
        title: 'Informasi pengambilan tidak ditemukan',
        description:
            'Data pengambilan untuk klaim ini tidak tersedia atau belum dapat diakses.',
        actionLabel: 'Kembali',
        onAction: _handleBackToActivity,
      );
    }

    final claim = info.claim;
    if (!claim.isApproved && !claim.isCompleted) {
      return EmptyStateView(
        icon: Icons.hourglass_empty_rounded,
        title: 'Belum siap diambil',
        description:
            'Kode pengambilan dan petunjuk pos baru muncul setelah klaimmu disetujui petugas pos.',
        actionLabel: 'Kembali ke aktivitas',
        onAction: _handleBackToActivity,
      );
    }

    // 4. State Success — Mode Completed (`18.png`) atau Approved (`12.png`)
    if (claim.isCompleted) {
      return _buildCompletedReceipt(info);
    }
    return _buildApprovedTicket(info);
  }

  /// Tampilan klaim `approved` sesuai `docs/orbit02/screens/12.png`.
  Widget _buildApprovedTicket(PickupInfoData info) {
    final pickupCode = (info.claim.pickupCode?.trim().isNotEmpty ?? false)
        ? info.claim.pickupCode!.trim()
        : '-';
    final adminNote = info.claim.adminNote?.trim();

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _loadPickup,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                            color: AppTheme.gold,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 30,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Klaim disetujui',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: pickupCode == '-'
                              ? null
                              : () => _copyPickupCode(pickupCode),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  pickupCode,
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                                if (pickupCode != '-') ...<Widget>[
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.copy_rounded,
                                    size: 18,
                                    color: Color(0xFFD6E2FF),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const _TicketDashedDivider(
                    notchColor: AppTheme.background,
                    dashColor: Color(0x66FFFFFF),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                    child: Row(
                      children: <Widget>[
                        _ItemThumbnail(
                          photoUrl: info.itemPublicPhotoUrl,
                          fallbackIcon: _categoryIcon(info.itemCategory),
                          size: 62,
                          onBlueBackground: true,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                info.itemTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Tunjukkan kode ini ke petugas',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFFDCE6FF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            const Text(
              'Ambil di pos',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.line),
              ),
              child: const Column(
                children: <Widget>[
                  _PosInfoRow(
                    icon: Icons.location_on_outlined,
                    text: CampusConstants.pickupPostLocation,
                  ),
                  SizedBox(height: 16),
                  _PosInfoRow(
                    icon: Icons.history_rounded,
                    text: CampusConstants.pickupPostHours,
                  ),
                  SizedBox(height: 16),
                  _PosInfoRow(
                    icon: Icons.credit_card_outlined,
                    text: 'Bawa KTM asli',
                  ),
                ],
              ),
            ),
            if (adminNote != null && adminNote.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.selected,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        adminNote,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),
            Center(
              child: TextButton(
                onPressed: _handleBackToActivity,
                child: const Text(
                  'Kembali ke aktivitas',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tampilan bukti serah terima `completed` sesuai `docs/orbit02/screens/18.png`.
  Widget _buildCompletedReceipt(PickupInfoData info) {
    final handover = info.handover;
    final handedOverAt = handover?.handedOverAt ??
        info.claim.updatedAt ??
        info.claim.createdAt;
    final itemSubtitleParts = <String>[
      info.itemAreaName,
      if (info.itemEventDate != null) _formatShortDate(info.itemEventDate!),
    ];
    final officerName = (info.adminName?.trim().isNotEmpty ?? false)
        ? info.adminName!.trim()
        : 'Petugas Pos Kampus';
    final notes = handover?.notes?.trim();

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _loadPickup,
      child: Column(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: AppTheme.line),
                ),
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                      child: Column(
                        children: <Widget>[
                          Container(
                            width: 62,
                            height: 62,
                            decoration: const BoxDecoration(
                              color: AppTheme.selected,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 30,
                              color: AppTheme.primary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Barang sudah diambil',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          if (handedOverAt != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              _formatDateTimeWita(handedOverAt),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Row(
                            children: <Widget>[
                              _ItemThumbnail(
                                photoUrl: info.itemPublicPhotoUrl,
                                fallbackIcon: _categoryIcon(info.itemCategory),
                                size: 64,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      info.itemTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      itemSubtitleParts.join('  ·  '),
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
                        ],
                      ),
                    ),
                    const _TicketDashedDivider(
                      notchColor: AppTheme.background,
                      dashColor: AppTheme.line,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                      child: Column(
                        children: <Widget>[
                          _ReceiptRow(
                            label: 'Penerima',
                            value: handover?.receiverName ?? '-',
                          ),
                          const SizedBox(height: 16),
                          _ReceiptRow(
                            label: 'NIM',
                            value: handover?.receiverNim ?? '-',
                          ),
                          const SizedBox(height: 16),
                          _ReceiptRow(
                            label: 'Petugas',
                            value: officerName,
                          ),
                          const SizedBox(height: 16),
                          const _ReceiptRow(
                            label: 'Lokasi',
                            value: CampusConstants.pickupPostLocation,
                          ),
                          if (notes != null && notes.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 16),
                            _ReceiptRow(
                              label: 'Catatan',
                              value: notes,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: OrbitButton(
              label: 'Kembali ke katalog',
              onPressed: _handleBackToCatalog,
            ),
          ),
        ],
      ),
    );
  }
}

class _PickupTopBar extends StatelessWidget {
  const _PickupTopBar({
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

class _ItemThumbnail extends StatelessWidget {
  const _ItemThumbnail({
    required this.photoUrl,
    required this.fallbackIcon,
    required this.size,
    this.onBlueBackground = false,
  });

  final String? photoUrl;
  final IconData fallbackIcon;
  final double size;
  final bool onBlueBackground;

  @override
  Widget build(BuildContext context) {
    final trimmed = photoUrl?.trim();
    final hasPhoto = trimmed != null && trimmed.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: size,
        height: size,
        color: onBlueBackground
            ? Colors.white.withValues(alpha: 0.16)
            : AppTheme.selected,
        child: hasPhoto
            ? Image.network(
                trimmed,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  fallbackIcon,
                  size: size * 0.45,
                  color: onBlueBackground ? Colors.white : AppTheme.primary,
                ),
              )
            : Icon(
                fallbackIcon,
                size: size * 0.45,
                color: onBlueBackground ? Colors.white : AppTheme.primary,
              ),
      ),
    );
  }
}

class _PosInfoRow extends StatelessWidget {
  const _PosInfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 22, color: AppTheme.primary),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.muted,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _TicketDashedDivider extends StatelessWidget {
  const _TicketDashedDivider({
    required this.notchColor,
    required this.dashColor,
  });

  final Color notchColor;
  final Color dashColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 22,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: LayoutBuilder(
              builder: (_, constraints) {
                final count = (constraints.maxWidth / 12).floor().clamp(6, 40);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List<Widget>.generate(
                    count,
                    (_) => Container(
                      width: 6,
                      height: 1.5,
                      color: dashColor,
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: -11,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: notchColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            right: -11,
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: notchColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
