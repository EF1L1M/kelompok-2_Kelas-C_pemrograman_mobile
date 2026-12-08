import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'core/firebase/firebase_config.dart';
import 'core/router/app_router.dart';
import 'core/router/url_strategy_stub.dart'
    if (dart.library.js_interop) 'core/router/url_strategy_web.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/app_components.dart';
import 'features/auth/cubit/auth_cubit.dart';
import 'features/auth/cubit/auth_state.dart';
import 'features/groups/cubit/group_cubit.dart';
import 'features/settings/cubit/app_settings_cubit.dart';
import 'repositories/auth_repository.dart';
import 'repositories/bill_settlement_repository.dart';
import 'repositories/debt_ledger_repository.dart';
import 'repositories/group_repository.dart';
import 'repositories/open_source_api_repository.dart';

// ============================================================================
// ENTRY POINT APLIKASI BAGITIGAKAN (SMART SPLIT-BILL & BUDGET)
// Mata Kuliah: Pemrograman Mobile (Dart & Flutter SDK)
// Mengintegrasikan Firebase Auth & Cloud Firestore (Local Emulator Suite / Cloud),
// BLoC/Cubit State Management, GoRouter Auth Guard, Open-Source API, dan Notifikasi.
// ============================================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureAppUrlStrategy();

  // 1. Inisialisasi Firebase & sambungkan ke Cloud / Local Emulator Suite
  try {
    await FirebaseAppConfig.initialize();
  } catch (e, st) {
    debugPrint('FirebaseAppConfig.initialize error: $e\n$st');
    runApp(_StartupErrorApp(errorDetail: e.toString()));
    return;
  }

  // 2. Inisialisasi dispatcher banner notifikasi in-app (foreground)
  await NotificationService.instance.initialize();

  // 3. Muat preferensi onboarding & pengaturan tema lokal sebelum render pertama
  final authRepository = AuthRepository();
  await authRepository.loadPreferences();
  final settingsCubit = AppSettingsCubit();
  await settingsCubit.load();

  runApp(
    SmartSplitBillApp(
      authRepository: authRepository,
      settingsCubit: settingsCubit,
    ),
  );
}

class _StartupErrorApp extends StatelessWidget {
  final String errorDetail;
  const _StartupErrorApp({required this.errorDetail});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BagiTigaKan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: Builder(
        builder: (ctx) {
          final c = ctx.colors;
          return Scaffold(
            backgroundColor: c.canvas,
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 48,
                        color: c.statusRejected,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Gagal Memulai BagiTigaKan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        errorDetail,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class SmartSplitBillApp extends StatefulWidget {
  final AuthRepository authRepository;
  final AppSettingsCubit settingsCubit;

  const SmartSplitBillApp({
    super.key,
    required this.authRepository,
    required this.settingsCubit,
  });

  @override
  State<SmartSplitBillApp> createState() => _SmartSplitBillAppState();
}

class _SmartSplitBillAppState extends State<SmartSplitBillApp> {
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();

  late final AuthRepository _authRepository;
  late final GroupRepository _groupRepository;
  late final OpenSourceApiRepository _apiRepository;
  late final BillSettlementRepository _settlementRepository;
  late final DebtLedgerRepository _debtLedgerRepository;

  late final AuthCubit _authCubit;
  late final GroupCubit _groupCubit;
  late final GoRouter _router;
  StreamSubscription<AuthState>? _authStateSub;
  StreamSubscription<NotificationTapPayload>? _notifTapSub;
  StreamSubscription<LocalPushBannerEvent>? _pushBannerSub;

  @override
  void initState() {
    super.initState();
    _authRepository = widget.authRepository;
    _groupRepository = GroupRepository();
    _apiRepository = OpenSourceApiRepository();
    _settlementRepository = BillSettlementRepository();
    _debtLedgerRepository = DebtLedgerRepository();

    _authCubit = AuthCubit(_authRepository);
    _groupCubit = GroupCubit(
      groupRepository: _groupRepository,
      settlementRepository: _settlementRepository,
      debtLedgerRepository: _debtLedgerRepository,
    );

    // Sinkronkan GroupCubit saat pengguna login/keluar
    final initialUser = _authRepository.currentUser;
    _groupCubit.bindUser(initialUser?.uid);
    _authStateSub = _authCubit.stream.listen((state) {
      if (state is AuthAuthenticated) {
        _groupCubit.bindUser(state.user.uid);
      } else if (state is AuthUnauthenticated ||
          state is AuthEmailUnverified) {
        _groupCubit.bindUser(null);
      }
    });

    _router = AppRouter.createRouter(_authCubit);

    // FR-06: Ketukan pada Push Notification menandai dibaca & membuka halaman Bill Detail
    _notifTapSub = NotificationService.instance.onNotificationTap.listen(
      (payload) {
        if (payload.notifId.isNotEmpty) {
          _settlementRepository.markNotificationAsRead(payload.notifId);
        }
        if (payload.groupId.isNotEmpty && payload.billId.isNotEmpty) {
          _router.push('/groups/${payload.groupId}/bills/${payload.billId}');
        } else if (payload.groupId.isNotEmpty) {
          // Notifikasi pembayaran utang -> halaman Utang & Piutang
          _router.push('/groups/${payload.groupId}/debts');
        }
      },
    );

    // Tampilkan banner Push Notification interaktif saat event lokal terpancar
    _pushBannerSub = NotificationService.instance.onPushBanner.listen(
      (event) {
        final messenger = _scaffoldMessengerKey.currentState;
        if (messenger == null) return;
        final isDark = Theme.of(messenger.context).brightness == Brightness.dark;
        final palette = isDark ? AppPalette.dark : AppPalette.light;
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            backgroundColor:
                isDark ? palette.surfaceSubtle : palette.ink,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: isDark
                  ? BorderSide(color: palette.border)
                  : BorderSide.none,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: isDark
                        ? palette.primary
                        : const Color(0xFF45C496),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  event.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? palette.ink : Colors.white,
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: event.payload.billId.isNotEmpty
                  ? 'Buka Tagihan'
                  : 'Buka Utang Bareng',
              textColor: isDark
                  ? palette.primary
                  : const Color(0xFF8BE0BE),
              onPressed: () {
                NotificationService.instance.triggerNotificationTap(
                  event.payload,
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _authStateSub?.cancel();
    _notifTapSub?.cancel();
    _pushBannerSub?.cancel();
    _authCubit.close();
    _groupCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _authRepository),
        RepositoryProvider.value(value: _groupRepository),
        RepositoryProvider.value(value: _apiRepository),
        RepositoryProvider.value(value: _settlementRepository),
        RepositoryProvider.value(value: _debtLedgerRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _authCubit),
          BlocProvider.value(value: _groupCubit),
          BlocProvider.value(value: widget.settingsCubit),
        ],
        child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
          builder: (context, settingsState) => MaterialApp.router(
            title: 'BagiTigaKan',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const AppScrollBehavior(),
            scaffoldMessengerKey: _scaffoldMessengerKey,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settingsState.themeMode,
            routerConfig: _router,
          ),
        ),
      ),
    );
  }
}
