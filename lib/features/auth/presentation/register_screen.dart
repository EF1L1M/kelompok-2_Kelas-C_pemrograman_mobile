import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/app_components.dart';
import '../../settings/presentation/theme_toggle_button.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with FormValidatorMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedLegal = false;
  bool _showConsentError = false;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => context.push('/legal/terms');
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => context.push('/legal/privacy');
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submitRegister() {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!_acceptedLegal) {
      setState(() => _showConsentError = true);
      return;
    }
    if (formValid) {
      FocusScope.of(context).unfocus();
      AppHaptics.light();
      context.read<AuthCubit>().registerWithEmail(
            fullName: _nameController.text,
            email: _emailController.text,
            password: _passwordController.text,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        switch (state) {
          case AuthAuthenticated():
            context.go('/home');
          case AuthEmailUnverified():
            context.go('/verify-email');
          case AuthError(:final message):
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(message),
                backgroundColor: context.colors.statusRejected,
              ),
            );
          default:
            break;
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;

        return Scaffold(
          backgroundColor: c.canvas,
          appBar: ResponsiveLayout.isDesktop(context)
              ? null
              : AppBar(
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: isLoading ? null : () => context.go('/login'),
                  ),
                  title: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BagiTigaKanLogo(size: 26),
                      SizedBox(width: 8),
                      BagiTigaKanWordmark(fontSize: 17),
                    ],
                  ),
                  actions: const [
                    Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: ThemeQuickToggleButton(),
                    ),
                  ],
                ),
          body: DesktopAuthSplitShell(
            headline: 'Mulai catat patungan\nlebih rapi hari ini.',
            formChild: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Buat akun baru',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.6,
                                    color: c.ink,
                                  ),
                                ),
                              ),
                              if (ResponsiveLayout.isDesktop(context))
                                const ThemeQuickToggleButton(),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Buat grup patungan atau gabung dengan kode undangan temanmu.',
                            style: TextStyle(
                              fontSize: 14,
                              color: c.mutedInk,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            'Nama Lengkap',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            validator: validateFullName,
                            decoration: const InputDecoration(
                              hintText: 'Contoh: Budi Santoso',
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Alamat Email',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.email],
                            validator: validateEmail,
                            decoration: const InputDecoration(
                              hintText: 'nama@email.com',
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Kata Sandi',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.newPassword],
                            validator: validateStrongPassword,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Min. 8 karakter (A-Z, a-z, 0-9)',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: c.mutedInk,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildPasswordStrengthCard(
                            context,
                            evaluatePasswordStrength(_passwordController.text),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Konfirmasi Kata Sandi',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: c.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _confirmPasswordController,
                            obscureText: _obscureConfirmPassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submitRegister(),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Konfirmasi kata sandi wajib diisi';
                              }
                              if (value != _passwordController.text) {
                                return 'Konfirmasi kata sandi tidak cocok';
                              }
                              return null;
                            },
                            decoration: InputDecoration(
                              hintText: 'Ulangi kata sandi',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: c.mutedInk,
                                ),
                                onPressed: () => setState(
                                  () => _obscureConfirmPassword =
                                      !_obscureConfirmPassword,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: isLoading
                                ? null
                                : () => setState(() {
                                      _acceptedLegal = !_acceptedLegal;
                                      if (_acceptedLegal) {
                                        _showConsentError = false;
                                      }
                                    }),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: _acceptedLegal,
                                      onChanged: isLoading
                                          ? null
                                          : (val) => setState(() {
                                                _acceptedLegal = val ?? false;
                                                if (_acceptedLegal) {
                                                  _showConsentError = false;
                                                }
                                              }),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          height: 1.45,
                                          color: c.mutedInk,
                                        ),
                                        children: [
                                          const TextSpan(
                                            text:
                                                'Saya telah membaca dan menyetujui ',
                                          ),
                                          TextSpan(
                                            text: 'Syarat & Ketentuan',
                                            style: TextStyle(
                                              color: c.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            recognizer: _termsTap,
                                          ),
                                          const TextSpan(text: ' serta '),
                                          TextSpan(
                                            text: 'Kebijakan Privasi',
                                            style: TextStyle(
                                              color: c.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            recognizer: _privacyTap,
                                          ),
                                          const TextSpan(text: ' BagiTigaKan.'),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showConsentError) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Centang persetujuan Syarat & Ketentuan serta Kebijakan Privasi terlebih dulu.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: c.statusRejected,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: isLoading ? null : _submitRegister,
                            child: isLoading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Daftar & Kirim Verifikasi Email'),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tautan verifikasi akan dikirim ke email aktifmu sebelum akun dipakai.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.mutedInk,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              const Expanded(child: Divider()),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'atau',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: c.mutedInk,
                                  ),
                                ),
                              ),
                              const Expanded(child: Divider()),
                            ],
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton(
                            onPressed: isLoading
                                ? null
                                : () {
                                    AppHaptics.light();
                                    context
                                        .read<AuthCubit>()
                                        .signInWithGoogle();
                                  },
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: c.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    'G',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: c.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Text('Daftar dengan Google'),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Sudah punya akun? ',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: c.mutedInk,
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: isLoading
                                    ? null
                                    : () => context.go('/login'),
                                child: const Text('Masuk'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPasswordStrengthCard(
    BuildContext context,
    PasswordStrengthReport report,
  ) {
    final c = context.colors;
    final bool hasInput = _passwordController.text.isNotEmpty;
    final Color barColor = !hasInput
        ? c.border
        : switch (report.score) {
            <= 1 => c.statusRejected,
            2 => c.statusPending,
            3 => c.secondary,
            _ => c.primary,
          };

    return AppSurfaceCard(
      padding: const EdgeInsets.all(12),
      radius: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Kekuatan Sandi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.mutedInk,
                ),
              ),
              const Spacer(),
              Text(
                hasInput ? report.label : 'Belum diisi',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: hasInput ? barColor : c.mutedInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(4, (i) {
              final active = hasInput && i < report.score;
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: i < 3 ? 5 : 0),
                  decoration: BoxDecoration(
                    color: active ? barColor : c.surfaceSubtle,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _rulePill(context, 'Min. 8 karakter', report.hasMinLength),
              _rulePill(context, 'Huruf besar (A-Z)', report.hasUppercase),
              _rulePill(context, 'Huruf kecil (a-z)', report.hasLowercase),
              _rulePill(context, 'Angka (0-9)', report.hasDigit),
            ],
          ),
          if (hasInput && !report.isNotCommon) ...[
            const SizedBox(height: 8),
            Text(
              'Kata sandi terlalu umum. Gunakan kombinasi yang lebih unik.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.statusRejected,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _rulePill(BuildContext context, String label, bool passed) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          passed
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 14,
          color: passed ? c.primary : c.subtleInk,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: passed ? FontWeight.w600 : FontWeight.w400,
            color: passed ? c.primary : c.mutedInk,
          ),
        ),
      ],
    );
  }
}
