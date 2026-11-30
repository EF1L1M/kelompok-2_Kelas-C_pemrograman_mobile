import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/exceptions/auth_exception.dart';
import '../../../models/erd_models.dart';
import '../../../repositories/auth_repository.dart';
import 'auth_state.dart';

// ============================================================================
// AUTH CUBIT (FIREBASE AUTH + EMAIL VERIFICATION GATE + GOOGLE SIGN-IN)
// Memantau Stream sesi Firebase Auth secara real-time, menahan akun yang belum
// memverifikasi email di /verify-email, dan menyediakan ChangeNotifier untuk
// GoRouter Auth Guard.
// ============================================================================

class AuthCubit extends Cubit<AuthState> with ChangeNotifier {
  final AuthRepository _authRepository;
  StreamSubscription<AuthSessionSnapshot>? _authSub;
  String? _pendingInviteCode;

  String? get pendingInviteCode => _pendingInviteCode;

  void setPendingInviteCode(String? code) {
    final trimmed = code?.trim().toUpperCase();
    _pendingInviteCode =
        (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  String? consumePendingInviteCode() {
    final code = _pendingInviteCode;
    _pendingInviteCode = null;
    return code;
  }

  AuthCubit(this._authRepository) : super(const AuthInitial()) {
    _authSub = _authRepository.authSessionChanges.listen(
      _emitFromSessionSnapshot,
      onError: (_) {
        emit(
          AuthUnauthenticated(
            showOnboardingFirst: !_authRepository.hasSeenOnboarding,
          ),
        );
        notifyListeners();
      },
    );
  }

  AppUser? get currentUser {
    final current = state;
    if (current is AuthAuthenticated) return current.user;
    return _authRepository.currentUser;
  }

  void _emitFromSessionSnapshot(AuthSessionSnapshot snapshot) {
    switch (snapshot) {
      case AuthSessionVerified(:final user):
        final current = state;
        if (current is! AuthAuthenticated ||
            current.user.uid != user.uid ||
            current.user.fullName != user.fullName ||
            current.user.paymentInfo != user.paymentInfo) {
          emit(
            AuthAuthenticated(
              user: user,
              fcmToken: _authRepository.getActiveFcmToken(user.uid),
            ),
          );
          notifyListeners();
        }
      case AuthSessionNeedsVerification(
          :final uid,
          :final email,
          :final fullName,
        ):
        final current = state;
        if (current is! AuthEmailUnverified ||
            current.uid != uid ||
            current.email != email ||
            current.fullName != fullName) {
          emit(
            AuthEmailUnverified(
              uid: uid,
              email: email,
              fullName: fullName,
            ),
          );
          notifyListeners();
        }
      case AuthSessionSignedOut():
        emit(
          AuthUnauthenticated(
            showOnboardingFirst: !_authRepository.hasSeenOnboarding,
          ),
        );
        notifyListeners();
    }
  }

  Future<void> completeOnboarding() async {
    await _authRepository.markOnboardingComplete();
    if (state is! AuthAuthenticated && state is! AuthEmailUnverified) {
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    emit(const AuthLoading('Masuk ke akun BagiTigaKan...'));
    try {
      final snapshot = await _authRepository.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      _emitFromSessionSnapshot(snapshot);
    } on AppAuthException catch (e) {
      emit(AuthError(e.message));
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    } catch (e) {
      emit(AuthError('Gagal masuk: $e'));
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() async {
    emit(const AuthLoading('Menghubungkan akun Google...'));
    try {
      final snapshot = await _authRepository.signInWithGoogle();
      _emitFromSessionSnapshot(snapshot);
    } on AppAuthException catch (e) {
      emit(AuthError(e.message));
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    } catch (e) {
      emit(AuthError('Gagal masuk dengan Google: $e'));
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    }
  }

  Future<void> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
  }) async {
    emit(const AuthLoading('Mendaftarkan akun & mengirim email verifikasi...'));
    try {
      final snapshot = await _authRepository.registerWithEmailAndPassword(
        fullName: fullName,
        email: email,
        password: password,
      );
      _emitFromSessionSnapshot(snapshot);
    } on AppAuthException catch (e) {
      emit(AuthError(e.message));
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    } catch (e) {
      emit(AuthError('Gagal mendaftar: $e'));
      emit(const AuthUnauthenticated(showOnboardingFirst: false));
      notifyListeners();
    }
  }

  /// Mengecek apakah user sudah mengklik tautan verifikasi di emailnya.
  /// Mengembalikan `null` jika sukses terverifikasi, atau pesan info/error jika belum.
  Future<String?> checkEmailVerified() async {
    try {
      final verifiedUser = await _authRepository.reloadAndCheckEmailVerified();
      if (verifiedUser == null) {
        return 'Email belum diverifikasi. Pastikan kamu sudah klik tautan di kotak masuk atau folder Spam ya.';
      }
      _emitFromSessionSnapshot(AuthSessionVerified(verifiedUser));
      return null;
    } on AppAuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal memeriksa verifikasi email: $e';
    }
  }

  Future<String?> resendVerificationEmail() async {
    try {
      await _authRepository.resendVerificationEmail();
      return null;
    } on AppAuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal mengirim ulang email verifikasi: $e';
    }
  }

  Future<String?> updateProfile({
    required String fullName,
    required String paymentInfo,
  }) async {
    try {
      final updated = await _authRepository.updateUserProfile(
        fullName: fullName,
        paymentInfo: paymentInfo,
      );
      _emitFromSessionSnapshot(AuthSessionVerified(updated));
      return null;
    } on AppAuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal memperbarui profil: $e';
    }
  }

  Future<String?> sendPasswordResetEmail(String email) async {
    try {
      await _authRepository.sendPasswordResetEmail(email);
      return null;
    } on AppAuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal mengirim tautan reset kata sandi: $e';
    }
  }

  Future<void> signOut() async {
    await _authRepository.markOnboardingComplete();
    await _authRepository.signOut();
  }

  @override
  Future<void> close() {
    _authSub?.cancel();
    return super.close();
  }
}
