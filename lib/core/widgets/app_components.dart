import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

// ============================================================================
// BAGITIGAKAN CORE UI COMPONENTS — "WARM PAPER UTILITY"
// Komponen bersih, terukur, minim ornamen, dan konsisten di seluruh layar.
// ============================================================================

/// ScrollBehavior global agar horizontal list (chip filter, mata uang, kartu
/// Perlu Perhatian) bisa di-drag dengan mouse & trackpad di Web/Windows.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

/// Helper SnackBar terpusat dengan warna adaptif Light/Dark, ikon semantik,
/// dan dukungan tombol aksi (misalnya Urungkan / Undo).
class AppFeedback {
  static void showSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
    bool isNeutral = false,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final c = context.colors;
    final Color bgColor = isError
        ? c.statusRejected
        : (isNeutral
            ? (context.isDark ? c.surfaceSubtle : c.ink)
            : c.primaryButton);
    final Color fgColor =
        isNeutral && context.isDark ? c.ink : Colors.white;
    final IconData icon = isError
        ? Icons.error_outline_rounded
        : (isNeutral
            ? Icons.info_outline_rounded
            : Icons.check_circle_outline_rounded);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Row(
          children: [
            Icon(icon, size: 18, color: fgColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: fgColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: isNeutral && context.isDark
                    ? c.primary
                    : const Color(0xFFBDF2D9),
                onPressed: onAction,
              )
            : null,
      ),
    );
  }
}

/// Helper breakpoint responsif agar layout penuh & proporsional di Windows/Web
/// sekaligus tetap nyaman di layar HP.
class ResponsiveLayout {
  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 900;

  static bool isWideDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1280;

  static double horizontalPadding(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w >= 1280) return 36;
    if (w >= 900) return 28;
    return 18;
  }

  /// Faktor skala tinggi kartu yang aman terhadap pengaturan ukuran teks OS.
  static double cardTextScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);
}

/// Ikon pemindai struk berbasis vektor (CustomPaint) — tidak bergantung pada
/// glyph font ikon tertentu sehingga selalu tampil tajam di Android, Web & Windows.
class ScannerIcon extends StatelessWidget {
  final double size;
  final Color? color;

  const ScannerIcon({
    super.key,
    this.size = 20,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? context.colors.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _ScannerIconPainter(resolvedColor),
      ),
    );
  }
}

class _ScannerIconPainter extends CustomPainter {
  final Color color;
  const _ScannerIconPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 4 sudut bingkai pindai
    final corners = Path()
      ..moveTo(3 * s, 8 * s)
      ..lineTo(3 * s, 5 * s)
      ..quadraticBezierTo(3 * s, 3 * s, 5 * s, 3 * s)
      ..lineTo(8 * s, 3 * s)
      ..moveTo(16 * s, 3 * s)
      ..lineTo(19 * s, 3 * s)
      ..quadraticBezierTo(21 * s, 3 * s, 21 * s, 5 * s)
      ..lineTo(21 * s, 8 * s)
      ..moveTo(21 * s, 16 * s)
      ..lineTo(21 * s, 19 * s)
      ..quadraticBezierTo(21 * s, 21 * s, 19 * s, 21 * s)
      ..lineTo(16 * s, 21 * s)
      ..moveTo(8 * s, 21 * s)
      ..lineTo(5 * s, 21 * s)
      ..quadraticBezierTo(3 * s, 21 * s, 3 * s, 19 * s)
      ..lineTo(3 * s, 16 * s);
    canvas.drawPath(corners, paint);

    // Garis pindai horizontal di tengah
    canvas.drawLine(Offset(6 * s, 12 * s), Offset(18 * s, 12 * s), paint);
  }

  @override
  bool shouldRepaint(covariant _ScannerIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Shell 2-kolom penuh untuk layar Auth di Windows/Desktop (>= 900px).
class DesktopAuthSplitShell extends StatelessWidget {
  final Widget formChild;
  final String headline;
  final String subheadline;

  const DesktopAuthSplitShell({
    super.key,
    required this.formChild,
    this.headline = 'Patungan bareng teman,\nadil sampai rupiah terakhir.',
    this.subheadline =
        'Pindai struk, bagi sesuai item pesanan, dan pantau pelunasan grup tanpa rasa canggung.',
  });

  @override
  Widget build(BuildContext context) {
    if (!ResponsiveLayout.isDesktop(context)) {
      return formChild;
    }

    final c = context.colors;
    return Row(
      children: [
        Expanded(
          flex: 5,
          child: Container(
            color: c.brandPanel,
            padding: const EdgeInsets.symmetric(horizontal: 52, vertical: 44),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    BagiTigaKanLogo(size: 38),
                    SizedBox(width: 12),
                    BagiTigaKanWordmark(fontSize: 22, onDark: true),
                  ],
                ),
                const Spacer(),
                Text(
                  headline,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.9,
                    height: 1.18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  subheadline,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.55,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
                const SizedBox(height: 32),
                _brandFeatureRow(
                  Icons.photo_camera_rounded,
                  'Pindai struk otomatis & konversi kurs ke Rupiah',
                ),
                const SizedBox(height: 14),
                _brandFeatureRow(
                  Icons.pie_chart_outline_rounded,
                  'Bagi pajak, layanan & diskon proporsional tanpa selisih Rp 0',
                ),
                const SizedBox(height: 14),
                _brandFeatureRow(
                  Icons.account_balance_wallet_outlined,
                  'Catat pembayaran lunas atau cicilan lewat Utang Bareng',
                ),
                const Spacer(),
                Text(
                  'BagiTigaKan · Smart Split-Bill',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 6,
          child: Container(
            color: c.canvas,
            child: Center(child: formChild),
          ),
        ),
      ],
    );
  }

  Widget _brandFeatureRow(IconData icon, String text) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 18, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ),
      ],
    );
  }
}

