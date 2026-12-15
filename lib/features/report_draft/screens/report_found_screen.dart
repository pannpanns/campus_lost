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

/// Layar 05 · Lapor Temuan + Ciri Rahasia & Foto Privat
/// (mengikuti referensi visual `docs/orbit02/screens/05.png` & `20.png`).
class ReportFoundScreen extends StatefulWidget {
  const ReportFoundScreen({
    super.key,
    this.userId,
    this.initialDraft,
    this.onSuccess,
    this.onBack,
  });

  /// ID akun mahasiswa aktif. Jika null, dibaca otomatis dari `AuthProvider`.
  final String? userId;

  /// Opsional untuk membuka kembali draf temuan dari Layar 06.
  final LocalDraftModel? initialDraft;

  /// Callback opsional saat laporan terkirim atau draf tersimpan.
  final VoidCallback? onSuccess;

  /// Callback opsional tombol kembali.
  final VoidCallback? onBack;

  @override
  State<ReportFoundScreen> createState() => _ReportFoundScreenState();
}

class _ReportFoundScreenState extends State<ReportFoundScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _secretClueController = TextEditingController();

  late String _selectedCategory;
  late String _selectedArea;
  late DateTime _selectedDate;
  bool _showMissingPhotoError = false;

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
    _secretClueController.text = draft?.secretClue ?? '';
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
    _secretClueController.dispose();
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
      return 'Deskripsi publik tidak boleh kosong.';
    }
    if (trimmed.length < 5) {
      return 'Deskripsi publik minimal 5 karakter.';
    }
    return null;
  }

  String? _validateSecretClue(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Ciri rahasia wajib diisi untuk verifikasi pemilik.';
    }
    if (trimmed.length < 3) {
      return 'Ciri rahasia minimal 3 karakter.';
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
                  'Foto asli barang temuan',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Foto diunggah ke bucket privat dan hanya dapat dilihat oleh petugas pos.',
                  style: TextStyle(fontSize: 13, color: AppTheme.muted),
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
                    setState(() => _showMissingPhotoError = false);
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
                    setState(() => _showMissingPhotoError = false);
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
    final provider = context.read<ReportProvider>();
    final photoPath = provider.localPhotoPath;
    final hasPhoto = photoPath != null && File(photoPath).existsSync();
    setState(() {
      _showMissingPhotoError = !hasPhoto;
    });

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || !hasPhoto) {
      return;
    }

    final ok = await provider.submitFoundReport(
      userId: userId,
      category: _selectedCategory,
      title: _titleController.text,
      publicDescription: _descriptionController.text,
      secretClue: _secretClueController.text,
      areaName: _selectedArea,
      eventDate: _selectedDate,
    );

    if (ok && mounted) {
      widget.onSuccess?.call();
    }
  }

  Future<void> _handleSaveDraft(String userId) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _showMissingPhotoError = false;
    });

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final provider = context.read<ReportProvider>();
    final ok = await provider.saveFoundDraft(
      userId: userId,
      category: _selectedCategory,
      title: _titleController.text,
      publicDescription: _descriptionController.text,
      secretClue: _secretClueController.text,
      areaName: _selectedArea,
      eventDate: _selectedDate,
    );

    if (ok && mounted) {
      widget.onSuccess?.call();
    }
  }

  void _resetForNewReport() {
    _titleController.clear();
    _descriptionController.clear();
    _secretClueController.clear();
    setState(() {
      _selectedCategory = CampusConstants.itemCategories.first;
      _selectedArea = CampusConstants.campusAreas.first;
      _selectedDate = DateTime.now();
      _showMissingPhotoError = false;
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
                'Masuk terlebih dahulu untuk melaporkan barang temuan.',
            actionLabel: 'Kembali',
            onAction: _handleBack,
          ),
        ),
      );
    }

    if (provider.submittedReport != null) {
      return _buildSubmittedFoundView();
    }

    if (provider.savedDraft != null && !provider.wasAutoSavedOffline) {
      return _buildDraftSavedView(provider);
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
                _buildPrivatePhotoCard(provider),
                if (_showMissingPhotoError) ...<Widget>[
                  const SizedBox(height: 8),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Foto asli barang temuan wajib diambil atau dipilih.',
                      style: TextStyle(
                        color: AppTheme.danger,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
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
                _buildLocationSection(provider),
                const SizedBox(height: 16),
                _buildPublicDescriptionField(provider),
                const SizedBox(height: 16),
                _buildSecretClueCard(provider),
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
            'Lapor temuan',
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

  /// Kartu navy Orbit 02 (`05.png`): foto asli wajib & masuk bucket privat `private-evidence`.
  Widget _buildPrivatePhotoCard(ReportProvider provider) {
    final photoPath = provider.localPhotoPath;
    final hasValidFile = photoPath != null && File(photoPath).existsSync();

    return Material(
      color: AppTheme.navy,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: provider.isSubmitting ? null : _showPhotoSourceSheet,
        child: Container(
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: _showMissingPhotoError
                ? Border.all(color: AppTheme.danger, width: 1.5)
                : null,
          ),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 100,
                  height: 100,
                  color: AppTheme.selected,
                  child: provider.isPickingPhoto
                      ? const Center(
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : hasValidFile
                          ? Image.file(
                              File(photoPath),
                              fit: BoxFit.cover,
                            )
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  Icons.photo_camera_outlined,
                                  color: AppTheme.primary,
                                  size: 28,
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Wajib',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Text(
                      'Foto asli',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Hanya untuk petugas',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFFC3D2FF),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hasValidFile ? 'Ganti foto' : 'Ambil / pilih foto',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.gold,
                      ),
                    ),
                  ],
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
                  child: Text(category, overflow: TextOverflow.ellipsis),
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
          'Tanggal temuan',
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

  Widget _buildLocationSection(ReportProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                'Lokasi temuan',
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
                  child: Text(area, overflow: TextOverflow.ellipsis),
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

  Widget _buildPublicDescriptionField(ReportProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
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
          controller: _descriptionController,
          minLines: 2,
          maxLines: 4,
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

  /// Blok khusus Ciri Rahasia (`05.png`): terpisah dari deskripsi publik dan tidak pernah tampil di katalog.
  Widget _buildSecretClueCard(ReportProvider provider) {
    return Container(
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 4),
          const Text(
            'Hanya dilihat petugas untuk mencocokkan klaim pemilik asli.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.muted,
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _secretClueController,
            minLines: 2,
            maxLines: 3,
            enabled: !provider.isSubmitting,
            validator: _validateSecretClue,
            onChanged: (_) => provider.clearError(),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTheme.ink,
            ),
            decoration: const InputDecoration(
              hintText: 'Contoh: Ada inisial AL di balik tali.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(ReportProvider provider, String userId) {
    final isOfflineSaved = provider.wasAutoSavedOffline;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isOfflineSaved
            ? const Color(0xFFFEF3C7)
            : const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isOfflineSaved ? AppTheme.warningText : AppTheme.danger)
              .withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                isOfflineSaved
                    ? Icons.cloud_off_rounded
                    : Icons.error_outline_rounded,
                color: isOfflineSaved ? AppTheme.warningText : AppTheme.danger,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  provider.errorMessage!,
                  style: TextStyle(
                    color:
                        isOfflineSaved ? AppTheme.warningText : AppTheme.danger,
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
              if (isOfflineSaved)
                FilledButton(
                  onPressed: _handleBack,
                  child: const Text('Tutup (Tersimpan di Draf)'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Layar 20 · Temuan Terkirim (`docs/orbit02/screens/20.png`).
  Widget _buildSubmittedFoundView() {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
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
                      'Temuan terkirim',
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
              Container(
                height: 210,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Center(
                  child: Image.asset(
                    'assets/images/mascot.png',
                    height: 150,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Titipkan barang ke pos',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Petugas akan memeriksa barang sebelum menayangkannya di katalog.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppTheme.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: const <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.location_on_outlined,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              CampusConstants.pickupPostLocation,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.history_toggle_off_rounded,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              CampusConstants.pickupPostHours,
                              style: TextStyle(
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
              const SizedBox(height: 24),
              OrbitButton(
                label: 'Kembali ke katalog',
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
    );
  }

  Widget _buildDraftSavedView(ReportProvider provider) {
    final draft = provider.savedDraft!;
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
                      child: const Icon(
                        Icons.save_rounded,
                        size: 34,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Draf Temuan Tersimpan',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '“${draft.title}” (${draft.areaName}) beserta ciri rahasia disimpan di perangkat.',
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
