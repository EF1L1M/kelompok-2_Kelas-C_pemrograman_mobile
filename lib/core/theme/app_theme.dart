import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ============================================================================
// BAGITIGAKAN DESIGN SYSTEM — "WARM PAPER UTILITY" & "WARM CHARCOAL UTILITY"
// Tenang, presisi angka (tabular figures), minim ornamen, adaptif Terang/Gelap.
// Skala radius disiplin: 8 (tag), 12 (input/tombol), 16 (kartu), 20 (sheet).
// ============================================================================

class AppTypography {
  static const String fontFamily = 'PlusJakartaSans';

  /// Gaya angka finansial (Rp / mata uang asing) dengan `tabularFigures`
  /// agar digit selalu sejajar vertikal dan mudah dibandingkan.
  /// Jika [color] tidak diisi, warna otomatis mengikuti teks tema aktif.
  static TextStyle money({
    double fontSize = 15,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double letterSpacing = -0.3,
    double? height,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

/// Palet warna adaptif (Light & Dark) yang diakses melalui `context.colors`.
class AppPalette extends ThemeExtension<AppPalette> {
  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color ink;
  final Color mutedInk;
  final Color subtleInk;
  final Color primary;
  final Color primaryButton;
  final Color secondary;
  final Color brandPanel;
  final Color statusPaid;
  final Color statusUnpaid;
  final Color statusPending;
  final Color statusRejected;
  final Color sageWash;
  final Color apricotWash;
  final Color butterWash;
  final Color lavenderWash;
  final Color skyWash;

  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.ink,
    required this.mutedInk,
    required this.subtleInk,
    required this.primary,
    required this.primaryButton,
    required this.secondary,
    required this.brandPanel,
    required this.statusPaid,
    required this.statusUnpaid,
    required this.statusPending,
    required this.statusRejected,
    required this.sageWash,
    required this.apricotWash,
    required this.butterWash,
    required this.lavenderWash,
    required this.skyWash,
  });

  static const AppPalette light = AppPalette(
    canvas: Color(0xFFF6F5F1),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEEECE5),
    border: Color(0xFFE5E2DA),
    ink: Color(0xFF141917),
    mutedInk: Color(0xFF606863),
    subtleInk: Color(0xFF8C948F),
    primary: Color(0xFF145C46),
    primaryButton: Color(0xFF145C46),
    secondary: Color(0xFF1E7359),
    brandPanel: Color(0xFF145C46),
    statusPaid: Color(0xFF145C46),
    statusUnpaid: Color(0xFFC9492C),
    statusPending: Color(0xFFB66A0D),
    statusRejected: Color(0xFFB83227),
    sageWash: Color(0xFFE9F3EE),
    apricotWash: Color(0xFFFCEEE9),
    butterWash: Color(0xFFFCF4E2),
    lavenderWash: Color(0xFFF0EEF8),
    skyWash: Color(0xFFEAF2F8),
  );

  static const AppPalette dark = AppPalette(
    canvas: Color(0xFF111413),
    surface: Color(0xFF191E1C),
    surfaceSubtle: Color(0xFF232927),
    border: Color(0xFF2C3431),
    ink: Color(0xFFECEEEB),
    mutedInk: Color(0xFF9EA7A2),
    subtleInk: Color(0xFF747E79),
    primary: Color(0xFF45C496),
    primaryButton: Color(0xFF1D7356),
    secondary: Color(0xFF34A47D),
    brandPanel: Color(0xFF0F261E),
    statusPaid: Color(0xFF45C496),
    statusUnpaid: Color(0xFFF07D63),
    statusPending: Color(0xFFE8A849),
    statusRejected: Color(0xFFF26B5E),
    sageWash: Color(0xFF162C24),
    apricotWash: Color(0xFF2F1B17),
    butterWash: Color(0xFF2E2414),
    lavenderWash: Color(0xFF221F30),
    skyWash: Color(0xFF172530),
  );

