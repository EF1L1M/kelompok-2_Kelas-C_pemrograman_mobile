// File generated from Firebase CLI SDK configs for project `bagitigakan`.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for BagiTigaKan Firebase Cloud (`bagitigakan`).
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return web;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyD2Ht5vx4YEIgMFofHZXpu5K2hdpHBG1NU',
    appId: '1:97060047034:web:77e9df8bed3d9c019fda83',
    messagingSenderId: '97060047034',
    projectId: 'bagitigakan',
    authDomain: 'bagitigakan.firebaseapp.com',
    storageBucket: 'bagitigakan.firebasestorage.app',
    measurementId: 'G-JLJ1SGK33W',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBZ3wE-X6vbqx_zjapUSTHv9Hk4c8BkOPE',
    appId: '1:97060047034:android:bf0df9763865ffe89fda83',
    messagingSenderId: '97060047034',
    projectId: 'bagitigakan',
    storageBucket: 'bagitigakan.firebasestorage.app',
  );
}
