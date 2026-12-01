import 'package:flutter/material.dart';

// ============================================================================
// BAGITIGAKAN DESIGN SYSTEM — "WARM PAPER UTILITY"
// Tenang, terang, presisi angka (tabular figures), minim ornamen.
// Skala radius disiplin: 8 (tag), 12 (input/tombol), 16 (kartu), 20 (sheet).
// ============================================================================

class AppTypography {
  static const String fontFamily = 'PlusJakartaSans';

  /// Gaya angka finansial (Rp / mata uang asing) dengan `tabularFigures`
  /// agar digit selalu sejajar vertikal dan mudah dibandingkan.
  static TextStyle money({
    double fontSize = 15,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppTheme.darkSlate,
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

class AppTheme {
  // Palet inti — kertas hangat bersih + tinta arang + hijau hutan yang tenang
  static const Color primaryEmerald = Color(0xFF145C46); // Forest Green Primer
  static const Color secondaryTeal = Color(0xFF1E7359); // Hover / Aksen Sekunder
  static const Color darkSlate = Color(0xFF141917); // Tinta Utama
  static const Color surfaceLight = Color(0xFFF6F5F1); // Kanvas Kertas Hangat

  // Permukaan & netral
  static const Color warmCream = Color(0xFFF6F5F1);
  static const Color warmSand = Color(0xFFEEECE5);
  static const Color paperWhite = Color(0xFFFFFFFF);
  static const Color softBorder = Color(0xFFE5E2DA);
  static const Color mutedInk = Color(0xFF606863);
  static const Color subtleInk = Color(0xFF8C948F);
  static const Color deepForest = Color(0xFF103E30);

  // Warna semantik (hanya digunakan bila membawa makna status finansial)
  static const Color terracotta = Color(0xFFC9492C); // Harus dibayar / keluar
  static const Color honeyAmber = Color(0xFFB66A0D); // Menunggu dicek
  static const Color sageWash = Color(0xFFE9F3EE); // Latar positif halus
  static const Color apricotWash = Color(0xFFFCEEE9); // Latar tagihan halus
  static const Color butterWash = Color(0xFFFCF4E2); // Latar pending halus
  static const Color lavenderWash = Color(0xFFF0EEF8);
  static const Color skyWash = Color(0xFFEAF2F8);

  // Status pembayaran
  static const Color statusUnpaid = Color(0xFFC9492C);
  static const Color statusPending = Color(0xFFB66A0D);
  static const Color statusPaid = Color(0xFF145C46);
  static const Color statusRejected = Color(0xFFB83227);

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryEmerald,
      primary: primaryEmerald,
      secondary: secondaryTeal,
      tertiary: terracotta,
      surface: paperWhite,
      error: statusRejected,
      brightness: Brightness.light,
    );

    const baseTextTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.9,
        height: 1.15,
        color: darkSlate,
      ),
      headlineMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.2,
        color: darkSlate,
      ),
      titleLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: darkSlate,
      ),
      titleMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: darkSlate,
      ),
      bodyLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: darkSlate,
      ),
      bodyMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: darkSlate,
      ),
      bodySmall: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: mutedInk,
      ),
      labelLarge: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: darkSlate,
      ),
      labelMedium: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: mutedInk,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppTypography.fontFamily,
      textTheme: baseTextTheme,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: warmCream,
      appBarTheme: const AppBarTheme(
        backgroundColor: warmCream,
        surfaceTintColor: Colors.transparent,
        foregroundColor: darkSlate,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: softBorder,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: darkSlate,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: softBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: paperWhite,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: softBorder),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: paperWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: darkSlate,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: paperWhite,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paperWhite,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: subtleInk,
          fontSize: 14,
          fontWeight: FontWeight.w400,
        ),
        labelStyle: const TextStyle(
          fontFamily: AppTypography.fontFamily,
          color: mutedInk,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: softBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: softBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryEmerald, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: statusRejected, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: statusRejected, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryEmerald,
          foregroundColor: Colors.white,
          disabledBackgroundColor: warmSand,
          disabledForegroundColor: subtleInk,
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
          foregroundColor: darkSlate,
          backgroundColor: paperWhite,
          side: const BorderSide(color: softBorder, width: 1.2),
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
          foregroundColor: primaryEmerald,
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
        backgroundColor: primaryEmerald,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: darkSlate,
        unselectedLabelColor: mutedInk,
        indicatorColor: primaryEmerald,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: softBorder,
        labelStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: AppTypography.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: darkSlate,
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
