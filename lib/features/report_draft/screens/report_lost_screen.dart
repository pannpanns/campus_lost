import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/models/local_draft_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_field.dart';
import '../../auth_activity/providers/auth_provider.dart';
import '../providers/report_provider.dart';

/// Layar 04 · Lapor Kehilangan (mengikuti referensi visual `docs/orbit02/screens/04.png`).
class ReportLostScreen extends StatefulWidget {
  const ReportLostScreen({
    super.key,
    this.userId,
    this.initialDraft,
    this.onSuccess,
    this.onBack,
  });

  /// ID akun mahasiswa aktif. Jika null, dibaca otomatis dari `AuthProvider`.
  final String? userId;

  /// Opsional untuk membuka kembali draf kehilangan dari Layar 06.
  final LocalDraftModel? initialDraft;

  /// Callback opsional saat laporan terkirim atau draf tersimpan.
  final VoidCallback? onSuccess;

  /// Callback opsional tombol kembali.
  final VoidCallback? onBack;

  @override
  State<ReportLostScreen> createState() => _ReportLostScreenState();
}

class _ReportLostScreenState extends State<ReportLostScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();

  late String _selectedCategory;
  late String _selectedArea;
  late DateTime _selectedDate;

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
    final draft = widget.initialDraft;
    _titleController.text = draft?.title ?? '';
    _descriptionController.text = draft?.publicDescription ?? '';
    _selectedCategory = _resolveInitialOption(
      draft?.category,
      CampusConstants.itemCategories,
    );
    _selectedArea = _resolveInitialOption(
      draft?.areaName,
      CampusConstants.campusAreas,
    );
    _selectedDate = draft?.eventDate ?? DateTime.now();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ReportProvider>().startNewSession(initialDraft: draft);
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _resolveInitialOption(String? candidate, List<String> options) {
    if (candidate != null && options.contains(candidate)) {
      return candidate;
    }
    return options.first;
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

  String _formatDate(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  String? _validateTitle(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Nama barang tidak boleh kosong.';
    }
    if (trimmed.length < 3) {
      return 'Nama barang minimal 3 karakter.';
    }
    return null;
  }

  String? _validateDescription(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Deskripsi tidak boleh kosong.';
    }
    if (trimmed.length < 5) {
      return 'Deskripsi minimal 5 karakter.';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(now) ? now : _selectedDate,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _showPhotoSourceSheet() async {
    final provider = context.read<ReportProvider>();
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
                  'Pilih sumber foto',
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    provider.pickPhoto(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppTheme.primary,
                  ),
                  title: const Text('Pilih dari Galeri'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    provider.pickPhoto(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleSubmit(String userId) async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final provider = context.read<ReportProvider>();
    final ok = await provider.submitLostReport(
      userId: userId,
      category: _selectedCategory,
      title: _titleController.text,
      publicDescription: _descriptionController.text,
      areaName: _selectedArea,
      eventDate: _selectedDate,
    );

    if (!mounted) {
      return;
    }

    if (ok) {
      widget.onSuccess?.call();
      return;
    }

    // Jika gagal koneksi, otomatis tawarkan simpan ke draf SQLite agar input tidak hilang.
    if (provider.shouldOfferDraftSave) {
      await _showOfflineDraftOfferDialog(userId);
    }
  }

  Future<void> _handleSaveDraft(String userId) async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final provider = context.read<ReportProvider>();
    final ok = await provider.saveLostDraft(
      userId: userId,
      category: _selectedCategory,
      title: _titleController.text,
      publicDescription: _descriptionController.text,
      areaName: _selectedArea,
      eventDate: _selectedDate,
    );

    if (ok && mounted) {
      widget.onSuccess?.call();
    }
  }

  Future<void> _showOfflineDraftOfferDialog(String userId) async {
    final provider = context.read<ReportProvider>();
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Koneksi Gagal',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          content: Text(
            provider.errorMessage ??
                'Laporan belum dapat dikirim ke server. Simpan ke draf lokal SQLite agar bisa dikirim ulang saat online?',
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.muted,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Nanti saja'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _handleSaveDraft(userId);
              },
              child: const Text('Simpan ke Draf'),
            ),
          ],
        );
      },
    );
  }

  void _resetForNewReport() {
    _titleController.clear();
    _descriptionController.clear();
    setState(() {
      _selectedCategory = CampusConstants.itemCategories.first;
      _selectedArea = CampusConstants.campusAreas.first;
      _selectedDate = DateTime.now();
    });
    context.read<ReportProvider>().startNewSession();
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final userId = _resolveUserId(context);

    if (userId == null || userId.isEmpty) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: EmptyStateView(
            icon: Icons.person_off_outlined,
            title: 'Sesi Akun Tidak Tersedia',
            description:
                'Masuk terlebih dahulu untuk membuat laporan kehilangan barang.',
            actionLabel: 'Kembali',
            onAction: _handleBack,
          ),
        ),
      );
    }

    if (provider.submittedReport != null || provider.savedDraft != null) {
      return _buildSuccessView(provider);
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildHeader(provider.isSubmitting),
                const SizedBox(height: 18),
                _buildPhotoBox(provider),
                const SizedBox(height: 18),
                OrbitField(
                  label: 'Nama barang',
                  controller: _titleController,
                  hintText: 'Contoh: Kunci motor',
                  textInputAction: TextInputAction.next,
                  enabled: !provider.isSubmitting,
                  validator: _validateTitle,
                  onChanged: (_) => provider.clearError(),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      flex: 4,
                      child: _buildCategoryDropdown(provider.isSubmitting),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: _buildDatePickerField(provider.isSubmitting),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildAreaAndGpsSection(provider),
                const SizedBox(height: 16),
                _buildDescriptionField(provider),
                if (provider.errorMessage != null) ...<Widget>[
                  const SizedBox(height: 16),
                  _buildErrorBanner(provider, userId),
                ],
                const SizedBox(height: 24),
                OrbitButton(
                  label: 'Kirim laporan',
                  isLoading: provider.isSubmitting,
                  onPressed: () => _handleSubmit(userId),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: TextButton(
                    onPressed: provider.isSubmitting
                        ? null
                        : () => _handleSaveDraft(userId),
                    child: const Text(
                      'Simpan draf',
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
      ),
    );
  }

  Widget _buildHeader(bool disabled) {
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
              onPressed: disabled ? null : _handleBack,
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
            'Lapor kehilangan',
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

  Widget _buildPhotoBox(ReportProvider provider) {
    final photoPath = provider.localPhotoPath;
    final hasValidFile = photoPath != null && File(photoPath).existsSync();

    if (hasValidFile) {
      return Container(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 164,
              width: double.infinity,
              child: Image.file(
                File(photoPath),
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextButton.icon(
                      onPressed:
                          provider.isSubmitting ? null : _showPhotoSourceSheet,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Ganti foto'),
                    ),
                  ),
                  TextButton.icon(
                    onPressed:
                        provider.isSubmitting ? null : provider.removePhoto,
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.danger,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Hapus'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: AppTheme.selected,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: provider.isSubmitting ? null : _showPhotoSourceSheet,
        child: Container(
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTheme.surface,
                  shape: BoxShape.circle,
                ),
                child: provider.isPickingPhoto
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    : const Icon(
                        Icons.photo_camera_outlined,
                        color: AppTheme.primary,
                        size: 22,
                      ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Tambah foto (opsional)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryDropdown(bool disabled) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Kategori',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedCategory,
          isExpanded: true,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppTheme.muted,
          ),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppTheme.ink,
          ),
          items: CampusConstants.itemCategories
              .map(
                (category) => DropdownMenuItem<String>(
                  value: category,
                  child: Text(
                    category,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: disabled
              ? null
              : (value) {
                  if (value != null) {
                    setState(() {
                      _selectedCategory = value;
                    });
                  }
                },
        ),
      ],
    );
  }

  Widget _buildDatePickerField(bool disabled) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Tanggal hilang',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: disabled ? null : _pickDate,
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.line),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _formatDate(_selectedDate),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: AppTheme.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAreaAndGpsSection(ReportProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Terakhir terlihat',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
            ),
            TextButton(
              onPressed: provider.isSubmitting || provider.isFetchingLocation
                  ? null
                  : provider.fetchCurrentLocation,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: const Size(48, 36),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: provider.isFetchingLocation
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'Gunakan GPS',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _selectedArea,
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
          items: CampusConstants.campusAreas
              .map(
                (area) => DropdownMenuItem<String>(
                  value: area,
                  child: Text(
                    area,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              )
              .toList(),
          onChanged: provider.isSubmitting
              ? null
              : (value) {
                  if (value != null) {
                    setState(() {
                      _selectedArea = value;
                    });
                  }
                },
        ),
        if (provider.locationNotice != null) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: provider.hasCoordinates
                  ? AppTheme.selected
                  : const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  provider.hasCoordinates
                      ? Icons.my_location_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: provider.hasCoordinates
                      ? AppTheme.primary
                      : AppTheme.warningText,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    provider.locationNotice!,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: provider.hasCoordinates
                          ? AppTheme.ink
                          : AppTheme.warningText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDescriptionField(ReportProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          'Deskripsi',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.muted,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _descriptionController,
          minLines: 4,
          maxLines: 6,
          enabled: !provider.isSubmitting,
          validator: _validateDescription,
          onChanged: (_) => provider.clearError(),
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: AppTheme.ink,
          ),
          decoration: const InputDecoration(
            hintText: 'Contoh: Kunci hitam dengan tali kain oranye.',
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(ReportProvider provider, String userId) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.danger.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.error_outline_rounded,
                color: AppTheme.danger,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  provider.errorMessage!,
                  style: const TextStyle(
                    color: AppTheme.danger,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed:
                    provider.isSubmitting ? null : () => _handleSubmit(userId),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Coba Lagi'),
              ),
              if (provider.shouldOfferDraftSave)
                FilledButton.icon(
                  onPressed: provider.isSubmitting
                      ? null
                      : () => _handleSaveDraft(userId),
                  icon: const Icon(Icons.save_outlined, size: 16),
                  label: const Text('Simpan ke Draf'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessView(ReportProvider provider) {
    final isDraft = provider.savedDraft != null;
    final title = isDraft
        ? provider.savedDraft!.title
        : provider.submittedReport!.title;
    final area = isDraft
        ? provider.savedDraft!.areaName
        : provider.submittedReport!.areaName;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: AppTheme.selected,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isDraft
                            ? Icons.save_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 34,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isDraft
                          ? 'Draf Kehilangan Tersimpan'
                          : 'Laporan Kehilangan Terkirim',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isDraft
                          ? '“$title” ($area) disimpan di perangkat dan dapat dikirim ulang lewat Draf Lokal.'
                          : '“$title” ($area) tercatat sebagai masih dicari. Pantau kandidat di menu Aktivitas Saya.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 22),
                    OrbitButton(
                      label: 'Kembali',
                      onPressed: _handleBack,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: TextButton(
                        onPressed: _resetForNewReport,
                        child: const Text('Buat laporan lain'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
