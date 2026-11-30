import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/firebase/firebase_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/patungin_patterns.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

// ============================================================================
// VERIFY EMAIL SCREEN (EMAIL VERIFICATION GATE)
// Menahan pengguna yang mendaftar via Email/Kata Sandi hingga benar-benar
// memverifikasi kepemilikan alamat emailnya sebelum dapat masuk ke /home
// dan mengakses Cloud Firestore (selaras dengan firestore.rules).
// ============================================================================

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
    // Cek otomatis tiap 5 detik agar user langsung masuk setelah klik tautan email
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
    setState(() => _isChecking = true);
    final message = await context.read<AuthCubit>().checkEmailVerified();
    if (!mounted) return;
    setState(() => _isChecking = false);

    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.honeyAmber,
        ),
      );
    }
  }

  Future<void> _handleResendEmail() async {
    if (_isResending || _resendCooldownSec > 0) return;
    setState(() => _isResending = true);
    final err = await context.read<AuthCubit>().resendVerificationEmail();
    if (!mounted) return;
    setState(() => _isResending = false);

    if (err == null) {
      _startResendCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tautan verifikasi baru telah dikirim. Periksa Kotak Masuk atau folder Spam.',
          ),
          backgroundColor: AppTheme.primaryEmerald,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppTheme.statusRejected,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
        final String fullName =
            state is AuthEmailUnverified ? state.fullName : 'Teman Patungan';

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
                              BagiTigaKanLogo(
                                size: 40,
                                showSubtleBorder: true,
                              ),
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
                            'Satu langkah lagi, $fullName!',
                            style: TextStyle(
                              color:
                                  AppTheme.butterWash.withValues(alpha: 0.95),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Verifikasi alamat\nemailmu dulu ya.',
                            style: TextStyle(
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
                      padding: const EdgeInsets.fromLTRB(24, 10, 24, 36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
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
                                  variant: 0,
                                  child: Icon(
                                    Icons.mark_email_unread_outlined,
                                    size: 34,
                                    color: AppTheme.primaryEmerald,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Tautan Verifikasi Telah Dikirim',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.darkSlate,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Kami mengirim email verifikasi ke:',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: AppTheme.mutedInk,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                DashedCouponChip(
                                  icon: Icons.alternate_email_rounded,
                                  color: AppTheme.primaryEmerald,
                                  label: email,
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Buka kotak masuk (Inbox) atau folder Spam/Promosi, klik tautan verifikasi dari BagiTigaKan, lalu tekan tombol di bawah ini untuk mulai patungan.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.mutedInk,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (FirebaseAppConfig.useEmulator) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppTheme.butterWash,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppTheme.honeyAmber
                                      .withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: 18,
                                    color: AppTheme.honeyAmber,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Mode Local Emulator: Tautan verifikasi email dicetak di terminal / log Firebase Auth Emulator (firebase-emulator-stdout.log).',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.darkSlate,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          ElevatedButton.icon(
                            onPressed: _isChecking ? null : _handleCheckVerified,
                            icon: _isChecking
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.verified_user_outlined),
                            label: Text(
                              _isChecking
                                  ? 'Memeriksa Status Verifikasi...'
                                  : 'Saya Sudah Verifikasi · Lanjutkan',
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppTheme.paperWhite,
                            ),
                            onPressed: (_isResending || _resendCooldownSec > 0)
                                ? null
                                : _handleResendEmail,
                            icon: const Icon(Icons.send_rounded, size: 18),
                            label: Text(
                              _resendCooldownSec > 0
                                  ? 'Kirim Ulang dalam ${_resendCooldownSec}d'
                                  : (_isResending
                                      ? 'Mengirim Ulang...'
                                      : 'Kirim Ulang Email Verifikasi'),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const DashedDivider(),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: () async {
                              await context.read<AuthCubit>().signOut();
                              if (context.mounted) {
                                context.go('/login');
                              }
                            },
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text(
                              'Salah alamat email? Keluar & Ganti Akun',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
