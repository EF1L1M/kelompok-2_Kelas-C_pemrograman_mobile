import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _minDelayElapsed = false;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (!mounted) return;
      _minDelayElapsed = true;
      _tryNavigate(context.read<AuthCubit>().state);
    });
  }

  void _tryNavigate(AuthState state) {
    if (!mounted || !_minDelayElapsed || _hasNavigated) return;
    if (state is AuthInitial || state is AuthLoading) return;

    _hasNavigated = true;
    switch (state) {
      case AuthAuthenticated():
        final pendingCode = context.read<AuthCubit>().consumePendingInviteCode();
        context.go(pendingCode != null ? '/join/$pendingCode' : '/home');
      case AuthEmailUnverified():
        context.go('/verify-email');
      case AuthUnauthenticated(:final showOnboardingFirst):
        context.go(showOnboardingFirst ? '/onboarding' : '/login');
      default:
        context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) => _tryNavigate(state),
      child: Scaffold(
        backgroundColor: c.canvas,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BagiTigaKanLogo(size: 64),
                  const SizedBox(height: 18),
                  const BagiTigaKanWordmark(fontSize: 26),
                  const SizedBox(height: 6),
                  Text(
                    'Patungan bareng teman, adil sampai rupiah terakhir.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.mutedInk,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