/// Helper getaran halus (haptic) yang aman dipanggil di Mobile & Web.
class AppHaptics {
  static bool enabled = true;

  static void selection() {
    if (!kIsWeb && enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (!kIsWeb && enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (!kIsWeb && enabled) HapticFeedback.mediumImpact();
  }
}

/// Logo merek BagiTigaKan — tanda bagi (÷) dengan 3 pil horizontal.
class BagiTigaKanLogo extends StatelessWidget {
  final double size;

  const BagiTigaKanLogo({
    super.key,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: const _BagiTigaKanLogoPainter(),
      ),
    );
  }
}

class _BagiTigaKanLogoPainter extends CustomPainter {
  const _BagiTigaKanLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100.0;

    // Latar squircle Forest Green solid
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Radius.circular(26 * s),
      ),
      Paint()..color = AppTheme.primaryEmerald,
    );

    // Titik atas (krem hangat)
    canvas.drawCircle(
      Offset(50 * s, 27 * s),
      9.5 * s,
      Paint()..color = const Color(0xFFF3C969),
    );

    // Tiga pil horizontal di tengah ("Bagi Tiga")
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(18 * s, 43 * s, 18 * s, 14 * s),
        Radius.circular(7 * s),
      ),
      Paint()..color = const Color(0xFF8BE0BE),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(41 * s, 43 * s, 18 * s, 14 * s),
        Radius.circular(7 * s),
      ),
      Paint()..color = const Color(0xFFC3F0DC),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(64 * s, 43 * s, 18 * s, 14 * s),
        Radius.circular(7 * s),
      ),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // Titik bawah (terakota)
    canvas.drawCircle(
      Offset(50 * s, 73 * s),
      9.5 * s,
      Paint()..color = const Color(0xFFE37859),
    );
  }

  @override
  bool shouldRepaint(covariant _BagiTigaKanLogoPainter oldDelegate) => false;
}

/// Wordmark tipografi bersih "BagiTigaKan" tanpa sintaks kode.
class BagiTigaKanWordmark extends StatelessWidget {
  final double fontSize;
  final bool onDark;

  const BagiTigaKanWordmark({
    super.key,
    this.fontSize = 20,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final baseColor = onDark ? Colors.white : c.ink;
    final accentColor = onDark ? const Color(0xFF9DE6C5) : c.primary;

    return Text.rich(
      TextSpan(
        style: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          height: 1.05,
          color: baseColor,
        ),
        children: [
          const TextSpan(text: 'Bagi'),
          TextSpan(text: 'Tiga', style: TextStyle(color: accentColor)),
          const TextSpan(text: 'Kan'),
        ],
      ),
    );
  }
}

