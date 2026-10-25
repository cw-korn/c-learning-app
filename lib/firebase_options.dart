// Firebase configuration for each platform.
//
// Android reuses the app registered for the original Kotlin app. Run
// `flutterfire configure` to register the web, iOS and macOS apps and
// regenerate this file.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return _missing('web');
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      final other => _missing(other.name),
    };
  }

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyC-1lp_e3X2lWOIKL-RvOScTxw-CUdnWwY',
    appId: '1:1055550238892:android:18981dbb28837468456f09',
    messagingSenderId: '1055550238892',
    projectId: 'senior-project-bec33',
    storageBucket: 'senior-project-bec33.firebasestorage.app',
  );

  static Never _missing(String platform) =>
      throw UnsupportedError('Firebase is not configured for $platform yet. Run `flutterfire configure`.');
}
