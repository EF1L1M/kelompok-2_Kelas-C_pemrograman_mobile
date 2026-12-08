import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/firebase/firebase_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validator_mixin.dart';
import '../../../core/widgets/app_components.dart';
import '../../../models/erd_models.dart';
import '../../auth/cubit/auth_cubit.dart';
import '../../auth/cubit/auth_state.dart';
import '../cubit/app_settings_cubit.dart';

// ============================================================================
// HALAMAN PENGATURAN (/settings)
// Responsif penuh: 1 kolom native di Android (< 900px) & 2 kolom di Windows Web
// (>= 900px). Mengelola Profil, Tema (Ikuti Sistem/Terang/Gelap), Preferensi
// Tagihan & AI OCR, Dokumen Legal, serta Keluar/Hapus Akun.
// ============================================================================

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with FormValidatorMixin {
  bool _sendingReset = false;

  static const Map<String, String> _currencyNames = {
    'IDR': 'IDR · Rupiah Indonesia',
    'USD': 'USD · Dolar AS',
    'SGD': 'SGD · Dolar Singapura',
    'EUR': 'EUR · Euro',
    'JPY': 'JPY · Yen Jepang',
    'MYR': 'MYR · Ringgit Malaysia',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final authCubit = context.watch<AuthCubit>();
    final authState = authCubit.state;
    final currentUser =
        authState is AuthAuthenticated ? authState.user : authCubit.currentUser;
    final settings = context.watch<AppSettingsCubit>().state;
    final isDesktop = ResponsiveLayout.isDesktop(context);
    final hPad = ResponsiveLayout.horizontalPadding(context);

    return Scaffold(
      backgroundColor: c.canvas,
      appBar: AppBar(
        backgroundColor: isDesktop ? c.surface : c.canvas,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: const Text('Pengaturan'),
        bottom: isDesktop
            ? PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, color: c.border),
              )
            : null,
      ),
      body: currentUser == null
          ? const Center(child: CircularProgressIndicator())
          : isDesktop
              ? _buildDesktopLayout(
                  context,
                  user: currentUser,
                  settings: settings,
                  hPad: hPad,
                )
              : ListView(
                  padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 40),
                  children: [
                    _buildProfileCard(context, currentUser),
                    const SizedBox(height: 20),
                    _buildAppearanceSection(context, settings),
                    const SizedBox(height: 20),
                    _buildPreferencesSection(context, settings),
                    const SizedBox(height: 20),
                    _buildLegalAndHelpSection(context),
                    const SizedBox(height: 20),
                    _buildAccountZoneSection(context, currentUser),
                  ],
                ),
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context, {
    required AppUser user,
    required AppSettingsState settings,
    required double hPad,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProfileCard(context, user),
                      const SizedBox(height: 16),
                      _buildAccountZoneSection(context, user),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildAppearanceSection(context, settings),
                      const SizedBox(height: 20),
                      _buildPreferencesSection(context, settings),
                      const SizedBox(height: 20),
                      _buildLegalAndHelpSection(context),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileCard(BuildContext context, AppUser user) {
    final c = context.colors;
    final hasPasswordAuth = context.read<AuthCubit>().hasPasswordProvider;

    return AppSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              UserAvatar(
                initials: user.initials,
                photoUrl: user.photoUrl,
                radius: 26,
                fontSize: 18,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: TextStyle(
                        fontSize: 13,
                        color: c.mutedInk,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    StatusTag(
                      label: hasPasswordAuth
                          ? 'Email & Kata Sandi'
                          : 'Akun Google',
                      backgroundColor: c.surfaceSubtle,
                      foregroundColor: c.mutedInk,
                      icon: hasPasswordAuth
                          ? Icons.mail_outline_rounded
                          : Icons.verified_user_outlined,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.canvas,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Info Tujuan Transfer (Rekening / E-Wallet)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user.paymentInfo.isNotEmpty
                      ? user.paymentInfo
                      : 'Belum diatur. Tambahkan rekening atau e-wallet agar teman langsung tahu tujuan transfer.',
                  style: TextStyle(
                    fontSize: 13,
                    color: user.paymentInfo.isNotEmpty ? c.ink : c.mutedInk,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () => _showEditProfileDialog(context, user),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit Profil & Info Rekening'),
          ),
          const SizedBox(height: 8),
          if (hasPasswordAuth)
            OutlinedButton.icon(
              onPressed: _sendingReset
                  ? null
                  : () => _triggerPasswordReset(context, user.email),
              icon: _sendingReset
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.lock_reset_rounded, size: 18),
              label: Text(
                _sendingReset
                    ? 'Mengirim tautan...'
                    : 'Atur Ulang Kata Sandi',
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'Kata sandi dikelola langsung oleh Akun Google milikmu.',
                style: TextStyle(fontSize: 12, color: c.mutedInk),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAppearanceSection(
    BuildContext context,
    AppSettingsState settings,
  ) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Tampilan',
          subtitle: 'Pilih tema yang paling nyaman untuk matamu',
        ),
        const SizedBox(height: 10),
        AppSurfaceCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _themeOptionTile(
                    context,
                    mode: ThemeMode.system,
                    selected: settings.themeMode == ThemeMode.system,
                    icon: Icons.brightness_auto_rounded,
                    label: 'Ikuti Sistem',
                  ),
                  const SizedBox(width: 8),
                  _themeOptionTile(
                    context,
                    mode: ThemeMode.light,
                    selected: settings.themeMode == ThemeMode.light,
                    icon: Icons.light_mode_outlined,
                    label: 'Terang',
                  ),
                  const SizedBox(width: 8),
                  _themeOptionTile(
                    context,
                    mode: ThemeMode.dark,
                    selected: settings.themeMode == ThemeMode.dark,
                    icon: Icons.dark_mode_outlined,
                    label: 'Gelap',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                switch (settings.themeMode) {
                  ThemeMode.system =>
                    'Tema otomatis mengikuti pengaturan Terang/Gelap di perangkatmu.',
                  ThemeMode.light =>
                    'Mode Terang (Warm Paper) aktif terus di perangkat ini.',
                  ThemeMode.dark =>
                    'Mode Gelap (Warm Charcoal) aktif terus di perangkat ini.',
                },
                style: TextStyle(fontSize: 12.5, color: c.mutedInk),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _themeOptionTile(
    BuildContext context, {
    required ThemeMode mode,
    required bool selected,
    required IconData icon,
    required String label,
  }) {
    final c = context.colors;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          AppHaptics.selection();
          context.read<AppSettingsCubit>().setThemeMode(mode);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? c.sageWash : c.canvas,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? c.primary : c.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? c.primary : c.mutedInk,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? c.primary : c.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferencesSection(
    BuildContext context,
    AppSettingsState settings,
  ) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Preferensi Aplikasi',
          subtitle: 'Atur bawaan saat mencatat tagihan & memindai struk',
        ),
        const SizedBox(height: 10),
        AppSurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: _settingsIconBox(context, Icons.payments_outlined),
                title: Text(
                  'Mata Uang Bawaan',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                subtitle: Text(
                  _currencyNames[settings.defaultCurrency] ??
                      settings.defaultCurrency,
                  style: TextStyle(fontSize: 12.5, color: c.mutedInk),
                ),
                trailing: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: settings.defaultCurrency,
                    dropdownColor: c.surface,
                    borderRadius: BorderRadius.circular(12),
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
                    ),
                    items: AppSettingsCubit.supportedCurrencies
                        .map(
                          (code) => DropdownMenuItem(
                            value: code,
                            child: Text(code),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        AppHaptics.selection();
                        context
                            .read<AppSettingsCubit>()
                            .setDefaultCurrency(val);
                      }
                    },
                  ),
                ),
              ),
              Divider(height: 1, color: c.border),
              SwitchListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                secondary: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.surfaceSubtle,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ScannerIcon(size: 19, color: c.primary),
                ),
                title: Text(
                  'Pindai Struk dengan AI (Gemini)',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                subtitle: Text(
                  settings.enableAiReceiptScan
                      ? 'Lebih akurat membaca struk. Matikan untuk memindai 100% lokal di perangkat.'
                      : 'Mode OCR Lokal aktif — foto struk tidak dikirim ke server AI.',
                  style: TextStyle(fontSize: 12.5, color: c.mutedInk),
                ),
                value: settings.enableAiReceiptScan,
                onChanged: (val) {
                  AppHaptics.selection();
                  context
                      .read<AppSettingsCubit>()
                      .setEnableAiReceiptScan(val);
                },
              ),
              Divider(height: 1, color: c.border),
              SwitchListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                secondary:
                    _settingsIconBox(context, Icons.notifications_outlined),
                title: Text(
                  'Banner Notifikasi Dalam Aplikasi',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                subtitle: Text(
                  'Tampilkan banner singkat saat ada tagihan atau pembayaran baru. Kotak Masuk tetap aktif.',
                  style: TextStyle(fontSize: 12.5, color: c.mutedInk),
                ),
                value: settings.enableInAppBanner,
                onChanged: (val) {
                  AppHaptics.selection();
                  context.read<AppSettingsCubit>().setEnableInAppBanner(val);
                },
              ),
              if (!kIsWeb) ...[
                Divider(height: 1, color: c.border),
                SwitchListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  secondary: _settingsIconBox(context, Icons.vibration_rounded),
                  title: Text(
                    'Getaran Sentuh (Haptic)',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                  subtitle: Text(
                    'Umpan balik getar halus saat menekan tombol penting.',
                    style: TextStyle(fontSize: 12.5, color: c.mutedInk),
                  ),
                  value: settings.enableHaptics,
                  onChanged: (val) {
                    context.read<AppSettingsCubit>().setEnableHaptics(val);
                    if (val) AppHaptics.selection();
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegalAndHelpSection(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Privasi, Hukum & Bantuan',
          subtitle: 'Transparansi data, ketentuan layanan, dan informasi versi',
        ),
        const SizedBox(height: 10),
        AppSurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _navTile(
                context,
                icon: Icons.privacy_tip_outlined,
                title: 'Kebijakan Privasi',
                subtitle: 'Cara data akun, rekening & foto struk dikelola',
                onTap: () => context.push('/legal/privacy'),
              ),
              Divider(height: 1, color: c.border),
              _navTile(
                context,
                icon: Icons.description_outlined,
                title: 'Syarat & Ketentuan',
                subtitle: 'Ketentuan penggunaan layanan BagiTigaKan',
                onTap: () => context.push('/legal/terms'),
              ),
              Divider(height: 1, color: c.border),
              _navTile(
                context,
                icon: Icons.menu_book_outlined,
                title: 'Lihat Ulang Panduan Awal',
                subtitle: 'Ringkasan cara kerja patungan & Utang Bareng',
                onTap: () => context.push('/onboarding'),
              ),
              Divider(height: 1, color: c.border),
              _navTile(
                context,
                icon: Icons.article_outlined,
                title: 'Lisensi Open-Source',
                subtitle: 'Daftar pustaka Flutter & pihak ketiga',
                onTap: () {
                  showLicensePage(
                    context: context,
                    applicationName: 'BagiTigaKan',
                    applicationVersion: '0.9.2 (build 4)',
                    applicationIcon: const Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 8),
                      child: BagiTigaKanLogo(size: 48),
                    ),
                    applicationLegalese: '© 2026 BagiTigaKan',
                  );
                },
              ),
              if (kDebugMode) ...[
                Divider(height: 1, color: c.border),
                _navTile(
                  context,
                  icon: Icons.code_rounded,
                  title: 'Bukti Kode & Arsitektur',
                  subtitle: 'Khusus mode pengembangan (debug)',
                  onTap: () => context.push('/code-showcase'),
                ),
              ],
              Divider(height: 1, color: c.border),
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: const BagiTigaKanLogo(size: 36),
                title: Text(
                  'Tentang BagiTigaKan',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                ),
                subtitle: Text(
                  FirebaseAppConfig.useEmulator
                      ? 'Versi 0.10.0 (build 5) · Mode Emulator Lokal (${FirebaseAppConfig.emulatorHost})'
                      : 'Versi 0.10.0 (build 5) · Terhubung ke Firebase Cloud',
                  style: TextStyle(fontSize: 12.5, color: c.mutedInk),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccountZoneSection(BuildContext context, AppUser user) {
    final c = context.colors;
    return AppSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: c.statusRejected,
              side: BorderSide(color: c.border),
            ),
            onPressed: () => _showSignOutDialog(context),
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Keluar dari Akun'),
          ),
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: c.mutedInk,
            ),
            onPressed: () => _showDeleteAccountDialog(context, user),
            child: const Text(
              'Hapus Akun Permanen',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsIconBox(BuildContext context, IconData icon) {
    final c = context.colors;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 19, color: c.ink),
    );
  }

  Widget _navTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final c = context.colors;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: _settingsIconBox(context, icon),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: c.ink,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12.5, color: c.mutedInk),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: c.subtleInk),
      onTap: onTap,
    );
  }

  Future<void> _triggerPasswordReset(
    BuildContext context,
    String email,
  ) async {
    setState(() => _sendingReset = true);
    final err = await context.read<AuthCubit>().sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() => _sendingReset = false);
    final c = context.colors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ?? 'Tautan atur ulang kata sandi sudah dikirim ke $email.',
        ),
        backgroundColor: err != null ? c.statusRejected : c.primaryButton,
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context, AppUser activeUser) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: activeUser.fullName);
    final paymentCtrl = TextEditingController(text: activeUser.paymentInfo);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profil & Info Rekening'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                validator: validateFullName,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: paymentCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Rekening / E-Wallet (Opsional)',
                  hintText: 'Contoh: BCA 1234567890 a.n. Andi',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final newName = nameCtrl.text.trim();
              final newPayment = paymentCtrl.text.trim();
              Navigator.pop(ctx);
              AppHaptics.light();
              final err = await context.read<AuthCubit>().updateProfile(
                    fullName: newName,
                    paymentInfo: newPayment,
                  );
              if (!context.mounted) return;
              final c = context.colors;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    err ?? 'Profil & info tujuan transfer tersimpan.',
                  ),
                  backgroundColor:
                      err != null ? c.statusRejected : c.primaryButton,
                ),
              );
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showSignOutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text(
          'Kamu bisa masuk kembali kapan saja dengan akun yang sama. Semua data grupmu tetap aman tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.statusRejected,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AuthCubit>().signOut();
              if (context.mounted) context.go('/login');
            },
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  void _showDeleteAccountDialog(BuildContext context, AppUser activeUser) {
    bool isDeleting = false;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Hapus Akun Permanen?'),
          content: Text(
            'Akun ${activeUser.email} dan profilmu akan dihapus permanen dan tidak bisa dikembalikan.\n\n'
            'Pastikan seluruh tagihan sudah selesai dan grup yang kamu kelola telah dihapus.',
          ),
          actions: [
            TextButton(
              onPressed: isDeleting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: context.colors.statusRejected,
              ),
              onPressed: isDeleting
                  ? null
                  : () async {
                      setDialogState(() => isDeleting = true);
                      final err =
                          await context.read<AuthCubit>().deleteAccount();
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!context.mounted) return;
                      final c = context.colors;
                      if (err != null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err),
                            backgroundColor: c.statusRejected,
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'Akunmu sudah dihapus permanen.',
                            ),
                            backgroundColor: c.primaryButton,
                          ),
                        );
                        context.go('/login');
                      }
                    },
              child: Text(isDeleting ? 'Menghapus...' : 'Hapus Akun'),
            ),
          ],
        ),
      ),
    );
  }
}
