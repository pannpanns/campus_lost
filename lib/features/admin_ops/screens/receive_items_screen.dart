import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_staff_header.dart';
import '../../../core/widgets/orbit_tabs.dart';
import '../providers/receive_items_provider.dart';
import '../repositories/receive_items_repository.dart';

/// Layar 13 · Penerimaan & Moderasi Barang Admin
/// (mengikuti referensi visual `docs/orbit02/screens/13.png`, `19.png`, dan `26.png`).
class ReceiveItemsScreen extends StatefulWidget {
  const ReceiveItemsScreen({
    super.key,
    required this.adminProfile,
    this.onLogout,
    this.isPreviewMode = false,
  });

  final UserProfile adminProfile;
  final VoidCallback? onLogout;
  final bool isPreviewMode;

  @override
  State<ReceiveItemsScreen> createState() => _ReceiveItemsScreenState();
}

class _ReceiveItemsScreenState extends State<ReceiveItemsScreen> {
  final GlobalKey<FormState> _moderationFormKey = GlobalKey<FormState>();
  final TextEditingController _publicDescController = TextEditingController();
  String? _syncedReportId;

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
        context.read<ReceiveItemsProvider>().loadQueue();
      }
    });
  }

  @override
  void dispose() {
    _publicDescController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  void _syncDescriptionController(FoundModerationItem? item) {
    if (item == null) {
      _syncedReportId = null;
      return;
    }
    if (_syncedReportId != item.report.id) {
      _syncedReportId = item.report.id;
      _publicDescController.text = item.report.publicDescription;
    }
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
      builder: (BuildContext sheetContext) {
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

  Future<void> _showReplacementPhotoSheet() async {
    final provider = context.read<ReceiveItemsProvider>();
    if (provider.isSubmitting || provider.isPickingPhoto) {
      return;
    }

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
                  'Pilih foto aman untuk katalog',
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
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    provider.pickReplacementPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppTheme.primary,
                  ),
                  title: const Text('Pilih dari Galeri'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    provider.pickReplacementPhoto(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleMarkReceived(FoundModerationItem item) async {
    final provider = context.read<ReceiveItemsProvider>();
    final ok = await provider.markAsReceived(item);
    if (!mounted) {
      return;
    }
    _showActionSnackBar(provider);
    if (ok) {
      _syncedReportId = null;
    }
  }

  Future<void> _handlePublish(FoundModerationItem item) async {
    FocusScope.of(context).unfocus();
    final isValid = _moderationFormKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final provider = context.read<ReceiveItemsProvider>();
    final ok = await provider.publishItem(
      item: item,
      publicDescription: _publicDescController.text,
    );
    if (!mounted) {
      return;
    }
    _showActionSnackBar(provider);
    if (ok) {
      _syncedReportId = null;
    }
  }

  Future<void> _openRejectScreen(FoundModerationItem item) async {
    final provider = context.read<ReceiveItemsProvider>();
    final rejected = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ChangeNotifierProvider<ReceiveItemsProvider>.value(
          value: provider,
          child: _RejectFoundItemScreen(
            item: item,
            formattedDate: _formatDate(item.report.eventDate),
            categoryIcon: _categoryIcon(item.report.category),
          ),
        ),
      ),
    );
    if (rejected == true && mounted) {
      _showActionSnackBar(provider);
      _syncedReportId = null;
    }
  }

  void _showActionSnackBar(ReceiveItemsProvider provider) {
    final msg = provider.actionMessage;
    if (msg != null && msg.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      provider.clearActionMessage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReceiveItemsProvider>();
    final selected = provider.selectedItem;
    if (provider.selectedTabIndex == 1) {
      _syncDescriptionController(selected);
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: provider.loadQueue,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 112),
            children: <Widget>[
              OrbitStaffHeader(
                title: 'Penerimaan barang',
                onProfileTap: _openAdminProfileSheet,
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: OrbitTabs(
                  firstLabel: 'Menunggu (${provider.pendingItems.length})',
                  secondLabel: 'Diterima (${provider.receivedItems.length})',
                  selectedIndex: provider.selectedTabIndex,
                  onChanged: (index) {
                    _syncedReportId = null;
                    provider.setTab(index);
                  },
                ),
              ),
              const SizedBox(height: 16),
              _buildBody(provider, selected),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    ReceiveItemsProvider provider,
    FoundModerationItem? selected,
  ) {
    if (provider.isLoading) {
      return const Padding(
        padding: EdgeInsets.only(top: 48),
        child: LoadingView(message: 'Memuat antrean penerimaan...'),
      );
    }

    if (provider.errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 32),
        child: ErrorRetryView(
          message: provider.errorMessage!,
          onRetry: provider.loadQueue,
        ),
      );
    }

    final items = provider.currentTabItems;
    if (items.isEmpty || selected == null) {
      final isWaitingTab = provider.selectedTabIndex == 0;
      return Padding(
        padding: const EdgeInsets.only(top: 32),
        child: EmptyStateView(
          icon: isWaitingTab
              ? Icons.inbox_outlined
              : Icons.fact_check_outlined,
          title: isWaitingTab
              ? 'Belum Ada Barang Menunggu Pos'
              : 'Belum Ada Barang Siap Terbit',
          description: isWaitingTab
              ? 'Laporan temuan baru dari mahasiswa yang menunggu penyerahan fisik ke pos akan muncul di sini.'
              : 'Catat penerimaan barang fisik di tab Menunggu terlebih dahulu sebelum memoderasi dan menerbitkannya.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (items.length > 1) ...<Widget>[
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final candidate = items[index];
                  final isSelected = candidate.report.id == selected.report.id;
                  return ChoiceChip(
                    label: Text(candidate.report.title),
                    selected: isSelected,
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
                    onSelected: (_) {
                      _syncedReportId = null;
                      provider.selectItem(candidate.report.id);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (provider.selectedTabIndex == 0)
            _buildPendingReceiveView(provider, selected)
          else
            _buildModerationPublishView(provider, selected),
        ],
      ),
    );
  }

  /// Tab 0 · Menunggu (`docs/orbit02/screens/19.png`).
  Widget _buildPendingReceiveView(
    ReceiveItemsProvider provider,
    FoundModerationItem item,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _buildItemSummaryCard(
          item: item,
          showPhoto: true,
          replacementLocalPath: null,
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.person_outline_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${item.finderName}  ·  ${item.finderNim}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.location_on_outlined,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.report.areaName,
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
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3CD),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Periksa barang fisik',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.warningText,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Cocokkan barang dengan laporan sebelum memilih foto untuk katalog.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.ink,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        OrbitButton(
          label: 'Terima barang',
          isLoading: provider.isSubmitting,
          onPressed: () => _handleMarkReceived(item),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed:
                provider.isSubmitting ? null : () => _openRejectScreen(item),
            child: const Text(
              'Tolak laporan',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.danger,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Tab 1 · Diterima & Moderasi sebelum Terbit (`docs/orbit02/screens/13.png`).
  Widget _buildModerationPublishView(
    ReceiveItemsProvider provider,
    FoundModerationItem item,
  ) {
    return Form(
      key: _moderationFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildItemSummaryCard(
            item: item,
            showPhoto: provider.showPhotoInCatalog,
            replacementLocalPath: provider.replacementLocalPhotoPath,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.selected,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Row(
                  children: <Widget>[
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: AppTheme.primary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Ciri rahasia',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.secretClue,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.ink,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Deskripsi publik',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _publicDescController,
            minLines: 2,
            maxLines: 4,
            enabled: !provider.isSubmitting,
            validator: (value) {
              final clean = (value ?? '').trim();
              if (clean.isEmpty) {
                return 'Deskripsi publik tidak boleh kosong.';
              }
              if (clean.length < 5) {
                return 'Deskripsi publik minimal 5 karakter.';
              }
              return null;
            },
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
            decoration: const InputDecoration(
              hintText: 'Sunting deskripsi aman untuk katalog publik',
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Tampilkan foto di katalog',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              Switch(
                value: provider.showPhotoInCatalog,
                activeTrackColor: AppTheme.primary,
                onChanged: provider.isSubmitting
                    ? null
                    : provider.setShowPhotoInCatalog,
              ),
            ],
          ),
          Wrap(
            spacing: 12,
            children: <Widget>[
              TextButton(
                onPressed: provider.isSubmitting
                    ? null
                    : _showReplacementPhotoSheet,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 40),
                ),
                child: Text(
                  provider.replacementLocalPhotoPath != null
                      ? 'Ganti foto pengganti'
                      : 'Ganti foto',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primary,
                  ),
                ),
              ),
              if (provider.replacementLocalPhotoPath != null)
                TextButton(
                  onPressed: provider.isSubmitting
                      ? null
                      : provider.clearReplacementPhoto,
                  child: const Text(
                    'Pakai foto asli',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.muted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          OrbitButton(
            label: 'Terbitkan',
            isLoading: provider.isSubmitting,
            onPressed: () => _handlePublish(item),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: TextButton(
              onPressed:
                  provider.isSubmitting ? null : () => _openRejectScreen(item),
              child: const Text(
                'Tolak laporan',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.danger,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemSummaryCard({
    required FoundModerationItem item,
    required bool showPhoto,
    required String? replacementLocalPath,
  }) {
    final report = item.report;
    Widget photoWidget;

    if (!showPhoto) {
      photoWidget = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            _categoryIcon(report.category),
            color: AppTheme.primary,
            size: 26,
          ),
          const SizedBox(height: 2),
          const Text(
            'Disembunyikan',
            style: TextStyle(fontSize: 9, color: AppTheme.muted),
          ),
        ],
      );
    } else if (replacementLocalPath != null &&
        File(replacementLocalPath).existsSync()) {
      photoWidget = Image.file(
        File(replacementLocalPath),
        fit: BoxFit.cover,
      );
    } else if (item.originalPhotoSignedUrl != null &&
        item.originalPhotoSignedUrl!.trim().isNotEmpty) {
      photoWidget = Image.network(
        item.originalPhotoSignedUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          _categoryIcon(report.category),
          color: AppTheme.primary,
          size: 28,
        ),
      );
    } else {
      photoWidget = Icon(
        _categoryIcon(report.category),
        color: AppTheme.primary,
        size: 28,
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 68,
                height: 68,
                color: AppTheme.selected,
                child: photoWidget,
              ),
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
                  const SizedBox(height: 6),
                  Text(
                    '${report.areaName}  ·  ${_formatDate(report.eventDate)}',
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
    );
  }
}

/// Layar 26 · Alasan Penolakan (`docs/orbit02/screens/26.png`).
class _RejectFoundItemScreen extends StatefulWidget {
  const _RejectFoundItemScreen({
    required this.item,
    required this.formattedDate,
    required this.categoryIcon,
  });

  final FoundModerationItem item;
  final String formattedDate;
  final IconData categoryIcon;

  @override
  State<_RejectFoundItemScreen> createState() => _RejectFoundItemScreenState();
}

class _RejectFoundItemScreenState extends State<_RejectFoundItemScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submitReject() async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final provider = context.read<ReceiveItemsProvider>();
    final ok = await provider.rejectItem(
      item: widget.item,
      reason: _reasonController.text,
    );
    if (ok && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReceiveItemsProvider>();
    final report = widget.item.report;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 40).clamp(0, double.infinity),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Column(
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
                                    onPressed: provider.isSubmitting
                                        ? null
                                        : () => Navigator.of(context).pop(false),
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
                                  'Alasan penolakan',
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
                                      color: AppTheme.selected,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      widget.categoryIcon,
                                      color: AppTheme.primary,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                          '${report.areaName}  ·  ${widget.formattedDate}',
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
                            enabled: !provider.isSubmitting,
                            validator: (value) {
                              final clean = (value ?? '').trim();
                              if (clean.isEmpty) {
                                return 'Alasan penolakan wajib diisi.';
                              }
                              if (clean.length < 3) {
                                return 'Alasan penolakan minimal 3 karakter.';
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
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Alasan ini akan terlihat di Aktivitas saya.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const SizedBox(height: 24),
                          OrbitButton(
                            label: 'Konfirmasi penolakan',
                            backgroundColor: AppTheme.danger,
                            isLoading: provider.isSubmitting,
                            onPressed: _submitReject,
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 48,
                            child: TextButton(
                              onPressed: provider.isSubmitting
                                  ? null
                                  : () => Navigator.of(context).pop(false),
                              child: const Text(
                                'Batal',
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
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
