import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/exceptions/auth_exception.dart';
import '../core/firebase/firebase_config.dart';
import '../models/erd_models.dart';

// ============================================================================
// AUTHENTICATION REPOSITORY (FIREBASE AUTH + VERIFIKASI EMAIL + GOOGLE SIGN-IN)
// Memantau sesi real-time melalui FirebaseAuth.authStateChanges(), menegakkan
// verifikasi email wajib sebelum mengakses Cloud Firestore, mendukung masuk
// dengan Google (OAuth 2.0), dan mencatat perangkat ke users/{uid}/devices.
// ============================================================================

sealed class AuthSessionSnapshot {
  const AuthSessionSnapshot();
}

final class AuthSessionSignedOut extends AuthSessionSnapshot {
  const AuthSessionSignedOut();
}

final class AuthSessionNeedsVerification extends AuthSessionSnapshot {
  final String uid;
  final String email;
  final String fullName;

  const AuthSessionNeedsVerification({
    required this.uid,
    required this.email,
    required this.fullName,
  });
}

final class AuthSessionVerified extends AuthSessionSnapshot {
  final AppUser user;
  const AuthSessionVerified(this.user);
}

class AuthRepository {
  static const String _onboardingPrefKey = 'patungin_has_seen_onboarding';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  AppUser? _currentUser;
  String _activeFcmToken = 'fcm_token_unregistered';
  bool _hasSeenOnboarding = false;

  // Menjaga nama lengkap saat proses registrasi sedang berjalan agar listener
  // authStateChanges tidak memakai fallback prefix email sebelum updateDisplayName selesai.
  String? _pendingRegistrationName;

  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  AppUser? get currentUser => _currentUser;
  bool get hasSeenOnboarding => _hasSeenOnboarding;
  bool get isUsingEmulator => FirebaseAppConfig.useEmulator;

  /// Bernilai `true` jika akun saat ini memiliki metode masuk Email & Kata Sandi.
  bool get hasPasswordProvider {
    try {
      final providers = _auth.currentUser?.providerData ?? const [];
      if (providers.isEmpty) return true;
      return providers.any((p) => p.providerId == 'password');
    } catch (_) {
      return true;
    }
  }

