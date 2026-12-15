import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/models/report_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../providers/match_provider.dart';
import 'item_detail_screen.dart';

/// Layar 09 · Kandidat untuk Laporan Saya (mengikuti referensi visual `docs/orbit02/screens/09.png`).
class CandidateMatchesScreen extends StatefulWidget {
  const CandidateMatchesScreen({
    super.key,
    required this.userId,
    this.initialLostReport,
    this.initialLostReportId,
    this.onSelectCandidate,
    this.onCreateLostReport,
  });

  final String userId;
  final ReportModel? initialLostReport;
  final String? initialLostReportId;
  final ValueChanged<ReportModel>? onSelectCandidate;
  final VoidCallback? onCreateLostReport;

  @override
  State<CandidateMatchesScreen> createState() => _CandidateMatchesScreenState();
}

class _CandidateMatchesScreenState extends State<CandidateMatchesScreen> {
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
        context.read<MatchProvider>().loadCandidates(
              userId: widget.userId,
              initialLostReport: widget.initialLostReport,
              initialLostReportId: widget.initialLostReportId,
            );
      }
    });
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]}';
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

  void _openCandidateDetail(ReportModel foundItem) {
    if (widget.onSelectCandidate != null) {
      widget.onSelectCandidate!(foundItem);
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemDetailScreen(
          reportId: foundItem.id,
          currentUserId: widget.userId,
          initialItem: foundItem,
        ),
      ),
    );
  }

  Future<void> _openLostReportPicker(MatchProvider provider) async {
    final selected = provider.selectedLostReport;
    if (provider.myLostReports.isEmpty) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Pilih laporan kehilangan',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Kandidat akan diurutkan otomatis berdasarkan kategori, area, dan tanggal.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: provider.myLostReports.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) {
                      final report = provider.myLostReports[index];
                      final isSelected = selected?.id == report.id;
                      return Material(
                        color: isSelected
                            ? AppTheme.selected
                            : AppTheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            provider.selectLostReport(report);
                            Navigator.of(sheetContext).pop();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected
                                    ? AppTheme.primary
                                    : AppTheme.line,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        report.title,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${report.category} · ${report.areaName} · ${_formatShortDate(report.eventDate)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppTheme.primary,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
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
    final provider = context.watch<MatchProvider>();
    final selected = provider.selectedLostReport;
    final candidates = provider.candidates;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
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
                      'Kandidat barang',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _buildBody(provider, selected, candidates),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    MatchProvider provider,
    ReportModel? selected,
    List<CandidateMatch> candidates,
  ) {
    if (provider.isLoading && selected == null) {
      return const LoadingView(message: 'Mencari kandidat yang cocok...');
    }

    if (provider.errorMessage != null && selected == null) {
      return ErrorRetryView(
        message: provider.errorMessage!,
        onRetry: () => provider.loadCandidates(
          userId: widget.userId,
          initialLostReport: widget.initialLostReport,
          initialLostReportId: widget.initialLostReportId,
        ),
      );
    }

    if (selected == null) {
      return EmptyStateView(
        icon: Icons.search_off_rounded,
        title: 'Belum ada laporan kehilangan aktif',
        description:
            'Buat laporan kehilangan berstatus terbuka terlebih dahulu untuk mencocokkan kandidat dari pos.',
        actionLabel:
            widget.onCreateLostReport != null ? 'Buat laporan kehilangan' : null,
        onAction: widget.onCreateLostReport,
      );
    }

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: () => provider.loadCandidates(
        userId: widget.userId,
        initialLostReport: selected,
      ),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: <Widget>[
          _LostReportSelectorCard(
            report: selected,
            dateText: _formatShortDate(selected.eventDate),
            canSwitch: provider.myLostReports.length > 1,
            onTap: () => _openLostReportPicker(provider),
          ),
          const SizedBox(height: 22),
          Text(
            '${candidates.length} kemungkinan cocok',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 14),
          if (candidates.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppTheme.line),
              ),
              child: EmptyStateView(
                icon: Icons.inventory_2_outlined,
                title: 'Belum ada kandidat ${selected.category}',
                description:
                    'Belum ada barang temuan berstatus tayang pada kategori ${selected.category}. Tarik ke bawah untuk menyegarkan.',
              ),
            )
          else ...<Widget>[
            _FeaturedCandidateCard(
              match: candidates.first,
              dateText: _formatShortDate(candidates.first.foundItem.eventDate),
              fallbackIcon: _categoryIcon(candidates.first.foundItem.category),
              onTap: () => _openCandidateDetail(candidates.first.foundItem),
            ),
            if (candidates.length > 1) ...<Widget>[
              const SizedBox(height: 14),
              ...candidates.skip(1).map(
                (match) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _CompactCandidateCard(
                    match: match,
                    dateText: _formatShortDate(match.foundItem.eventDate),
                    fallbackIcon: _categoryIcon(match.foundItem.category),
                    onTap: () => _openCandidateDetail(match.foundItem),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _LostReportSelectorCard extends StatelessWidget {
  const _LostReportSelectorCard({
    required this.report,
    required this.dateText,
    required this.canSwitch,
    required this.onTap,
  });

  final ReportModel report;
  final String dateText;
  final bool canSwitch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.navy,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 18, 16),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Laporan saya',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFB7C2DE),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${report.title}  ·  $dateText',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${report.category} · ${report.areaName}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFD5DEF2),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                canSwitch
                    ? Icons.keyboard_arrow_down_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedCandidateCard extends StatelessWidget {
  const _FeaturedCandidateCard({
    required this.match,
    required this.dateText,
    required this.fallbackIcon,
    required this.onTap,
  });

  final CandidateMatch match;
  final String dateText;
  final IconData fallbackIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = match.foundItem;
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: double.infinity,
                  height: 156,
                  child: _CandidatePhoto(
                    photoUrl: item.publicPhotoUrl,
                    fallbackIcon: fallbackIcon,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item.areaName} · $dateText',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: match.matchReasons
                          .map((reason) => _MatchReasonChip(label: reason))
                          .toList(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.north_east_rounded,
                    size: 20,
                    color: AppTheme.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactCandidateCard extends StatelessWidget {
  const _CompactCandidateCard({
    required this.match,
    required this.dateText,
    required this.fallbackIcon,
    required this.onTap,
  });

  final CandidateMatch match;
  final String dateText;
  final IconData fallbackIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = match.foundItem;
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: _CandidatePhoto(
                    photoUrl: item.publicPhotoUrl,
                    fallbackIcon: fallbackIcon,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.areaName} · $dateText',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: match.matchReasons
                          .map((reason) => _MatchReasonChip(label: reason))
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchReasonChip extends StatelessWidget {
  const _MatchReasonChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.selected,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppTheme.primary,
        ),
      ),
    );
  }
}

class _CandidatePhoto extends StatelessWidget {
  const _CandidatePhoto({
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
        child: Icon(
          fallbackIcon,
          size: 32,
          color: AppTheme.primary,
        ),
      ),
    );
  }
}
