import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/report_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../providers/catalog_provider.dart';

/// Layar 08 · Detail Barang (mengikuti referensi visual `docs/orbit02/screens/08.png`,
/// `28.png`, dan `29.png`). Hanya menampilkan data publik tanpa ciri rahasia.
class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.reportId,
    required this.currentUserId,
    this.initialItem,
    this.onClaimTap,
  });

  final String reportId;
  final String currentUserId;
  final ReportModel? initialItem;
  final ValueChanged<ReportModel>? onClaimTap;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  static const List<String> _fullMonths = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CatalogProvider>().loadItemDetail(
              widget.reportId,
              initialItem: widget.initialItem,
            );
      }
    });
  }

  String _formatFullDate(DateTime date) {
    return '${date.day} ${_fullMonths[date.month - 1]} ${date.year}';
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

  void _handleClaim(ReportModel item) {
    if (widget.onClaimTap != null) {
      widget.onClaimTap!(item);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Formulir Ajukan Klaim (Layar 10) untuk "${item.title}" tersedia pada modul T10.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CatalogProvider>();
    final item = provider.selectedItem;

    if (provider.isDetailLoading && item == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: _buildSimpleAppBar(context),
        body: const LoadingView(message: 'Memuat detail barang...'),
      );
    }

    if (provider.detailErrorMessage != null && item == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: _buildSimpleAppBar(context),
        body: ErrorRetryView(
          message: provider.detailErrorMessage!,
          onRetry: () => provider.loadItemDetail(
            widget.reportId,
            forceRefresh: true,
          ),
        ),
      );
    }

    if (item == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        appBar: _buildSimpleAppBar(context),
        body: EmptyStateView(
          icon: Icons.inventory_2_outlined,
          title: 'Barang tidak tersedia',
          description:
              'Barang ini mungkin sudah diklaim, diserahkan, atau belum tayang di katalog.',
          actionLabel: 'Kembali',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }

    final isOwnReport = item.userId == widget.currentUserId;
    final canClaim = item.isPublished && !isOwnReport;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: () => provider.loadItemDetail(
          widget.reportId,
          initialItem: item,
          forceRefresh: true,
        ),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Stack(
                children: <Widget>[
                  SizedBox(
                    width: double.infinity,
                    height: 310,
                    child: _DetailPhotoBanner(
                      photoUrl: item.publicPhotoUrl,
                      fallbackIcon: _categoryIcon(item.category),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: SizedBox(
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
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 282),
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 44,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppTheme.line,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (item.status == 'published')
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.selected,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Text(
                                  'Tersedia di pos',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              )
                            else
                              StatusBadge(status: item.status),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.background,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: Text(
                                item.category,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.background,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: <Widget>[
                              _DetailInfoRow(
                                icon: Icons.location_on_outlined,
                                text: item.areaName,
                              ),
                              const SizedBox(height: 12),
                              _DetailInfoRow(
                                icon: Icons.calendar_today_outlined,
                                text:
                                    'Ditemukan ${_formatFullDate(item.eventDate)}',
                              ),
                              const SizedBox(height: 12),
                              const _DetailInfoRow(
                                icon: Icons.storefront_outlined,
                                text: CampusConstants.pickupPostName,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Deskripsi',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          item.publicDescription,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.5,
                            color: AppTheme.muted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (isOwnReport)
                          _NoticeBanner(
                            icon: Icons.info_outline_rounded,
                            text:
                                'Ini adalah laporan temuanmu sendiri. Tombol Ajukan Klaim dinonaktifkan.',
                          )
                        else if (!item.isPublished)
                          _NoticeBanner(
                            icon: Icons.lock_outline_rounded,
                            text:
                                'Barang ini sudah tidak berstatus tayang dan tidak dapat diklaim lagi.',
                          ),
                        if (isOwnReport || !item.isPublished)
                          const SizedBox(height: 14),
                        OrbitButton(
                          label: 'Ajukan klaim',
                          onPressed:
                              canClaim ? () => _handleClaim(item) : null,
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
    );
  }

  PreferredSizeWidget _buildSimpleAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: AppTheme.background,
      leading: IconButton(
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: const Text(
        'Detail barang',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _DetailPhotoBanner extends StatelessWidget {
  const _DetailPhotoBanner({
    required this.photoUrl,
    required this.fallbackIcon,
  });

  final String? photoUrl;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final trimmed = photoUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _buildPlaceholder();
    }

    return Image.network(
      trimmed,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppTheme.selected,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(
                  fallbackIcon,
                  size: 36,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Foto publik tidak ditampilkan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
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
        Icon(icon, size: 20, color: AppTheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.selected,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: AppTheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
