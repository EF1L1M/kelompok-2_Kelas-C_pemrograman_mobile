import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/patungin_patterns.dart';
import '../../../repositories/auth_repository.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

// ============================================================================
// CUSTOM FIREBASE AUTH ACTION HANDLER (/auth-action?mode=...&oobCode=...)
// Menggantikan template bawaan Firebase (`/__/auth/action`) untuk:
// 1. Verifikasi Email (`mode=verifyEmail`)
// 2. Atur Ulang Kata Sandi (`mode=resetPassword`)
// dengan tampilan Hybrid · Botani Hangat khas BagiTigaKan.
// ============================================================================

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
            'Tautan tidak lengkap atau sudah tidak berlaku. Coba kirim ulang tautan dari aplikasi BagiTigaKan ya.';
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
          _errorMessage = 'Jenis aksi autentikasi ($mode) belum didukung.';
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
            'Tautan sudah kedaluwarsa atau pernah digunakan. Minta tautan baru dari aplikasi ya.';
      });
    }
  }

  String _friendlyActionError(AppAuthException e) {
    if (e.code == 'expired-action-code' || e.code == 'invalid-action-code') {
      return 'Tautan ini sudah kedaluwarsa atau pernah dipakai sebelumnya. Silakan minta tautan baru di BagiTigaKan.';
    }
    return e.message;
  }

  Future<void> _submitNewPassword() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isSubmitting) return;
    FocusScope.of(context).unfocus();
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
          backgroundColor: AppTheme.statusRejected,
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
          backgroundColor: AppTheme.statusRejected,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isResetMode = widget.mode == 'resetPassword';
    final authState = context.watch<AuthCubit>().state;

    return Scaffold(
      backgroundColor: AppTheme.warmCream,
      body: SingleChildScrollView(
        child: Column(
          children: [
            OrganicWaveHeader(
              waveDepth: 32,
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.of(context).padding.top + 24,
                24,
                50,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          BagiTigaKanLogo(size: 40, showSubtleBorder: true),
                          SizedBox(width: 10),
                          BagiTigaKanWordmark(
                            fontSize: 19,
                            onDark: true,
                            showTagline: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text(
                        isResetMode
                            ? 'Atur Ulang\nKata Sandimu.'
                            : 'Verifikasi Akun\nBagiTigaKan.',
                        style: const TextStyle(
                          color: AppTheme.warmCream,
                          fontSize: 27,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
                  child: _buildBodyContent(
                    isResetMode: isResetMode,
                    isSignedInVerified: authState is AuthAuthenticated,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyContent({
    required bool isResetMode,
    required bool isSignedInVerified,
  }) {
    if (_isLoading) {
      return Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: AppTheme.paperWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.softBorder),
        ),
        child: Column(
          children: [
            const OrganicPebbleBadge(
              size: 72,
              color: AppTheme.sageWash,
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.8),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isResetMode
                  ? 'Memeriksa tautan atur ulang kata sandi...'
                  : 'Memverifikasi alamat emailmu...',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.darkSlate,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.paperWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.softBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: OrganicPebbleBadge(
                size: 74,
                color: AppTheme.apricotWash,
                child: Icon(
                  Icons.link_off_rounded,
                  size: 34,
                  color: AppTheme.statusRejected,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Tautan Tidak Berlaku',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppTheme.darkSlate,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.mutedInk,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () =>
                  context.go(isSignedInVerified ? '/home' : '/login'),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                isSignedInVerified ? 'Kembali ke Beranda' : 'Kembali ke Login',
              ),
            ),
          ],
        ),
      );
    }

    if (_isSuccess) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.paperWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppTheme.softBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: OrganicPebbleBadge(
                size: 78,
                color: AppTheme.sageWash,
                child: Icon(
                  Icons.verified_rounded,
                  size: 38,
                  color: AppTheme.primaryEmerald,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isResetMode
                  ? 'Kata Sandi Berhasil Diubah!'
                  : 'Emailmu Sudah Terverifikasi!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18.5,
                fontWeight: FontWeight.w900,
                color: AppTheme.darkSlate,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isResetMode
                  ? 'Sip! Sekarang kamu bisa masuk ke BagiTigaKan pakai kata sandi barumu.'
                  : 'Akun BagiTigaKan kamu sudah aktif sepenuhnya. Yuk mulai patungan bareng teman!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.mutedInk,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: () =>
                  context.go(isSignedInVerified && !isResetMode ? '/home' : '/login'),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: Text(
                isSignedInVerified && !isResetMode
                    ? 'Lanjut ke Beranda'
                    : 'Masuk Sekarang',
              ),
            ),
          ],
        ),
      );
    }

    // Form Reset Kata Sandi (mode == 'resetPassword')
    final report = evaluatePasswordStrength(_newPasswordCtrl.text);
    final hasInput = _newPasswordCtrl.text.isNotEmpty;
    final Color barColor = !hasInput
        ? AppTheme.softBorder
        : switch (report.score) {
            <= 1 => AppTheme.statusRejected,
            2 => AppTheme.honeyAmber,
            3 => AppTheme.secondaryTeal,
            _ => AppTheme.primaryEmerald,
          };

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_resetEmail != null && _resetEmail!.isNotEmpty) ...[
            Center(
              child: DashedCouponChip(
                icon: Icons.alternate_email_rounded,
                color: AppTheme.primaryEmerald,
                label: _resetEmail!,
              ),
            ),
            const SizedBox(height: 18),
          ],
          const Text(
            'Kata Sandi Baru',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.darkSlate,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _newPasswordCtrl,
            obscureText: _obscurePassword,
            validator: validateStrongPassword,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Min. 8 karakter (A-Z, a-z, 0-9)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.paperWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Kekuatan Sandi',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      hasInput ? report.label : 'Belum diisi',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: hasInput ? barColor : AppTheme.mutedInk,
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
                        height: 5,
                        margin: EdgeInsets.only(right: i < 3 ? 5 : 0),
                        decoration: BoxDecoration(
                          color: active ? barColor : AppTheme.warmSand,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Konfirmasi Kata Sandi Baru',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.darkSlate,
            ),
          ),
          const SizedBox(height: 8),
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
              prefixIcon: const Icon(Icons.lock_reset_rounded),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submitNewPassword,
            icon: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline_rounded),
            label: Text(
              _isSubmitting ? 'Menyimpan...' : 'Simpan Kata Sandi Baru',
            ),
          ),
        ],
      ),
    );
  }
}
