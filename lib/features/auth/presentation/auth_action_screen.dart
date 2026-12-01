import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/app_components.dart';
import '../../../repositories/auth_repository.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

class AuthActionScreen extends StatefulWidget {
  final String mode;
  final String oobCode;

  const AuthActionScreen({
    super.key,
    required this.mode,
    required this.oobCode,
  });

  @override
  State<AuthActionScreen> createState() => _AuthActionScreenState();
}

class _AuthActionScreenState extends State<AuthActionScreen>
    with FormValidatorMixin {
  final _formKey = GlobalKey<FormState>();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isSuccess = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _errorMessage;
  String? _resetEmail;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _processAction());
  }

  @override
  void dispose() {
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _processAction() async {
    final code = widget.oobCode.trim();
    final mode = widget.mode.trim();

    if (code.isEmpty || mode.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Tautan tidak lengkap atau sudah tidak berlaku. Minta tautan baru dari BagiTigaKan.';
      });
      return;
    }

    final authRepo = context.read<AuthRepository>();
    try {
      if (mode == 'verifyEmail') {
        await authRepo.applyEmailVerificationCode(code);
        if (mounted) {
          await context.read<AuthCubit>().checkEmailVerified();
        }
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _isSuccess = true;
        });
      } else if (mode == 'resetPassword') {
        final email = await authRepo.verifyPasswordResetCode(code);
        if (!mounted) return;
        setState(() {
          _resetEmail = email;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Jenis aksi autentikasi ini belum didukung.';
        });
      }
    } on AppAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = _friendlyActionError(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Tautan sudah kedaluwarsa atau pernah digunakan. Minta tautan baru dari aplikasi.';
      });
    }
  }

  String _friendlyActionError(AppAuthException e) {
    if (e.code == 'expired-action-code' || e.code == 'invalid-action-code') {
      return 'Tautan sudah kedaluwarsa atau pernah dipakai sebelumnya. Minta tautan baru di BagiTigaKan.';
    }
    return e.message;
  }

  Future<void> _submitNewPassword() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) return;
    FocusScope.of(context).unfocus();
    AppHaptics.light();
    setState(() => _isSubmitting = true);

    try {
      await context.read<AuthRepository>().confirmPasswordReset(
            oobCode: widget.oobCode.trim(),
            newPassword: _newPasswordCtrl.text,
          );
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _isSuccess = true;
      });
    } on AppAuthException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_friendlyActionError(e)),
          backgroundColor: context.colors.statusRejected,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppAuthException.friendlyMessage(
              e,
              fallback: 'Gagal menyimpan kata sandi baru. Coba lagi sebentar ya.',
            ),
          ),
          backgroundColor: context.colors.statusRejected,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bool isResetMode = widget.mode == 'resetPassword';
    final authState = context.watch<AuthCubit>().state;

    return Scaffold(
      backgroundColor: c.canvas,
      body: DesktopAuthSplitShell(
        formChild: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        BagiTigaKanLogo(size: 32),
                        SizedBox(width: 10),
                        BagiTigaKanWordmark(fontSize: 18),
                      ],
                    ),
                    const SizedBox(height: 28),
                    _buildBodyContent(
                      context,
                      isResetMode: isResetMode,
                      isSignedInVerified: authState is AuthAuthenticated,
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

  Widget _buildBodyContent(
    BuildContext context, {
    required bool isResetMode,
    required bool isSignedInVerified,
  }) {
    final c = context.colors;
    if (_isLoading) {
      return AppSurfaceCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: c.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isResetMode
                  ? 'Memeriksa tautan atur ulang kata sandi...'
                  : 'Memverifikasi alamat emailmu...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return AppSurfaceCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.apricotWash,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.link_off_rounded,
                  size: 22,
                  color: c.statusRejected,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tautan Tidak Berlaku',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage!,
              style: TextStyle(
                fontSize: 13.5,
                color: c.mutedInk,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () =>
                  context.go(isSignedInVerified ? '/home' : '/login'),
              child: Text(
                isSignedInVerified ? 'Kembali ke Beranda' : 'Kembali ke Masuk',
              ),
            ),
          ],
        ),
      );
    }

    if (_isSuccess) {
      return AppSurfaceCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: c.sageWash,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  size: 24,
                  color: c.primary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isResetMode ? 'Kata Sandi Diperbarui' : 'Email Terverifikasi',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isResetMode
                  ? 'Kata sandi barumu sudah tersimpan. Silakan masuk dengan kata sandi baru.'
                  : 'Akun BagiTigaKan kamu sudah aktif dan siap digunakan.',
              style: TextStyle(
                fontSize: 13.5,
                color: c.mutedInk,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => context
                  .go(isSignedInVerified && !isResetMode ? '/home' : '/login'),
              child: Text(
                isSignedInVerified && !isResetMode
                    ? 'Lanjut ke Beranda'
                    : 'Masuk Sekarang',
              ),
            ),
          ],
        ),
      );
    }

    // Form Atur Ulang Kata Sandi
    final report = evaluatePasswordStrength(_newPasswordCtrl.text);
    final hasInput = _newPasswordCtrl.text.isNotEmpty;
    final Color barColor = !hasInput
        ? c.border
        : switch (report.score) {
            <= 1 => c.statusRejected,
            2 => c.statusPending,
            3 => c.secondary,
            _ => c.primary,
          };

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Atur Ulang Kata Sandi',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: c.ink,
            ),
          ),
          if (_resetEmail != null && _resetEmail!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _resetEmail!,
              style: TextStyle(fontSize: 13.5, color: c.mutedInk),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Kata Sandi Baru',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _newPasswordCtrl,
            obscureText: _obscurePassword,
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
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AppSurfaceCard(
            padding: const EdgeInsets.all(12),
            radius: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Kekuatan Sandi',
                      style: TextStyle(fontSize: 12, color: c.mutedInk),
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
                const SizedBox(height: 7),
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
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Konfirmasi Kata Sandi Baru',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirm,
            onFieldSubmitted: (_) => _submitNewPassword(),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Konfirmasi kata sandi wajib diisi';
              }
              if (value != _newPasswordCtrl.text) {
                return 'Konfirmasi kata sandi tidak cocok';
              }
              return null;
            },
            decoration: InputDecoration(
              hintText: 'Ulangi kata sandi baru',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: c.mutedInk,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submitNewPassword,
            child: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Simpan Kata Sandi Baru'),
          ),
        ],
      ),
    );
  }
}
