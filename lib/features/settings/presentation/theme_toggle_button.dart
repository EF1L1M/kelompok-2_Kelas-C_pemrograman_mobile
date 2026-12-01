import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_components.dart';
import '../cubit/app_settings_cubit.dart';

/// Tombol cepat 1-ketuk untuk berpindah Mode Terang ↔ Mode Gelap
/// di Beranda maupun layar Masuk/Daftar.
class ThemeQuickToggleButton extends StatelessWidget {
  final bool useCanvasBackground;

  const ThemeQuickToggleButton({
    super.key,
    this.useCanvasBackground = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDark;

    return IconButton(
      tooltip: isDark ? 'Ganti ke Mode Terang' : 'Ganti ke Mode Gelap',
      style: IconButton.styleFrom(
        backgroundColor: useCanvasBackground ? c.canvas : c.surface,
        foregroundColor: c.ink,
        side: BorderSide(color: c.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      onPressed: () {
        AppHaptics.selection();
        context.read<AppSettingsCubit>().setThemeMode(
              isDark ? ThemeMode.light : ThemeMode.dark,
            );
      },
      icon: Icon(
        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
        size: 20,
      ),
    );
  }
}
