import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/config/app_env.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_field.dart';
import '../../admin_ops/providers/handover_provider.dart';
import '../../admin_ops/repositories/handover_repository.dart';
import '../providers/activity_provider.dart';
import '../providers/auth_provider.dart';
import '../repositories/activity_repository.dart';
import 'register_screen.dart';

/// Layar 01 · Masuk (mengikuti referensi visual `docs/orbit02/screens/01.png`).
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.onNavigateToRegister,
  });

  final VoidCallback? onNavigateToRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) {
      return;
    }

    final authProvider = context.read<AuthProvider>();
    await authProvider.login(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  void _handleRegisterTap() {
    context.read<AuthProvider>().clearError();
    if (widget.onNavigateToRegister != null) {
      widget.onNavigateToRegister!();
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RegisterScreen(),
      ),
    );
  }

  void _openOfflinePreview() {
    const previewProfile = UserProfile(
      id: 'preview-student',
      nim: '2415051069',
      fullName: 'Putu Evan Jagadish Satriana',
      facultyMajor: 'Teknik dan Kejuruan - Ilmu Komputer',
      role: 'student',
    );

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (previewContext) => ChangeNotifierProvider<ActivityProvider>(
          create: (_) =>
              ActivityProvider(repository: PreviewActivityRepository()),
          child: StudentRoleShell(
            profile: previewProfile,
            initialIndex: 2,
            isPreviewMode: true,
            onExitPreview: () => Navigator.of(previewContext).pop(),
          ),
        ),
      ),
    );
  }

  void _openAdminOfflinePreview() {
    const previewAdmin = UserProfile(
      id: 'preview-admin',
      nim: '0000000001',
      fullName: 'Petugas Pos Kampus',
      facultyMajor: 'Pos Keamanan',
      role: 'admin',
    );

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (previewContext) => ChangeNotifierProvider<HandoverProvider>(
          create: (_) =>
              HandoverProvider(repository: PreviewHandoverRepository()),
          child: AdminRoleShell(
            profile: previewAdmin,
            initialIndex: 2,
            isPreviewMode: true,
            onExitPreview: () => Navigator.of(previewContext).pop(),
          ),
        ),
      ),
    );
  }

  String? _validateEmail(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Email tidak boleh kosong.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Masukkan alamat email yang valid.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Kata sandi tidak boleh kosong.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Image.asset(
                    'assets/images/wordmark.png',
                    height: 36,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 20),
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: AspectRatio(
                    aspectRatio: 350 / 214,
                    child: Image.asset(
                      'assets/images/hero.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const Text(
                  'Selamat datang!',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Masuk dengan akun CampusLost kamu.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 24),
                OrbitField(
                  label: 'Email',
                  controller: _emailController,
                  hintText: 'ayu@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  enabled: !authProvider.isLoading,
                  validator: _validateEmail,
                  onChanged: (_) => authProvider.clearError(),
                  suffixIcon: const Icon(
                    Icons.mail_outline_rounded,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 16),
                OrbitField(
                  label: 'Kata sandi',
                  controller: _passwordController,
                  hintText: 'Masukkan kata sandi',
                  textInputAction: TextInputAction.done,
                  obscureText: _obscurePassword,
                  enabled: !authProvider.isLoading,
                  validator: _validatePassword,
                  onChanged: (_) => authProvider.clearError(),
                  onFieldSubmitted: (_) => _handleSubmit(),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Tampilkan kata sandi'
                        : 'Sembunyikan kata sandi',
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: AppTheme.muted,
                    ),
                  ),
                ),
                if (authProvider.errorMessage != null) ...<Widget>[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDECEC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppTheme.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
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
                            authProvider.errorMessage!,
                            style: const TextStyle(
                              color: AppTheme.danger,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                OrbitButton(
                  label: 'Masuk',
                  isLoading: authProvider.isLoading,
                  onPressed: _handleSubmit,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 48,
                  child: TextButton(
                    onPressed: authProvider.isLoading ? null : _handleRegisterTap,
                    child: const Text(
                      'Belum punya akun? Daftar',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ),
                if (!AppEnv.isConfigured) ...<Widget>[
                  SizedBox(
                    height: 44,
                    child: TextButton.icon(
                      onPressed: authProvider.isLoading
                          ? null
                          : _openOfflinePreview,
                      icon: const Icon(
                        Icons.visibility_outlined,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                      label: const Text(
                        'Pratinjau Layar 03 & Tentang Tim (Offline)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: TextButton.icon(
                      onPressed: authProvider.isLoading
                          ? null
                          : _openAdminOfflinePreview,
                      icon: const Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                      label: const Text(
                        'Pratinjau Layar 15 Serah Terima (Offline)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
