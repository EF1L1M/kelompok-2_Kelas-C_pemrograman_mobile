import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../cubit/auth_cubit.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  static const List<({String title, String desc})> _slides = [
    (
      title: 'Pindai struk, kurs otomatis ke Rupiah.',
      desc:
          'Foto struk makan bareng atau belanja luar negeri. Item, pajak, dan konversi kurs langsung terisi tanpa hitung manual.',
    ),
    (
      title: 'Bagi sesuai pesanan, bukan pukul rata.',
      desc:
          'Tandai siapa pesan apa. Pajak, biaya layanan, dan diskon otomatis terbagi proporsional tanpa selisih Rp 1 pun.',
    ),
    (
      title: 'Pantau pelunasan tanpa rasa canggung.',
      desc:
          'Lihat saldo harus dibayar dan harus diterima secara langsung, bayar lunas atau sebagian, lalu tandai selesai dalam satu ketukan.',
    ),
  ];

  void _finishOnboarding() {
    AppHaptics.light();
    context.read<AuthCubit>().completeOnboarding();
    context.go('/login');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.warmCream,
      body: DesktopAuthSplitShell(
        formChild: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          BagiTigaKanLogo(size: 32),
                          SizedBox(width: 10),
                          BagiTigaKanWordmark(fontSize: 18),
                        ],
                      ),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: const Text('Lewati'),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _slides.length,
                      onPageChanged: (idx) =>
                          setState(() => _currentPage = idx),
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildPreviewCard(index),
                            const SizedBox(height: 32),
                            Text(
                              slide.title,
                              style: const TextStyle(
                                fontSize: 24,
                                height: 1.22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                                color: AppTheme.darkSlate,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.desc,
                              style: const TextStyle(
                                fontSize: 14.5,
                                color: AppTheme.mutedInk,
                                height: 1.55,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Row(
                    children: [
                      Row(
                        children: List.generate(
                          _slides.length,
                          (i) => AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.only(right: 6),
                            width: _currentPage == i ? 24 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: _currentPage == i
                                  ? AppTheme.primaryEmerald
                                  : AppTheme.softBorder,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: () {
                          AppHaptics.selection();
                          if (_currentPage < _slides.length - 1) {
                            _controller.nextPage(
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                            );
                          } else {
                            _finishOnboarding();
                          }
                        },
                        child: Text(
                          _currentPage == _slides.length - 1
                              ? 'Mulai Sekarang'
                              : 'Lanjut',
                        ),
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
    );
  }

  /// Pratinjau UI produk nyata — menggantikan ilustrasi blob/ikon generik.
  Widget _buildPreviewCard(int index) {
    return switch (index) {
      0 => AppSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  ScannerIcon(
                    size: 18,
                    color: AppTheme.primaryEmerald,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Hasil Pindai Struk',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryEmerald,
                    ),
                  ),
                  Spacer(),
                  StatusTag(
                    label: 'USD → IDR',
                    backgroundColor: AppTheme.warmSand,
                    foregroundColor: AppTheme.darkSlate,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _previewLine('Kopi Susu Gula Aren ×2', 'Rp 44.000'),
              const SizedBox(height: 8),
              _previewLine('Croissant Almond', 'Rp 32.000'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: DashedDivider(),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Tagihan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                  Text(
                    'Rp 83.600',
                    style: AppTypography.money(
                      fontSize: 16,
                      color: AppTheme.darkSlate,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      1 => AppSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Text(
                    'Pembagian Proporsional',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.darkSlate,
                    ),
                  ),
                  Spacer(),
                  StatusTag(
                    label: 'Selisih Rp 0',
                    backgroundColor: AppTheme.sageWash,
                    foregroundColor: AppTheme.primaryEmerald,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _previewPerson('AP', 'Andi Pratama', 'Rp 48.400', 'Yang Bayar Dulu'),
              const SizedBox(height: 10),
              _previewPerson('BS', 'Budi Santoso', 'Rp 35.200', 'Termasuk PB1 10%'),
            ],
          ),
        ),
      _ => AppSurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Status Pelunasan Grup',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.darkSlate,
                ),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  UserAvatar(initials: 'CL', photoUrl: '', radius: 17),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Citra Lestari',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  StatusTag(
                    label: 'Lunas',
                    backgroundColor: AppTheme.sageWash,
                    foregroundColor: AppTheme.primaryEmerald,
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Divider(),
              ),
              Row(
                children: [
                  const UserAvatar(initials: 'BS', photoUrl: '', radius: 17),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Budi Santoso',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Rp 35.200 · QRIS',
                          style: AppTypography.money(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const StatusTag(
                    label: 'Menunggu Dicek',
                    backgroundColor: AppTheme.butterWash,
                    foregroundColor: AppTheme.honeyAmber,
                  ),
                ],
              ),
            ],
          ),
        ),
    };
  }

  Widget _previewLine(String name, String price) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          name,
          style: const TextStyle(fontSize: 13.5, color: AppTheme.darkSlate),
        ),
        Text(
          price,
          style: AppTypography.money(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.darkSlate,
          ),
        ),
      ],
    );
  }

  Widget _previewPerson(
    String initials,
    String name,
    String amount,
    String note,
  ) {
    return Row(
      children: [
        UserAvatar(initials: initials, photoUrl: '', radius: 17),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                note,
                style: const TextStyle(fontSize: 11.5, color: AppTheme.mutedInk),
              ),
            ],
          ),
        ),
        Text(
          amount,
          style: AppTypography.money(
            fontSize: 14,
            color: AppTheme.primaryEmerald,
          ),
        ),
      ],
    );
  }
}
