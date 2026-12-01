import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

// ============================================================================
// BAGITIGAKAN CORE UI COMPONENTS — "WARM PAPER UTILITY"
// Komponen bersih, terukur, minim ornamen, dan konsisten di seluruh layar.
// ============================================================================

/// Helper getaran halus (haptic) yang aman dipanggil di Mobile & Web.
class AppHaptics {
  static void selection() {
    if (!kIsWeb) HapticFeedback.selectionClick();
  }

  static void light() {
    if (!kIsWeb) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (!kIsWeb) HapticFeedback.mediumImpact();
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
    final baseColor = onDark ? Colors.white : AppTheme.darkSlate;
    final accentColor =
        onDark ? const Color(0xFF9DE6C5) : AppTheme.primaryEmerald;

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

/// Kartu permukaan standar: putih bersih, border 1px, radius 16 simetris.
class AppSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = AppTheme.paperWhite,
    this.borderColor = AppTheme.softBorder,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: borderColor),
      ),
      child: child,
    );

    if (onTap == null) {
      return Material(
        color: color,
        borderRadius: borderRadius,
        child: content,
      );
    }

    return Material(
      color: color,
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.25,
                  color: AppTheme.darkSlate,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.mutedInk,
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
    final bg = backgroundColor ?? AppTheme.warmSand;
    final fg = foregroundColor ?? AppTheme.darkSlate;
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
          border: Border.all(color: AppTheme.softBorder, width: 1),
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

/// Garis perforasi tipis — digunakan khusus pada rincian struk/tagihan.
class DashedDivider extends StatelessWidget {
  final Color color;
  final double height;
  final double dashWidth;
  final double dashSpace;

  const DashedDivider({
    super.key,
    this.color = AppTheme.softBorder,
    this.height = 1,
    this.dashWidth = 5,
    this.dashSpace = 4,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.constrainWidth();
        if (!totalWidth.isFinite || totalWidth <= 0) {
          return Divider(height: height, color: color);
        }
        final count = (totalWidth / (dashWidth + dashSpace)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            math.max(1, count),
            (_) => SizedBox(
              width: dashWidth,
              height: height,
              child: DecoratedBox(decoration: BoxDecoration(color: color)),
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
  final Color color;
  final Color trackColor;
  final String centerText;

  const CircularProgressRing({
    super.key,
    required this.progress,
    this.size = 52,
    this.color = AppTheme.primaryEmerald,
    this.trackColor = AppTheme.warmSand,
    required this.centerText,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ThinRingPainter(
          progress: progress.clamp(0.0, 1.0),
          color: color,
          trackColor: trackColor,
        ),
        child: Center(
          child: Text(
            centerText,
            style: AppTypography.money(
              fontSize: size * 0.25,
              fontWeight: FontWeight.w700,
              color: AppTheme.darkSlate,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.warmSand,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 24, color: AppTheme.mutedInk),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.darkSlate,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.mutedInk,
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          AppTheme.warmSand,
          const Color(0xFFE5E2DA),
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
