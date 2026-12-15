import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/campus_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/orbit_button.dart';
import '../../../core/widgets/orbit_field.dart';
import '../providers/auth_provider.dart';

/// Layar 02 · Buat akun (Daftar Mahasiswa) mengikuti `docs/orbit02/screens/02.png`.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nimController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  late String _selectedFaculty;
  late String _selectedProgram;
  bool _obscurePassword = true;

  static final RegExp _nimRegex = RegExp(r'^[0-9]{6,20}$');
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _selectedFaculty = CampusConstants.facultyPrograms.keys.first;
    _selectedProgram = CampusConstants.facultyPrograms[_selectedFaculty]!.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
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
    final success = await authProvider.registerStudent(
      fullName: _nameController.text,
      nim: _nimController.text,
      facultyMajor: '$_selectedFaculty - $_selectedProgram',
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (success && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  void _onFacultyChanged(String? newFaculty) {
    if (newFaculty == null || newFaculty == _selectedFaculty) {
      return;
    }
    final programs = CampusConstants.facultyPrograms[newFaculty]!;
    setState(() {
      _selectedFaculty = newFaculty;
      _selectedProgram = programs.first;
    });
  }

  String? _validateName(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Nama lengkap tidak boleh kosong.';
    }
    if (trimmed.length < 3) {
      return 'Nama lengkap minimal 3 karakter.';
    }
    return null;
  }

  String? _validateNim(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'NIM tidak boleh kosong.';
    }
    if (!_nimRegex.hasMatch(trimmed)) {
      return 'NIM harus berupa angka 6–20 digit.';
    }
    return null;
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
    if (trimmed.length < 6) {
      return 'Kata sandi minimal 6 karakter.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final faculties = CampusConstants.facultyPrograms.keys.toList();
    final programs = CampusConstants.facultyPrograms[_selectedFaculty]!;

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
                          onPressed: authProvider.isLoading
                              ? null
                              : () {
                                  context.read<AuthProvider>().clearError();
                                  Navigator.of(context).pop();
                                },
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
                        'Buat akun',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Lengkapi identitas sesuai KTM kamu.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 22),
                OrbitField(
                  label: 'Nama lengkap',
                  controller: _nameController,
                  hintText: 'Ayu Lestari',
                  textInputAction: TextInputAction.next,
                  enabled: !authProvider.isLoading,
                  validator: _validateName,
                  onChanged: (_) => authProvider.clearError(),
                ),
                const SizedBox(height: 16),
                OrbitField(
                  label: 'NIM',
                  controller: _nimController,
                  hintText: '2415051001',
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  enabled: !authProvider.isLoading,
                  errorText: authProvider.nimError,
                  validator: _validateNim,
                  onChanged: (_) => authProvider.clearNimError(),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Fakultas',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedFaculty,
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
                  items: faculties
                      .map(
                        (faculty) => DropdownMenuItem<String>(
                          value: faculty,
                          child: Text(
                            faculty,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: authProvider.isLoading ? null : _onFacultyChanged,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Program studi',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: ValueKey<String>(_selectedFaculty),
                  initialValue: _selectedProgram,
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
                  items: programs
                      .map(
                        (program) => DropdownMenuItem<String>(
                          value: program,
                          child: Text(
                            program,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: authProvider.isLoading
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() {
                              _selectedProgram = value;
                            });
                          }
                        },
                ),
                const SizedBox(height: 16),
                OrbitField(
                  label: 'Email',
                  controller: _emailController,
                  hintText: 'ayu@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  enabled: !authProvider.isLoading,
                  errorText: authProvider.emailError,
                  validator: _validateEmail,
                  onChanged: (_) => authProvider.clearEmailError(),
                  suffixIcon: const Icon(
                    Icons.mail_outline_rounded,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 16),
                OrbitField(
                  label: 'Kata sandi',
                  controller: _passwordController,
                  hintText: 'Minimal 6 karakter',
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
                const SizedBox(height: 28),
                OrbitButton(
                  label: 'Daftar',
                  isLoading: authProvider.isLoading,
                  onPressed: _handleSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
