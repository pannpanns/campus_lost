import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_field.dart';
import '../../../core/widgets/orbit_staff_header.dart';
import '../../../core/widgets/orbit_tabs.dart';
import '../providers/handover_provider.dart';
import '../repositories/handover_repository.dart';

/// Layar 15 · Serah Terima Admin (mengikuti `docs/orbit02/screens/15.png` & `25.png`).
class HandoverScreen extends StatefulWidget {
  const HandoverScreen({
    super.key,
    required this.adminProfile,
    this.onLogout,
    this.isPreviewMode = false,
  });

  final UserProfile adminProfile;
  final VoidCallback? onLogout;
  final bool isPreviewMode;

  @override
  State<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends State<HandoverScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  String? _selectedClaimId;
  bool _ktmVerified = false;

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
        context.read<HandoverProvider>().loadData();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String _formatShortDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  String _formatFullDate(DateTime date) {
    return '${date.day} ${_fullMonths[date.month - 1]} ${date.year}';
  }

  String _formatWitaTime(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour.$minute WITA';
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

  Future<void> _handleConfirm(ApprovedPickupItem item) async {
    FocusScope.of(context).unfocus();
    final provider = context.read<HandoverProvider>();

    final success = await provider.confirmHandover(
      item: item,
      ktmVerified: _ktmVerified,
      notes: _notesController.text,
    );

    if (!mounted) {
      return;
    }

    if (provider.actionMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.actionMessage!)),
      );
      provider.clearActionMessage();
    }

    if (success) {
      setState(() {
        _ktmVerified = false;
        _selectedClaimId = null;
        _notesController.clear();
        _searchController.clear();
      });
      provider.setSearchQuery('');
    }
  }

  void _openHistoryDetailDialog(HandoverHistoryItem item) {
    final handover = item.handover;
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          title: Text(item.itemTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _DetailRow(label: 'Penerima', value: handover.receiverName),
              const SizedBox(height: 8),
              _DetailRow(label: 'NIM', value: handover.receiverNim),
              const SizedBox(height: 8),
              _DetailRow(
                label: 'Waktu serah terima',
                value:
                    '${_formatFullDate(handover.handedOverAt)}, '
                    '${_formatWitaTime(handover.handedOverAt)}',
              ),
              const SizedBox(height: 8),
              _DetailRow(label: 'Petugas pos', value: item.adminName),
              if (handover.notes != null &&
                  handover.notes!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                _DetailRow(label: 'Catatan', value: handover.notes!),
              ],
            ],
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HandoverProvider>();

    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          OrbitStaffHeader(
            title: 'Serah terima',
            onProfileTap: _openAdminProfileSheet,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: OrbitTabs(
              firstLabel: 'Pengambilan',
              secondLabel: 'Riwayat',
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
                  'Mode Pratinjau UI Admin (Offline) — coba cari CL-8F3A21, centang KTM, lalu konfirmasi.',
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

  Widget _buildBody(HandoverProvider provider) {
    if (provider.isLoading) {
      return const LoadingView(message: 'Memuat data serah terima...');
    }

    if (provider.errorMessage != null) {
      return ErrorRetryView(
        message: provider.errorMessage!,
        onRetry: provider.loadData,
      );
    }

    return RefreshIndicator(
      onRefresh: provider.loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
        children: provider.selectedTabIndex == 0
            ? _buildPickupTab(provider)
            : _buildHistoryTab(provider),
      ),
    );
  }

  List<Widget> _buildPickupTab(HandoverProvider provider) {
    final filtered = provider.filteredPickups;
    ApprovedPickupItem? activeItem;

    if (filtered.isNotEmpty) {
      activeItem = filtered.firstWhere(
        (item) => item.claim.id == _selectedClaimId,
        orElse: () => filtered.first,
      );
    }

    return <Widget>[
      TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: provider.setSearchQuery,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppTheme.ink,
        ),
        decoration: InputDecoration(
          hintText: 'Cari kode pengambilan (mis. CL-8F3A21)',
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppTheme.primary,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    _searchController.clear();
                    provider.setSearchQuery('');
                  },
                  icon: const Icon(Icons.close_rounded, color: AppTheme.muted),
                )
              : null,
        ),
      ),
      const SizedBox(height: 16),
      if (provider.approvedPickups.isEmpty)
        const EmptyStateView(
          icon: Icons.how_to_reg_outlined,
          title: 'Belum ada barang menunggu diambil',
          description:
              'Klaim yang sudah disetujui di Layar 14 akan muncul di sini dengan kode pengambilan.',
        )
      else if (filtered.isEmpty)
        const EmptyStateView(
          icon: Icons.search_off_rounded,
          title: 'Kode tidak ditemukan',
          description:
              'Periksa kembali kode pengambilan, nama penerima, atau NIM mahasiswa.',
        )
      else ...<Widget>[
        if (filtered.length > 1) ...<Widget>[
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final item = filtered[index];
                final isSelected = item.claim.id == activeItem?.claim.id;
                return ChoiceChip(
                  label: Text(item.pickupCode),
                  selected: isSelected,
                  selectedColor: AppTheme.selected,
                  onSelected: (_) {
                    setState(() {
                      _selectedClaimId = item.claim.id;
                      _ktmVerified = false;
                    });
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (activeItem != null) ...<Widget>[
          _buildSelectedPickupCard(activeItem),
          const SizedBox(height: 18),
          OrbitField(
            label: 'Catatan (opsional)',
            controller: _notesController,
            hintText: 'Tambahkan catatan',
            enabled: !provider.isSubmitting,
          ),
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: provider.isSubmitting
                ? null
                : () {
                    setState(() {
                      _ktmVerified = !_ktmVerified;
                    });
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _ktmVerified,
                      activeColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      onChanged: provider.isSubmitting
                          ? null
                          : (checked) {
                              setState(() {
                                _ktmVerified = checked ?? false;
                              });
                            },
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Identitas sesuai KTM',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          OrbitButton(
            label: 'Konfirmasi serah terima',
            isLoading: provider.isSubmitting,
            onPressed: () => _handleConfirm(activeItem!),
          ),
        ],
      ],
    ];
  }

  Widget _buildSelectedPickupCard(ApprovedPickupItem item) {
    final claimDate = item.claim.updatedAt ?? item.claim.createdAt ?? DateTime.now();

    return Container(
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
            children: <Widget>[
              _buildThumbnail(
                photoUrl: item.itemPhotoUrl,
                category: item.itemCategory,
                size: 62,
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
                      '${item.itemAreaName}  ·  ${_formatShortDate(claimDate)}',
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
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: AppTheme.line),
          ),
          _KeyValueRow(label: 'Kode referensi', value: item.pickupCode, highlight: true),
          const SizedBox(height: 10),
          _KeyValueRow(label: 'Penerima', value: item.receiverName),
          const SizedBox(height: 10),
          _KeyValueRow(label: 'NIM', value: item.receiverNim),
        ],
      ),
    );
  }

  List<Widget> _buildHistoryTab(HandoverProvider provider) {
    if (provider.history.isEmpty) {
      return <Widget>[
        const EmptyStateView(
          icon: Icons.history_rounded,
          title: 'Belum ada riwayat serah terima',
          description:
              'Setiap barang yang selesai diserahkan akan tercatat otomatis beserta waktu dan petugas.',
        ),
      ];
    }

    final grouped = <String, List<HandoverHistoryItem>>{};
    for (final item in provider.history) {
      final dateKey = _formatFullDate(item.handover.handedOverAt);
      grouped.putIfAbsent(dateKey, () => <HandoverHistoryItem>[]).add(item);
    }

    final widgets = <Widget>[];
    for (final entry in grouped.entries) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12, top: 4),
          child: Text(
            entry.key,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ),
      );
      for (final item in entry.value) {
        widgets.add(_buildHistoryCard(item));
      }
    }

    return widgets;
  }

  Widget _buildHistoryCard(HandoverHistoryItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _openHistoryDetailDialog(item),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _buildThumbnail(
                  photoUrl: item.itemPhotoUrl,
                  category: item.itemCategory,
                  size: 60,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.itemTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.handover.receiverName}  ·  '
                        '${_formatWitaTime(item.handover.handedOverAt)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.selected,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Sudah diambil',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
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

  Widget _buildThumbnail({
    required String? photoUrl,
    required String category,
    required double size,
  }) {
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
                  color: AppTheme.selected,
                  child: Icon(
                    _categoryIcon(category),
                    color: AppTheme.primary,
                    size: size * 0.45,
                  ),
                ),
              )
            : Container(
                color: AppTheme.selected,
                child: Icon(
                  _categoryIcon(category),
                  color: AppTheme.primary,
                  size: size * 0.45,
                ),
              ),
      ),
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.muted,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: highlight ? AppTheme.primary : AppTheme.ink,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.ink,
          ),
        ),
      ],
    );
  }
}
