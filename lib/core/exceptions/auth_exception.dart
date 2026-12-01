import 'dart:async';
import 'package:firebase_core/firebase_core.dart';

// ============================================================================
// ADVANCE DART: CUSTOM EXCEPTION
// Menangani error Firebase Auth, Cloud Firestore, dan otorisasi RBAC
// dengan pesan Bahasa Indonesia yang ramah & konsisten memakai "kamu" (NFR-04).
// ============================================================================

class AppAuthException implements Exception {
  final String code;
  final String message;

  const AppAuthException({
    required this.code,
    required this.message,
  });

  factory AppAuthException.fromFirebaseCode(String code) {
    return switch (code) {
      'user-not-found' => const AppAuthException(
          code: 'user-not-found',
          message: 'Akun dengan email ini belum terdaftar.',
        ),
      'wrong-password' || 'invalid-credential' => const AppAuthException(
          code: 'invalid-credential',
          message: 'Email atau kata sandi yang kamu masukkan salah.',
        ),
      'email-already-in-use' => const AppAuthException(
          code: 'email-already-in-use',
          message: 'Email ini sudah terdaftar. Yuk langsung masuk atau pakai email lain.',
        ),
      'weak-password' => const AppAuthException(
          code: 'weak-password',
          message:
              'Kata sandi terlalu lemah. Pakai minimal 8 karakter dengan huruf besar, huruf kecil, dan angka.',
        ),
      'invalid-email' => const AppAuthException(
          code: 'invalid-email',
          message: 'Format alamat email belum valid.',
        ),
      'email-not-verified' => const AppAuthException(
          code: 'email-not-verified',
          message:
              'Email kamu belum terverifikasi. Buka tautan verifikasi di kotak masuk atau folder Spam dulu ya.',
        ),
      'user-disabled' => const AppAuthException(
          code: 'user-disabled',
          message: 'Akun ini sedang dinonaktifkan. Hubungi admin ya.',
        ),
      'too-many-requests' => const AppAuthException(
          code: 'too-many-requests',
          message:
              'Terlalu banyak percobaan. Tunggu sebentar lalu coba lagi ya.',
        ),
      'requires-recent-login' => const AppAuthException(
          code: 'requires-recent-login',
          message:
              'Demi keamanan, keluar lalu masuk ulang dulu sebelum menghapus akun ya.',
        ),
      'popup-closed-by-user' || 'cancelled-popup-request' => const AppAuthException(
          code: 'popup-closed-by-user',
          message: 'Proses masuk dengan Google dibatalkan.',
        ),
      'popup-blocked' => const AppAuthException(
          code: 'popup-blocked',
          message:
              'Jendela login Google diblokir browser. Izinkan pop-up lalu coba lagi ya.',
        ),
      'account-exists-with-different-credential' => const AppAuthException(
          code: 'account-exists-with-different-credential',
          message:
              'Email ini sudah terdaftar dengan cara masuk berbeda. Coba masuk pakai Email & Kata Sandi ya.',
        ),
      'network-request-failed' || 'unavailable' => const AppAuthException(
          code: 'network-request-failed',
          message:
              'Belum bisa terhubung ke server. Periksa koneksi internetmu lalu coba lagi.',
        ),
      'operation-not-allowed' => const AppAuthException(
          code: 'operation-not-allowed',
          message:
              'Metode masuk ini belum diaktifkan di pengaturan Firebase.',
        ),
      'permission-denied' || 'unauthorized-group' => const AppAuthException(
          code: 'permission-denied',
          message:
              'Akses ditolak: pastikan emailmu sudah terverifikasi dan kamu punya izin di grup ini.',
        ),
      _ => const AppAuthException(
          code: 'unknown',
          message: 'Terjadi kendala sementara. Coba lagi sebentar ya.',
        ),
    };
  }

  /// Mengubah error apa pun menjadi pesan ramah Bahasa Indonesia tanpa
  /// membocorkan teks teknis Dart/Firebase mentah ke layar pengguna.
  static String friendlyMessage(
    Object error, {
    String fallback = 'Terjadi kendala sementara. Coba lagi sebentar ya.',
  }) {
    if (error is AppAuthException) return error.message;
    if (error is FirebaseException) {
      return AppAuthException.fromFirebaseCode(error.code).message;
    }
    if (error is TimeoutException) {
      return 'Koneksi terlalu lambat. Periksa internetmu lalu coba lagi ya.';
    }
    if (error is FormatException && error.message.trim().isNotEmpty) {
      return error.message.trim();
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') ||
        raw.contains('network') ||
        raw.contains('failed host lookup') ||
        raw.contains('unavailable')) {
      return 'Belum bisa terhubung ke server. Periksa koneksi internetmu lalu coba lagi.';
    }
    if (raw.contains('permission-denied') || raw.contains('permission_denied')) {
      return AppAuthException.fromFirebaseCode('permission-denied').message;
    }
    return fallback;
  }

  @override
  String toString() => message;
}
