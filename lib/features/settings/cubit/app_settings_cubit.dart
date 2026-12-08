import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/app_components.dart';

// ============================================================================
// APP SETTINGS CUBIT — TEMA, MATA UANG BAWAAN, AI OCR, NOTIFIKASI & HAPTIC
// Disimpan secara lokal di SharedPreferences agar langsung aktif sejak awal
// aplikasi dibuka tanpa kedipan warna (no white flash).
// ============================================================================

class AppSettingsState {
  final ThemeMode themeMode;
  final String defaultCurrency;
  final bool enableAiReceiptScan;
  final bool enableInAppBanner;
  final bool enableHaptics;

  const AppSettingsState({
    this.themeMode = ThemeMode.system,
    this.defaultCurrency = 'IDR',
    this.enableAiReceiptScan = true,
    this.enableInAppBanner = true,
    this.enableHaptics = true,
  });

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    String? defaultCurrency,
    bool? enableAiReceiptScan,
    bool? enableInAppBanner,
    bool? enableHaptics,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      defaultCurrency: defaultCurrency ?? this.defaultCurrency,
      enableAiReceiptScan: enableAiReceiptScan ?? this.enableAiReceiptScan,
      enableInAppBanner: enableInAppBanner ?? this.enableInAppBanner,
      enableHaptics: enableHaptics ?? this.enableHaptics,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AppSettingsState &&
            other.themeMode == themeMode &&
            other.defaultCurrency == defaultCurrency &&
            other.enableAiReceiptScan == enableAiReceiptScan &&
            other.enableInAppBanner == enableInAppBanner &&
            other.enableHaptics == enableHaptics);
  }

  @override
  int get hashCode => Object.hash(
        themeMode,
        defaultCurrency,
        enableAiReceiptScan,
        enableInAppBanner,
        enableHaptics,
      );
}

class AppSettingsCubit extends Cubit<AppSettingsState> {
  static const String _keyThemeMode = 'bagitigakan_theme_mode';
  static const String _keyDefaultCurrency = 'bagitigakan_default_currency';
  static const String _keyEnableAiReceipt = 'bagitigakan_enable_ai_receipt';
  static const String _keyEnableInAppBanner = 'bagitigakan_enable_inapp_banner';
  static const String _keyEnableHaptics = 'bagitigakan_enable_haptics';

  static const List<String> supportedCurrencies = [
    'IDR',
    'USD',
    'SGD',
    'EUR',
    'JPY',
    'MYR',
  ];

  AppSettingsCubit() : super(const AppSettingsState());

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawTheme = prefs.getString(_keyThemeMode) ?? 'system';
      final rawCurrency =
          (prefs.getString(_keyDefaultCurrency) ?? 'IDR').toUpperCase();
      final currency =
          supportedCurrencies.contains(rawCurrency) ? rawCurrency : 'IDR';
      final enableAi = prefs.getBool(_keyEnableAiReceipt) ?? true;
      final enableBanner = prefs.getBool(_keyEnableInAppBanner) ?? true;
      final enableHaptics = prefs.getBool(_keyEnableHaptics) ?? true;

      final loaded = AppSettingsState(
        themeMode: _parseThemeMode(rawTheme),
        defaultCurrency: currency,
        enableAiReceiptScan: enableAi,
        enableInAppBanner: enableBanner,
        enableHaptics: enableHaptics,
      );
      _applySideEffects(loaded);
      emit(loaded);
    } catch (_) {
      _applySideEffects(state);
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final updated = state.copyWith(themeMode: mode);
    emit(updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyThemeMode, _serializeThemeMode(mode));
    } catch (_) {}
  }

  Future<void> setDefaultCurrency(String currency) async {
    final normalized = currency.trim().toUpperCase();
    if (!supportedCurrencies.contains(normalized)) return;
    final updated = state.copyWith(defaultCurrency: normalized);
    emit(updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyDefaultCurrency, normalized);
    } catch (_) {}
  }

  Future<void> setEnableAiReceiptScan(bool enabled) async {
    final updated = state.copyWith(enableAiReceiptScan: enabled);
    emit(updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyEnableAiReceipt, enabled);
    } catch (_) {}
  }

  Future<void> setEnableInAppBanner(bool enabled) async {
    final updated = state.copyWith(enableInAppBanner: enabled);
    _applySideEffects(updated);
    emit(updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyEnableInAppBanner, enabled);
    } catch (_) {}
  }

  Future<void> setEnableHaptics(bool enabled) async {
    final updated = state.copyWith(enableHaptics: enabled);
    _applySideEffects(updated);
    emit(updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyEnableHaptics, enabled);
    } catch (_) {}
  }

  void _applySideEffects(AppSettingsState settings) {
    AppHaptics.enabled = settings.enableHaptics;
    NotificationService.instance.bannersEnabled = settings.enableInAppBanner;
  }

  static ThemeMode _parseThemeMode(String raw) {
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static String _serializeThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }
}
