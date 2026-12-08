import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/firebase/firebase_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _isChecking = false;
  bool _isResending = false;
  int _resendCooldownSec = 0;
  Timer? _cooldownTimer;
  Timer? _autoCheckTimer;

  @override
  void initState() {
    super.initState();
    _autoCheckTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted || _isChecking) return;
      final authCubit = context.read<AuthCubit>();
      if (authCubit.state is! AuthEmailUnverified) {
        _autoCheckTimer?.cancel();
        return;
      }
      final msg = await authCubit.checkEmailVerified();
      if (msg == null) {
        _autoCheckTimer?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _autoCheckTimer?.cancel();
    super.dispose();
  }

  void _startResendCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldownSec = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldownSec <= 1) {
        timer.cancel();
        setState(() => _resendCooldownSec = 0);
      } else {
        setState(() => _resendCooldownSec--);
      }
    });
  }

  Future<void> _handleCheckVerified() async {
    if (_isChecking) return;
    AppHaptics.light();
    setState(() => _isChecking = true);
    final message = await context.read<AuthCubit>().checkEmailVerified();
    if (!mounted) return;
    setState(() => _isChecking = false);

    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: context.colors.statusPending,
        ),
      );
    }
  }

  Future<void> _handleResendEmail() async {
    if (_isResending || _resendCooldownSec > 0) return;
    AppHaptics.light();
    setState(() => _isResending = true);
    final err = await context.read<AuthCubit>().resendVerificationEmail();
    if (!mounted) return;
    setState(() => _isResending = false);
    final c = context.colors;

    if (err == null) {
      _startResendCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Tautan verifikasi baru dikirim. Cek Kotak Masuk atau folder Spam.',
          ),
          backgroundColor: c.primaryButton,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: c.statusRejected,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          context.go('/home');
        } else if (state is AuthUnauthenticated) {
          context.go('/login');
        }
      },
      builder: (context, state) {
        final String email =
            state is AuthEmailUnverified ? state.email : 'emailmu';

        return Scaffold(
          backgroundColor: c.canvas,
          body: DesktopAuthSplitShell(
            headline: 'Satu langkah lagi\nuntuk mulai patungan.',
            formChild: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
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
                        AppSurfaceCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: c.sageWash,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.mark_email_unread_outlined,
                                  size: 24,
                                  color: c.primary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Verifikasi alamat emailmu',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                  color: c.ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tautan verifikasi sudah dikirim ke:',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: c.mutedInk,
                                ),
                              ),
                              const SizedBox(height: 8),
                              StatusTag(
                                icon: Icons.alternate_email_rounded,
                                label: email,
                                backgroundColor: c.surfaceSubtle,
                                foregroundColor: c.ink,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Buka Kotak Masuk atau folder Spam, klik tautan dari BagiTigaKan, lalu tekan tombol di bawah untuk melanjutkan.',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: c.mutedInk,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (FirebaseAppConfig.useEmulator) ...[
                          const SizedBox(height: 12),
                          AppSurfaceCard(
                            color: c.butterWash,
                            borderColor:
                                c.statusPending.withValues(alpha: 0.35),
                            padding: const EdgeInsets.all(12),
                            radius: 12,
                            child: Text(
                              'Mode Emulator: tautan verifikasi dicetak di terminal / firebase-emulator-stdout.log.',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.ink,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _isChecking ? null : _handleCheckVerified,
                          child: _isChecking
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Saya Sudah Verifikasi'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: (_isResending || _resendCooldownSec > 0)
                              ? null
                              : _handleResendEmail,
                          child: Text(
                            _resendCooldownSec > 0
                                ? 'Kirim Ulang dalam ${_resendCooldownSec}d'
                                : (_isResending
                                    ? 'Mengirim ulang...'
                                    : 'Kirim Ulang Email Verifikasi'),
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextButton(
                          onPressed: () async {
                            await context.read<AuthCubit>().signOut();
                            if (context.mounted) context.go('/login');
                          },
                          child: const Text('Salah email? Keluar & ganti akun'),
                        ),
                      ],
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
}
