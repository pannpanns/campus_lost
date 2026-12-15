import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/report_model.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../providers/catalog_provider.dart';

/// Layar 07 · Katalog Temuan (mengikuti referensi visual `docs/orbit02/screens/07.png`,
/// `22.png` untuk filter katalog, dan `33.png` untuk kondisi kosong/pencarian).
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.profile,
    this.onCreateLostReport,
    this.onProfileTap,
    this.onItemTap,
  });

  final UserProfile profile;
  final VoidCallback? onCreateLostReport;
  final VoidCallback? onProfileTap;
  final ValueChanged<ReportModel>? onItemTap;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final TextEditingController _searchController = TextEditingController();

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
        final provider = context.read<CatalogProvider>();
        _searchController.text = provider.searchQuery;
        provider.loadCatalog();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]}';
  }

  String _formatFullDate(DateTime date) {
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

  void _handleItemTap(ReportModel item) {
    if (widget.onItemTap != null) {
      widget.onItemTap!(item);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${item.title} · Detail barang (Layar 08) tersedia pada task T08.',
        ),
      ),
    );
  }

  Future<void> _openFilterSheet() async {
    final provider = context.read<CatalogProvider>();
    String? tempCategory = provider.selectedCategory;
    String? tempArea = provider.selectedArea;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final previewMatches = provider.filterItems(
              query: provider.searchQuery,
              category: tempCategory,
              areaName: tempArea,
            );

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  20 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                                tooltip: 'Tutup',
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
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
                              'Filter katalog',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        initialValue: tempCategory,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          hintText: 'Semua kategori',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Semua kategori'),
                          ),
                          ...CampusConstants.itemCategories.map(
                            (category) => DropdownMenuItem<String?>(
                              value: category,
                              child: Text(category),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setSheetState(() => tempCategory = value);
                        },
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Area',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String?>(
                        initialValue: tempArea,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          hintText: 'Semua area',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Semua area'),
                          ),
                          ...CampusConstants.campusAreas.map(
                            (area) => DropdownMenuItem<String?>(
                              value: area,
                              child: Text(area),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setSheetState(() => tempArea = value);
                        },
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Hasil yang sesuai (${previewMatches.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (previewMatches.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: const Text(
                            'Belum ada temuan yang cocok dengan kombinasi filter ini.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.muted,
                            ),
                          ),
                        )
                      else
                        _HorizontalCatalogCard(
                          item: previewMatches.first,
                          dateText: _formatFullDate(
                            previewMatches.first.eventDate,
                          ),
                          fallbackIcon:
                              _categoryIcon(previewMatches.first.category),
                          onTap: () {
                            provider.applyFilters(
                              category: tempCategory,
                              areaName: tempArea,
                            );
                            Navigator.of(sheetContext).pop();
                            _handleItemTap(previewMatches.first);
                          },
                        ),
                      const SizedBox(height: 20),
                      OrbitButton(
                        label: 'Lihat barang',
                        onPressed: () {
                          provider.applyFilters(
                            category: tempCategory,
                            areaName: tempArea,
                          );
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: () {
                            setSheetState(() {
                              tempCategory = null;
                              tempArea = null;
                            });
                            provider.resetFilters();
                          },
                          child: const Text(
                            'Atur ulang filter',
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
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CatalogProvider>();
    final items = provider.items;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: provider.loadCatalog,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 108),
          children: <Widget>[
            _buildTopBar(),
            const SizedBox(height: 18),
            _buildHeroBanner(),
            const SizedBox(height: 16),
            _buildSearchAndFilterBar(provider),
            if (provider.hasActiveFilter) ...<Widget>[
              const SizedBox(height: 12),
              _buildActiveFilterChips(provider),
            ],
            const SizedBox(height: 20),
            _buildBody(provider, items),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      children: <Widget>[
        Image.asset(
          'assets/images/logo.png',
          width: 30,
          height: 30,
          errorBuilder: (_, _, _) => Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            CampusConstants.appName,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ),
        Material(
          color: const Color(0xFFFFDECA),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onProfileTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Text(
                  _initials(widget.profile.fullName),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.navy,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 14, 20),
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Barangmu\nhilang?',
                  style: TextStyle(
                    fontSize: 24,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: widget.onCreateLostReport,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            'Buat laporan',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppTheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Image.asset(
            'assets/images/mascot.png',
            width: 112,
            height: 112,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox(
              width: 96,
              height: 96,
              child: Icon(
                Icons.manage_search_rounded,
                size: 64,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndFilterBar(CatalogProvider provider) {
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onChanged: provider.setSearchQuery,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
            decoration: InputDecoration(
              hintText: 'Cari barang atau lokasi',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.muted,
              ),
              suffixIcon: provider.searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        provider.clearSearch();
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppTheme.muted,
                      ),
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(26),
                borderSide: const BorderSide(color: AppTheme.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(26),
                borderSide: const BorderSide(
                  color: AppTheme.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            SizedBox(
              width: 50,
              height: 50,
              child: Material(
                color: AppTheme.navy,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _openFilterSheet,
                  child: const Tooltip(
                    message: 'Filter katalog',
                    child: Icon(
                      Icons.tune_rounded,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            if (provider.hasActiveFilter)
              Positioned(
                top: 2,
                right: 2,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppTheme.gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.background, width: 2),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildActiveFilterChips(CatalogProvider provider) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        if (provider.selectedCategory != null)
          InputChip(
            label: Text(provider.selectedCategory!),
            backgroundColor: AppTheme.selected,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.primary,
            ),
            deleteIconColor: AppTheme.primary,
            side: BorderSide.none,
            onDeleted: () => provider.applyFilters(
              category: null,
              areaName: provider.selectedArea,
            ),
          ),
        if (provider.selectedArea != null)
          InputChip(
            label: Text(provider.selectedArea!),
            backgroundColor: AppTheme.selected,
            labelStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.primary,
            ),
            deleteIconColor: AppTheme.primary,
            side: BorderSide.none,
            onDeleted: () => provider.applyFilters(
              category: provider.selectedCategory,
              areaName: null,
            ),
          ),
      ],
    );
  }

  Widget _buildBody(CatalogProvider provider, List<ReportModel> items) {
    if (provider.isLoading && provider.allPublishedItems.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: LoadingView(message: 'Memuat katalog temuan...'),
      );
    }

    if (provider.errorMessage != null &&
        provider.allPublishedItems.isEmpty) {
      return ErrorRetryView(
        message: provider.errorMessage!,
        onRetry: provider.loadCatalog,
      );
    }

    if (items.isEmpty) {
      return _buildEmptyState(provider);
    }

    final topGridItems = items.take(2).toList();
    final remainingItems = items.skip(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Baru ditemukan',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
            ),
            TextButton(
              onPressed: _openFilterSheet,
              child: Text(
                provider.hasActiveFilter ? 'Ubah filter' : 'Filter area',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (topGridItems.length == 2)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: _GridCatalogCard(
                  item: topGridItems[0],
                  dateText: _formatShortDate(topGridItems[0].eventDate),
                  fallbackIcon: _categoryIcon(topGridItems[0].category),
                  onTap: () => _handleItemTap(topGridItems[0]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _GridCatalogCard(
                  item: topGridItems[1],
                  dateText: _formatShortDate(topGridItems[1].eventDate),
                  fallbackIcon: _categoryIcon(topGridItems[1].category),
                  onTap: () => _handleItemTap(topGridItems[1]),
                ),
              ),
            ],
          )
        else
          _HorizontalCatalogCard(
            item: topGridItems.first,
            dateText: _formatShortDate(topGridItems.first.eventDate),
            fallbackIcon: _categoryIcon(topGridItems.first.category),
            onTap: () => _handleItemTap(topGridItems.first),
          ),
        if (remainingItems.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          ...remainingItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _HorizontalCatalogCard(
                item: item,
                dateText: _formatShortDate(item.eventDate),
                fallbackIcon: _categoryIcon(item.category),
                onTap: () => _handleItemTap(item),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildEmptyState(CatalogProvider provider) {
    final isFiltered = provider.hasSearchOrFilter;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            height: 136,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Image.asset(
                'assets/images/mascot.png',
                width: 96,
                height: 96,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.search_off_rounded,
                  size: 56,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            isFiltered
                ? 'Barang belum ditemukan'
                : 'Belum ada temuan tayang',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isFiltered
                ? 'Coba kata lain atau buat laporan agar kamu bisa melihat kandidat baru.'
                : 'Barang temuan yang sudah dimoderasi petugas pos akan muncul di katalog ini.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 18),
          if (widget.onCreateLostReport != null)
            OrbitButton(
              label: 'Buat laporan kehilangan',
              onPressed: widget.onCreateLostReport,
            ),
          if (isFiltered) ...<Widget>[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                _searchController.clear();
                provider.clearAllFiltersAndSearch();
              },
              child: const Text(
                'Hapus pencarian',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GridCatalogCard extends StatelessWidget {
  const _GridCatalogCard({
    required this.item,
    required this.dateText,
    required this.fallbackIcon,
    required this.onTap,
  });

  final ReportModel item;
  final String dateText;
  final IconData fallbackIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1.15,
                child: _CatalogItemPhoto(
                  photoUrl: item.publicPhotoUrl,
                  fallbackIcon: fallbackIcon,
                  borderRadius: 14,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${item.areaName} · $dateText',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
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

class _HorizontalCatalogCard extends StatelessWidget {
  const _HorizontalCatalogCard({
    required this.item,
    required this.dateText,
    required this.fallbackIcon,
    required this.onTap,
  });

  final ReportModel item;
  final String dateText;
  final IconData fallbackIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.line),
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 68,
                height: 68,
                child: _CatalogItemPhoto(
                  photoUrl: item.publicPhotoUrl,
                  fallbackIcon: fallbackIcon,
                  borderRadius: 14,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.areaName} · $dateText',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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

class _CatalogItemPhoto extends StatelessWidget {
  const _CatalogItemPhoto({
    required this.photoUrl,
    required this.fallbackIcon,
    required this.borderRadius,
  });

  final String? photoUrl;
  final IconData fallbackIcon;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = photoUrl?.trim();
    if (trimmedUrl == null || trimmedUrl.isEmpty) {
      return _buildPlaceholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.network(
        trimmedUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildPlaceholder(),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.selected,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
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
