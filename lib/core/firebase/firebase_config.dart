import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../firebase_options.dart';

// ============================================================================
// KONFIGURASI FIREBASE CLOUD (`bagitigakan`) & LOCAL EMULATOR SUITE
// Mendukung Web (Chrome/Hosting) dan Android (Emulator / Perangkat Fisik).
//
// Secara default terhubung ke Firebase Cloud produksi (`bagitigakan`).
// Untuk menjalankan mode Local Emulator Suite secara offline:
//   flutter run --dart-define=USE_FIREBASE_EMULATOR=true
//
// Untuk perangkat Android fisik di jaringan Wi-Fi yang sama dengan PC emulator:
//   flutter run --dart-define=USE_FIREBASE_EMULATOR=true --dart-define=FIREBASE_EMULATOR_HOST=192.168.x.x
// ============================================================================

class FirebaseAppConfig {
  FirebaseAppConfig._();

  static const bool useEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: false,
  );

  static const String _customProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: '',
  );

  static const String _customEmulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '',
  );

  static const int authEmulatorPort = 9099;
  static const int firestoreEmulatorPort = 8080;

  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static String get projectId {
    if (_customProjectId.isNotEmpty) return _customProjectId;
    return useEmulator ? 'demo-bagitigakan' : 'bagitigakan';
  }

  static String get emulatorHost {
    if (_customEmulatorHost.isNotEmpty) return _customEmulatorHost;
    if (kIsWeb) return 'localhost';
    if (defaultTargetPlatform == TargetPlatform.android) {
      // Loopback khusus Android Emulator menuju localhost komputer host
      return '10.0.2.2';
    }
    return 'localhost';
  }

  static FirebaseOptions get emulatorOptions {
    final String appId = switch (defaultTargetPlatform) {
      TargetPlatform.android when !kIsWeb =>
        '1:123456789000:android:bagitigakan00001',
      TargetPlatform.iOS when !kIsWeb =>
        '1:123456789000:ios:bagitigakan00001',
      _ => '1:123456789000:web:bagitigakan00001',
    };

    return FirebaseOptions(
      apiKey: 'demo-bagitigakan-local-key',
      appId: appId,
      messagingSenderId: '123456789000',
      projectId: projectId,
      authDomain: '$projectId.firebaseapp.com',
      storageBucket: '$projectId.appspot.com',
    );
  }

  static Future<void> initialize() async {
    if (_initialized) return;

    if (useEmulator) {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: emulatorOptions);
      }
      final host = emulatorHost;
      await FirebaseAuth.instance.useAuthEmulator(host, authEmulatorPort);
      FirebaseFirestore.instance.useFirestoreEmulator(
        host,
        firestoreEmulatorPort,
      );
      // Nonaktifkan cache offline saat memakai emulator agar data selalu sinkron
      // ketika emulator dimulai ulang.
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: false,
      );
      debugPrint(
        'BagiTigaKan terhubung ke Firebase Local Emulator Suite '
        '(Auth: $host:$authEmulatorPort, Firestore: $host:$firestoreEmulatorPort, '
        'Project: $projectId).',
      );
    } else {
      if (Firebase.apps.isEmpty) {
        try {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        } on FirebaseException catch (e) {
          // Abaikan jika native FirebaseInitProvider sudah menginisialisasi app [DEFAULT]
          if (e.code != 'duplicate-app') rethrow;
        }
      }
      debugPrint(
        'BagiTigaKan terhubung ke Firebase Cloud (Project: $projectId).',
      );
    }

    _initialized = true;
  }
}