  Color get terracotta => statusUnpaid;
  Color get honeyAmber => statusPending;

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSubtle,
    Color? border,
    Color? ink,
    Color? mutedInk,
    Color? subtleInk,
    Color? primary,
    Color? primaryButton,
    Color? secondary,
    Color? brandPanel,
    Color? statusPaid,
    Color? statusUnpaid,
    Color? statusPending,
    Color? statusRejected,
    Color? sageWash,
    Color? apricotWash,
    Color? butterWash,
    Color? lavenderWash,
    Color? skyWash,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      ink: ink ?? this.ink,
      mutedInk: mutedInk ?? this.mutedInk,
      subtleInk: subtleInk ?? this.subtleInk,
      primary: primary ?? this.primary,
      primaryButton: primaryButton ?? this.primaryButton,
      secondary: secondary ?? this.secondary,
      brandPanel: brandPanel ?? this.brandPanel,
      statusPaid: statusPaid ?? this.statusPaid,
      statusUnpaid: statusUnpaid ?? this.statusUnpaid,
      statusPending: statusPending ?? this.statusPending,
      statusRejected: statusRejected ?? this.statusRejected,
      sageWash: sageWash ?? this.sageWash,
      apricotWash: apricotWash ?? this.apricotWash,
      butterWash: butterWash ?? this.butterWash,
      lavenderWash: lavenderWash ?? this.lavenderWash,
      skyWash: skyWash ?? this.skyWash,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mutedInk: Color.lerp(mutedInk, other.mutedInk, t)!,
      subtleInk: Color.lerp(subtleInk, other.subtleInk, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryButton: Color.lerp(primaryButton, other.primaryButton, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      brandPanel: Color.lerp(brandPanel, other.brandPanel, t)!,
      statusPaid: Color.lerp(statusPaid, other.statusPaid, t)!,
      statusUnpaid: Color.lerp(statusUnpaid, other.statusUnpaid, t)!,
      statusPending: Color.lerp(statusPending, other.statusPending, t)!,
      statusRejected: Color.lerp(statusRejected, other.statusRejected, t)!,
      sageWash: Color.lerp(sageWash, other.sageWash, t)!,
      apricotWash: Color.lerp(apricotWash, other.apricotWash, t)!,
      butterWash: Color.lerp(butterWash, other.butterWash, t)!,
      lavenderWash: Color.lerp(lavenderWash, other.lavenderWash, t)!,
      skyWash: Color.lerp(skyWash, other.skyWash, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppPalette get colors =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;

  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  // Konstanta inti (kompatibel untuk warna merek / non-konteks)
  static const Color primaryEmerald = Color(0xFF145C46); // Forest Green Primer
  static const Color secondaryTeal = Color(0xFF1E7359); // Hover / Aksen Sekunder
  static const Color darkSlate = Color(0xFF141917); // Tinta Utama Light
  static const Color surfaceLight = Color(0xFFF6F5F1); // Kanvas Kertas Hangat

  // Permukaan & netral (Mode Terang)
  static const Color warmCream = Color(0xFFF6F5F1);
  static const Color warmSand = Color(0xFFEEECE5);
  static const Color paperWhite = Color(0xFFFFFFFF);
  static const Color softBorder = Color(0xFFE5E2DA);
  static const Color mutedInk = Color(0xFF606863);
  static const Color subtleInk = Color(0xFF8C948F);
  static const Color deepForest = Color(0xFF103E30);

  // Warna semantik (Mode Terang)
  static const Color terracotta = Color(0xFFC9492C);
  static const Color honeyAmber = Color(0xFFB66A0D);
  static const Color sageWash = Color(0xFFE9F3EE);
  static const Color apricotWash = Color(0xFFFCEEE9);
  static const Color butterWash = Color(0xFFFCF4E2);
  static const Color lavenderWash = Color(0xFFF0EEF8);
  static const Color skyWash = Color(0xFFEAF2F8);

  // Status pembayaran (Mode Terang)
  static const Color statusUnpaid = Color(0xFFC9492C);
  static const Color statusPending = Color(0xFFB66A0D);
  static const Color statusPaid = Color(0xFF145C46);
  static const Color statusRejected = Color(0xFFB83227);

  static ThemeData get lightTheme => _buildTheme(
        palette: AppPalette.light,
        brightness: Brightness.light,
      );

  static ThemeData get darkTheme => _buildTheme(
        palette: AppPalette.dark,
        brightness: Brightness.dark,
      );

  static ThemeData _buildTheme({
    required AppPalette palette,
    required Brightness brightness,
  }) {
    final bool isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryEmerald,
      primary: palette.primary,
      onPrimary: isDark ? const Color(0xFF0A1B14) : Colors.white,
      secondary: palette.secondary,
      tertiary: palette.statusUnpaid,
      surface: palette.surface,
      onSurface: palette.ink,
      error: palette.statusRejected,
      brightness: brightness,
    );

    final baseTextTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        height: 1.15,
        color: palette.ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.2,
        color: palette.ink,
      ),
      titleLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: palette.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: palette.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: palette.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: palette.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: palette.mutedInk,
      ),
      labelLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: palette.ink,
      ),
      labelMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: palette.mutedInk,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTypography.fontFamily,
      textTheme: baseTextTheme,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: palette.ink,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: palette.border,
        centerTitle: false,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: isDark ? BorderSide(color: palette.border) : BorderSide.none,
        ),
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: palette.ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          height: 1.45,
          color: palette.mutedInk,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
        textStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          color: palette.ink,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.subtleInk,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: palette.mutedInk,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.statusRejected, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.statusRejected, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primaryButton,
          foregroundColor: Colors.white,
          disabledBackgroundColor: palette.surfaceSubtle,
          disabledForegroundColor: palette.subtleInk,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 14.5,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.ink,
          backgroundColor: palette.surface,
          side: BorderSide(color: palette.border, width: 1.2),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primaryButton,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return palette.mutedInk;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primaryButton;
          }
          return palette.surfaceSubtle;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return palette.border;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.primaryButton;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: BorderSide(color: palette.mutedInk, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: palette.ink,
        unselectedLabelColor: palette.mutedInk,
        indicatorColor: palette.primary,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: palette.border,
        labelStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF232927) : darkSlate,
        elevation: 2,
        contentTextStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