/// Kartu permukaan standar: adaptif Terang/Gelap, border 1px, radius 16 simetris.
class AppSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolvedColor = color ?? c.surface;
    final resolvedBorder = borderColor ?? c.border;
    final borderRadius = BorderRadius.circular(radius);
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: resolvedBorder),
      ),
      child: child,
    );

    if (onTap == null) {
      return Material(
        color: resolvedColor,
        borderRadius: borderRadius,
        child: content,
      );
    }

    return Material(
      color: resolvedColor,
      borderRadius: borderRadius,
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Tag status kecil (radius 8, bobot w600) — warna hanya untuk makna semantik.
class StatusTag extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  const StatusTag({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: foregroundColor,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Header seksi yang tenang dan terstruktur.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.25,
                  color: c.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.mutedInk,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Avatar pengguna bersih: menampilkan foto profil (Google) jika ada,
/// fallback ke inisial netral hangat (tanpa warna pelangi acak).
class UserAvatar extends StatelessWidget {
  final String initials;
  final String photoUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? fontSize;

  const UserAvatar({
    super.key,
    required this.initials,
    required this.photoUrl,
    this.radius = 20,
    this.backgroundColor,
    this.foregroundColor,
    this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = backgroundColor ?? c.surfaceSubtle;
    final fg = foregroundColor ?? c.ink;
    final trimmedUrl = photoUrl.trim();
    final fallback = Text(
      initials,
      style: TextStyle(
        color: fg,
        fontWeight: FontWeight.w700,
        fontSize: fontSize ?? (radius * 0.62),
        letterSpacing: -0.2,
      ),
    );

    if (trimmedUrl.isEmpty) {
      return Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: c.border, width: 1),
        ),
        alignment: Alignment.center,
        child: fallback,
      );
    }

    final size = radius * 2;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: bg,
        alignment: Alignment.center,
        child: Image.network(
          trimmedUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }
}

/// Data ringkas item untuk [AvatarStack].
class AvatarStackItem {
  final String initials;
  final String photoUrl;
  final String? tooltip;

  const AvatarStackItem({
    required this.initials,
    required this.photoUrl,
    this.tooltip,
  });
}

/// Tumpukan avatar melingkar rapi dengan batas maksimum & indikator `+N`.
class AvatarStack extends StatelessWidget {
  final List<AvatarStackItem> items;
  final int maxVisible;
  final double radius;

  const AvatarStack({
    super.key,
    required this.items,
    this.maxVisible = 4,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    final visible = items.take(maxVisible).toList();
    final extraCount = items.length - visible.length;
    final double diameter = radius * 2;
    final double overlap = radius * 0.65;
    final int totalSlots = visible.length + (extraCount > 0 ? 1 : 0);
    final double totalWidth =
        diameter + math.max(0, totalSlots - 1) * (diameter - overlap);

    return SizedBox(
      width: totalWidth,
      height: diameter + 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int i = 0; i < visible.length; i++)
            Positioned(
              left: i * (diameter - overlap),
              top: 1,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.surface, width: 1.8),
                ),
                child: UserAvatar(
                  initials: visible[i].initials,
                  photoUrl: visible[i].photoUrl,
                  radius: radius - 1,
                  fontSize: (radius - 1) * 0.68,
                ),
              ),
            ),
          if (extraCount > 0)
            Positioned(
              left: visible.length * (diameter - overlap),
              top: 1,
              child: Container(
                width: diameter,
                height: diameter,
                decoration: BoxDecoration(
                  color: c.sageWash,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.surface, width: 1.8),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$extraCount',
                  style: TextStyle(
                    fontSize: radius * 0.62,
                    fontWeight: FontWeight.w700,
                    color: c.primary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Garis perforasi tipis — digunakan khusus pada rincian struk/tagihan.
class DashedDivider extends StatelessWidget {
  final Color? color;
  final double height;
  final double dashWidth;
  final double dashSpace;

  const DashedDivider({
    super.key,
    this.color,
    this.height = 1,
    this.dashWidth = 5,
    this.dashSpace = 4,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? context.colors.border;
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.constrainWidth();
        if (!totalWidth.isFinite || totalWidth <= 0) {
          return Divider(height: height, color: resolvedColor);
        }
        final count = (totalWidth / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            math.max(1, count),
            (_) => SizedBox(
              width: dashWidth,
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(color: resolvedColor),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Cincin progres tipis untuk rasio pelunasan di halaman Rincian Tagihan.
class CircularProgressRing extends StatelessWidget {
  final double progress;
  final double size;
  final Color? color;
  final Color? trackColor;
  final String centerText;

  const CircularProgressRing({
    super.key,
    required this.progress,
    this.size = 52,
    this.color,
    this.trackColor,
    required this.centerText,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final targetProgress = progress.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: targetProgress),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
        builder: (context, animatedProgress, child) => CustomPaint(
          painter: _ThinRingPainter(
            progress: animatedProgress,
            color: color ?? c.primary,
            trackColor: trackColor ?? c.surfaceSubtle,
          ),
          child: child,
        ),
        child: Center(
          child: Text(
            centerText,
            style: AppTypography.money(
              fontSize: size * 0.25,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _ThinRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;

  const _ThinRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 3.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ThinRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Tampilan kosong minimalis dan jelas.
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 24, color: c.mutedInk),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: c.mutedInk,
              height: 1.45,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Kotak skeleton halus pengganti spinner polos saat data pertama dimuat.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 10,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          c.surfaceSubtle,
          c.border,
          _controller.value,
        );
        return Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Daftar placeholder kartu skeleton untuk layar list.
class SkeletonCardList extends StatelessWidget {
  final int count;
  final double cardHeight;

  const SkeletonCardList({
    super.key,
    this.count = 3,
    this.cardHeight = 84,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (i) => Padding(
          padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 12),
          child: SkeletonBox(height: cardHeight, radius: 16),
        ),
      ),
    );
  }
}
