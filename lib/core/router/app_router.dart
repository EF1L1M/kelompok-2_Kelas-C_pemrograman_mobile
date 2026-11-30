import 'package:go_router/go_router.dart';
import '../../features/auth/cubit/auth_cubit.dart';
import '../../features/auth/cubit/auth_state.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/groups/presentation/group_detail_screen.dart';
import '../../features/groups/presentation/home_screen.dart';
import '../../features/settlement/presentation/bill_detail_screen.dart';
import '../../features/settlement/presentation/code_showcase_screen.dart';
import '../../features/settlement/presentation/notification_center_screen.dart';
import '../../features/split_bill/presentation/create_bill_screen.dart';

// ============================================================================
// GO_ROUTER & RBAC AUTH GUARD + EMAIL VERIFICATION GATE
// Menegakkan otorisasi lapis ke-1 pada sisi Flutter:
// 1. Unauthenticated User hanya dapat mengakses /splash, /onboarding, /login, /register.
// 2. Unverified Email User ditahan pada /verify-email hingga memverifikasi email.
// 3. Verified Authenticated User bebas mengakses /home dan seluruh fitur grup.
// ============================================================================

class AppRouter {
  static GoRouter createRouter(AuthCubit authCubit) {
    const publicRoutes = <String>{
      '/splash',
      '/onboarding',
      '/login',
      '/register',
    };

    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: authCubit,
      redirect: (context, state) {
        final authState = authCubit.state;
        final String location = state.matchedLocation;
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

        // Jika sudah login & terverifikasi tetapi berada di halaman auth, arahkan ke /home
        if (isAuthenticated &&
            (location == '/login' ||
                location == '/register' ||
                location == '/verify-email')) {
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
          path: '/home',
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => const NotificationCenterScreen(),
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
