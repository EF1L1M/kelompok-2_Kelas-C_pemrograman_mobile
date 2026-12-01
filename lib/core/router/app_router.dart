import 'package:go_router/go_router.dart';
import '../../features/auth/cubit/auth_cubit.dart';
import '../../features/auth/cubit/auth_state.dart';
import '../../features/auth/presentation/auth_action_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/groups/presentation/group_detail_screen.dart';
import '../../features/groups/presentation/home_screen.dart';
import '../../features/groups/presentation/join_group_link_screen.dart';
import '../../features/settings/presentation/legal_document_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settlement/presentation/bill_detail_screen.dart';
import '../../features/settlement/presentation/code_showcase_screen.dart';
import '../../features/settlement/presentation/debt_ledger_screen.dart';
import '../../features/settlement/presentation/notification_center_screen.dart';
import '../../features/split_bill/presentation/create_bill_screen.dart';

// ============================================================================
// GO_ROUTER & RBAC AUTH GUARD + EMAIL VERIFICATION GATE + DEEP LINK /join
// ============================================================================

class AppRouter {
  static GoRouter createRouter(AuthCubit authCubit) {
    const publicRoutes = <String>{
      '/splash',
      '/onboarding',
      '/login',
      '/register',
      '/auth-action',
      '/legal/privacy',
      '/legal/terms',
    };

    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: authCubit,
      redirect: (context, state) {
        final authState = authCubit.state;
        final String location = state.matchedLocation;

        // Halaman /auth-action & dokumen legal publik selalu terbuka
        if (location == '/auth-action' ||
            location == '/legal/privacy' ||
            location == '/legal/terms') {
          return null;
        }

        // Tangkap kode undangan jika user membuka /join/:code sebelum login/verifikasi
        if (location.startsWith('/join/')) {
          final inviteCode = state.pathParameters['inviteCode'];
          if (authState is! AuthAuthenticated &&
              inviteCode != null &&
              inviteCode.isNotEmpty) {
            authCubit.setPendingInviteCode(inviteCode);
          }
        }

        final bool isPublicRoute = publicRoutes.contains(location);

        if (authState is AuthInitial || authState is AuthLoading) {
          return null;
        }

        // Email Verification Gate: akun belum terverifikasi wajib berada di /verify-email
        if (authState is AuthEmailUnverified) {
          if (location == '/splash') return null;
          return location == '/verify-email' ? null : '/verify-email';
        }

        final bool isAuthenticated = authState is AuthAuthenticated;

        // Auth Guard (Tabel 2.5 & FR-01): Pengguna belum login ditolak membuka route privat
        if (!isAuthenticated && !isPublicRoute) {
          return '/login';
        }

        // Jika sudah login & terverifikasi, cek apakah ada tautan undangan tertunda
        if (isAuthenticated &&
            (location == '/login' ||
                location == '/register' ||
                location == '/verify-email')) {
          final pendingCode = authCubit.consumePendingInviteCode();
          if (pendingCode != null) {
            return '/join/$pendingCode';
          }
          return '/home';
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const OnboardingScreen(),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/verify-email',
          builder: (context, state) => const VerifyEmailScreen(),
        ),
        GoRoute(
          path: '/auth-action',
          builder: (context, state) => AuthActionScreen(
            mode: state.uri.queryParameters['mode'] ?? '',
            oobCode: state.uri.queryParameters['oobCode'] ?? '',
          ),
        ),
        GoRoute(
          path: '/join/:inviteCode',
          builder: (context, state) => JoinGroupLinkScreen(
            inviteCode: state.pathParameters['inviteCode'] ?? '',
          ),
        ),
        GoRoute(
          path: '/home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationCenterScreen(),
        ),
        GoRoute(
          path: '/settings',
          builder: (context, state) => const SettingsScreen(),
        ),
        GoRoute(
          path: '/legal/privacy',
          builder: (context, state) => const LegalDocumentScreen(
            type: LegalDocumentType.privacy,
          ),
        ),
        GoRoute(
          path: '/legal/terms',
          builder: (context, state) => const LegalDocumentScreen(
            type: LegalDocumentType.terms,
          ),
        ),
        GoRoute(
          path: '/code-showcase',
          builder: (context, state) => const CodeShowcaseScreen(),
        ),
        GoRoute(
          path: '/groups/:groupId',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            return GroupDetailScreen(groupId: groupId);
          },
        ),
        GoRoute(
          path: '/groups/:groupId/create-bill',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            final editBillId = state.uri.queryParameters['editBillId'];
            return CreateBillScreen(
              groupId: groupId,
              editBillId: editBillId,
            );
          },
        ),
        GoRoute(
          path: '/groups/:groupId/debts',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            return DebtLedgerScreen(groupId: groupId);
          },
        ),
        GoRoute(
          path: '/groups/:groupId/bills/:billId',
          builder: (context, state) {
            final groupId = state.pathParameters['groupId']!;
            final billId = state.pathParameters['billId']!;
            return BillDetailScreen(
              groupId: groupId,
              billId: billId,
            );
          },
        ),
      ],
    );
  }
}