  /// Muat status onboarding dari penyimpanan lokal perangkat
  Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _hasSeenOnboarding = prefs.getBool(_onboardingPrefKey) ?? false;
    } catch (_) {
      _hasSeenOnboarding = false;
    }
  }

  Future<void> markOnboardingComplete() async {
    _hasSeenOnboarding = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboardingPrefKey, true);
    } catch (_) {}
  }

  /// Stream real-time perubahan sesi autentikasi (dengan Email Verification Gate)
  Stream<AuthSessionSnapshot> get authSessionChanges {
    return _auth.authStateChanges().asyncMap((firebaseUser) async {
      if (firebaseUser == null) {
        _currentUser = null;
        _activeFcmToken = 'fcm_token_unregistered';
        return const AuthSessionSignedOut();
      }

      if (!firebaseUser.emailVerified) {
        _currentUser = null;
        return _buildUnverifiedSnapshot(firebaseUser);
      }

      final profile = await _fetchOrCreateUserProfile(firebaseUser);
      await _registerDeviceToken(profile.uid);
      _currentUser = profile;
      return AuthSessionVerified(profile);
    });
  }

  /// Masuk dengan Email & Kata Sandi via FirebaseAuth
  Future<AuthSessionSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        throw AppAuthException.fromFirebaseCode('user-not-found');
      }

      await fbUser.reload();
      final refreshed = _auth.currentUser ?? fbUser;

      if (!refreshed.emailVerified) {
        _currentUser = null;
        return _buildUnverifiedSnapshot(refreshed);
      }

      await refreshed.getIdToken(true);
      final profile = await _fetchOrCreateUserProfile(refreshed);
      await _registerDeviceToken(profile.uid);
      _currentUser = profile;
      return AuthSessionVerified(profile);
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Masuk / Daftar otomatis dengan Akun Google (OAuth 2.0 — email terverifikasi)
  Future<AuthSessionSnapshot> signInWithGoogle() async {
    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..setCustomParameters({'prompt': 'select_account'});

      final UserCredential credential = kIsWeb
          ? await _auth.signInWithPopup(provider)
          : await _auth.signInWithProvider(provider);

      final fbUser = credential.user;
      if (fbUser == null) {
        throw AppAuthException.fromFirebaseCode('popup-closed-by-user');
      }

      await fbUser.getIdToken(true);
      await markOnboardingComplete();
      final profile = await _fetchOrCreateUserProfile(fbUser);
      await _registerDeviceToken(profile.uid);
      _currentUser = profile;
      return AuthSessionVerified(profile);
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Registrasi Akun Baru via FirebaseAuth + kirim tautan verifikasi email wajib.
  /// Profil Firestore `users/{uid}` baru dibuat setelah email terverifikasi agar
  /// konsisten dengan `firestore.rules` (`email_verified == true`).
  Future<AuthSessionSnapshot> registerWithEmailAndPassword({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedName = fullName.trim();

    _pendingRegistrationName = trimmedName;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        throw AppAuthException.fromFirebaseCode('unknown');
      }

      await fbUser.updateDisplayName(trimmedName);
      await fbUser.sendEmailVerification(_verifyEmailActionSettings);
      await markOnboardingComplete();

      _currentUser = null;
      return AuthSessionNeedsVerification(
        uid: fbUser.uid,
        email: normalizedEmail,
        fullName: trimmedName,
      );
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } finally {
      _pendingRegistrationName = null;
    }
  }

  /// Muat ulang status verifikasi email dari Firebase Auth.
  /// Jika sudah terverifikasi, paksa refresh JWT (`getIdToken(true)`) agar
  /// Cloud Firestore Rules langsung mengakui `email_verified == true`.
  Future<AppUser?> reloadAndCheckEmailVerified() async {
    final fbUser = _auth.currentUser;
    if (fbUser == null) return null;

    try {
      await fbUser.reload();
      final refreshed = _auth.currentUser;
      if (refreshed == null || !refreshed.emailVerified) {
        return null;
      }

      await refreshed.getIdToken(true);
      final profile = await _fetchOrCreateUserProfile(refreshed);
      await _registerDeviceToken(profile.uid);
      _currentUser = profile;
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Pengaturan redirect (continueUrl) setelah user klik tautan verifikasi / reset
  ActionCodeSettings? get _verifyEmailActionSettings =>
      FirebaseAppConfig.useEmulator
          ? null
          : ActionCodeSettings(
              url: 'https://bagitigakan.web.app/home',
              handleCodeInApp: false,
            );

  ActionCodeSettings? get _resetPasswordActionSettings =>
      FirebaseAppConfig.useEmulator
          ? null
          : ActionCodeSettings(
              url: 'https://bagitigakan.web.app/login',
              handleCodeInApp: false,
            );

  /// Kirim ulang tautan verifikasi email ke pengguna yang sedang menunggu verifikasi
  Future<void> resendVerificationEmail() async {
    final fbUser = _auth.currentUser;
    if (fbUser == null) {
      throw AppAuthException.fromFirebaseCode('user-not-found');
    }
    try {
      await fbUser.sendEmailVerification(_verifyEmailActionSettings);
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Kirim email reset kata sandi via FirebaseAuth
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(
        email: email.trim().toLowerCase(),
        actionCodeSettings: _resetPasswordActionSettings,
      );
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Terapkan kode verifikasi email (oobCode) dari halaman kustom `/auth-action`
  Future<void> applyEmailVerificationCode(String oobCode) async {
    try {
      await _auth.applyActionCode(oobCode);
      final fbUser = _auth.currentUser;
      if (fbUser != null) {
        await fbUser.reload();
        final refreshed = _auth.currentUser;
        if (refreshed != null && refreshed.emailVerified) {
          await refreshed.getIdToken(true);
          final profile = await _fetchOrCreateUserProfile(refreshed);
          await _registerDeviceToken(profile.uid);
          _currentUser = profile;
        }
      }
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Verifikasi kode reset kata sandi (oobCode) dan kembalikan email akun terkait
  Future<String> verifyPasswordResetCode(String oobCode) async {
    try {
      return await _auth.verifyPasswordResetCode(oobCode);
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Simpan kata sandi baru menggunakan oobCode dari tautan reset kata sandi
  Future<void> confirmPasswordReset({
    required String oobCode,
    required String newPassword,
  }) async {
    try {
      await _auth.confirmPasswordReset(
        code: oobCode,
        newPassword: newPassword,
      );
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  /// Perbarui nama lengkap & informasi tujuan transfer (rekening / e-wallet / QRIS)
  Future<AppUser> updateUserProfile({
    required String fullName,
    required String paymentInfo,
  }) async {
    final fbUser = _auth.currentUser;
    if (fbUser == null) {
      throw AppAuthException.fromFirebaseCode('user-not-found');
    }

    final trimmedName = fullName.trim();
    final trimmedPayment = paymentInfo.trim();

    try {
      await fbUser.updateDisplayName(trimmedName);
      await _firestore.collection('users').doc(fbUser.uid).set(
        {
          'full_name': trimmedName,
          'payment_info': trimmedPayment,
        },
        SetOptions(merge: true),
      );

      final updated = (_currentUser ??
              AppUser(
                uid: fbUser.uid,
                fullName: trimmedName,
                email: (fbUser.email ?? '').toLowerCase(),
                photoUrl: fbUser.photoURL ?? '',
                paymentInfo: trimmedPayment,
                createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
              ))
          .copyWith(
        fullName: trimmedName,
        paymentInfo: trimmedPayment,
      );

      _currentUser = updated;
      return updated;
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }

  AuthSessionNeedsVerification _buildUnverifiedSnapshot(User fbUser) {
    final pendingName = _pendingRegistrationName;
    final resolvedName = (pendingName != null && pendingName.isNotEmpty)
        ? pendingName
        : ((fbUser.displayName ?? '').trim().isNotEmpty
            ? fbUser.displayName!.trim()
            : (fbUser.email ?? 'Pengguna').split('@').first);

    return AuthSessionNeedsVerification(
      uid: fbUser.uid,
      email: (fbUser.email ?? '').toLowerCase(),
      fullName: resolvedName,
    );
  }

  /// Ambil profil pengguna dari koleksi `users/{uid}` atau buat jika belum ada
  Future<AppUser> _fetchOrCreateUserProfile(User fbUser) async {
    final docRef = _firestore.collection('users').doc(fbUser.uid);
    try {
      final snapshot = await docRef.get();
      if (snapshot.exists && snapshot.data() != null) {
        var existing = AppUser.fromMap(snapshot.data()!, docId: fbUser.uid);
        final fbPhoto = (fbUser.photoURL ?? '').trim();
        if (existing.photoUrl.isEmpty && fbPhoto.isNotEmpty) {
          existing = existing.copyWith(photoUrl: fbPhoto);
          try {
            await docRef.set({'photo_url': fbPhoto}, SetOptions(merge: true));
          } catch (_) {}
        }
        return existing;
      }
    } catch (_) {
      // Fallback jika Firestore sedang tidak dapat dijangkau sesaat
    }

    final pendingName = _pendingRegistrationName;
    final fallbackName = (pendingName != null && pendingName.isNotEmpty)
        ? pendingName
        : ((fbUser.displayName ?? '').trim().isNotEmpty
            ? fbUser.displayName!.trim()
            : (fbUser.email ?? 'Pengguna').split('@').first);

    final user = AppUser(
      uid: fbUser.uid,
      fullName: fallbackName,
      email: (fbUser.email ?? '').toLowerCase(),
      photoUrl: fbUser.photoURL ?? '',
      createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
    );

    try {
      await docRef.set(user.toMap(), SetOptions(merge: true));
    } catch (_) {}
    return user;
  }

  /// Catat perangkat aktif pengguna ke `users/{uid}/devices/{deviceId}`
  Future<void> _registerDeviceToken(String uid) async {
    final String platform = kIsWeb
        ? 'web'
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => 'android',
            TargetPlatform.iOS => 'ios',
            _ => 'desktop',
          };
    final deviceId = 'dev_${platform}_active';
    final token =
        'fcm_${FirebaseAppConfig.useEmulator ? 'emulator' : 'live'}_${platform}_${uid.substring(0, uid.length >= 6 ? 6 : uid.length)}';
    _activeFcmToken = token;

    final device = UserDevice(
      deviceId: deviceId,
      userUid: uid,
      fcmToken: token,
      platform: platform,
      updatedAt: DateTime.now(),
    );

    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(deviceId)
          .set(device.toMap(), SetOptions(merge: true));
    } catch (_) {}
  }

  /// Ambil FCM token aktif untuk ditampilkan pada informasi sesi
  String getActiveFcmToken(String uid) => _activeFcmToken;

  Future<void> signOut() async {
    await _auth.signOut();
    _currentUser = null;
    _activeFcmToken = 'fcm_token_unregistered';
  }

  /// Hapus akun pengguna secara permanen (F2).
  /// Ditolak jika masih menjadi Admin Grup atau masih memiliki tagihan/pembayaran
  /// yang belum lunas agar data grup teman lain tidak rusak.
  Future<void> deleteAccount() async {
    final fbUser = _auth.currentUser;
    if (fbUser == null) {
      throw AppAuthException.fromFirebaseCode('user-not-found');
    }
    final uid = fbUser.uid;

    try {
      final groupsSnap = await _firestore
          .collection('groups')
          .where('member_uids', arrayContains: uid)
          .get();

      for (final gDoc in groupsSnap.docs) {
        final group = GroupModel.fromMap(gDoc.data(), docId: gDoc.id);
        if (group.adminUid == uid) {
          throw AppAuthException(
            code: 'has-owned-groups',
            message:
                'Hapus dulu grup yang kamu kelola ("${group.groupName}") sebelum menghapus akun ya.',
          );
        }

        // Cek apakah ada tagihan belum lunas yang melibatkan pengguna ini
        final billsSnap = await gDoc.reference.collection('bills').get();
        for (final bDoc in billsSnap.docs) {
          final bill = BillModel.fromMap(bDoc.data(), docId: bDoc.id);
          if (bill.creatorUid == uid) {
            final othersUnpaid = bill.participantSummaries.values.any(
              (p) => p.debtorUid != uid && p.outstandingIdr > 0.5,
            );
            if (othersUnpaid) {
              throw AppAuthException(
                code: 'has-unsettled-debts',
                message:
                    'Masih ada tagihan "${bill.title}" di "${group.groupName}" yang belum selesai. Selesaikan dulu sebelum menghapus akun ya.',
              );
            }
          } else {
            final myPart = bill.participantSummaries[uid];
            if (myPart != null && myPart.outstandingIdr > 0.5) {
              throw AppAuthException(
                code: 'has-unsettled-debts',
                message:
                    'Kamu masih punya sisa pembayaran di "${bill.title}" (${group.groupName}). Selesaikan dulu sebelum menghapus akun ya.',
              );
            }
          }
        }

        // Cek pembayaran pending yang melibatkan pengguna ini
        final pendingPaySnap = await gDoc.reference
            .collection('payments')
            .where('status', isEqualTo: DebtPaymentStatus.pending.name)
            .get();
        final hasPendingPay = pendingPaySnap.docs.any((d) {
          final data = d.data();
          return data['payer_uid'] == uid || data['payee_uid'] == uid;
        });
        if (hasPendingPay) {
          throw AppAuthException(
            code: 'has-pending-payments',
            message:
                'Masih ada pembayaran yang menunggu dicek di "${group.groupName}". Selesaikan dulu sebelum menghapus akun ya.',
          );
        }
      }

      // Keluarkan dari grup yang sudah beres semua tagihannya
      for (final gDoc in groupsSnap.docs) {
        final batch = _firestore.batch();
        batch.update(gDoc.reference, {
          'member_uids': FieldValue.arrayRemove([uid]),
        });
        batch.delete(gDoc.reference.collection('members').doc(uid));
        await batch.commit();
      }

      // Hapus perangkat terdaftar & profil pengguna di Firestore
      final userRef = _firestore.collection('users').doc(uid);
      final devicesSnap = await userRef.collection('devices').get();
      for (final dDoc in devicesSnap.docs) {
        await dDoc.reference.delete();
      }
      await userRef.delete();

      // Terakhir, hapus kredensial akun di Firebase Auth
      await fbUser.delete();
      _currentUser = null;
      _activeFcmToken = 'fcm_token_unregistered';
    } on AppAuthException {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    } on FirebaseException catch (e) {
      throw AppAuthException.fromFirebaseCode(e.code);
    }
  }
}
