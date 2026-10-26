// Firebase configuration for each platform, from the apps registered in
// the senior-project-bec33 Firebase project. Regenerate with
// `flutterfire configure` if apps are added or changed.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS => ios,
      TargetPlatform.macOS => macos,
      TargetPlatform.windows => windows,
      final other => throw UnsupportedError('Firebase is not configured for ${other.name}.'),
    };
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBKyQ7w6j4bLSib72FpWbQKHfZaf046DBQ',
    appId: '1:1055550238892:web:246930c4c17548a0456f09',
    messagingSenderId: '1055550238892',
    projectId: 'senior-project-bec33',
    authDomain: 'senior-project-bec33.firebaseapp.com',
    storageBucket: 'senior-project-bec33.firebasestorage.app',
    measurementId: 'G-XF8H7EBYEL',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC-1lp_e3X2lWOIKL-RvOScTxw-CUdnWwY',
    appId: '1:1055550238892:android:18981dbb28837468456f09',
    messagingSenderId: '1055550238892',
    projectId: 'senior-project-bec33',
    storageBucket: 'senior-project-bec33.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDt3YQLvXIWM1pbp0tJvHlzo7lQL2iYQfw',
    appId: '1:1055550238892:ios:ae8070eeb10ce0b8456f09',
    messagingSenderId: '1055550238892',
    projectId: 'senior-project-bec33',
    storageBucket: 'senior-project-bec33.firebasestorage.app',
    iosClientId: '1055550238892-jkp5up6ektgakc9l0q5fqign7q6fnskt.apps.googleusercontent.com',
    iosBundleId: 'com.cwkorn.cLearning',
  );

  // macOS shares the iOS app registration (same bundle ID).
  static const FirebaseOptions macos = ios;

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyBKyQ7w6j4bLSib72FpWbQKHfZaf046DBQ',
    appId: '1:1055550238892:web:13fa510bf9340330456f09',
    messagingSenderId: '1055550238892',
    projectId: 'senior-project-bec33',
    authDomain: 'senior-project-bec33.firebaseapp.com',
    storageBucket: 'senior-project-bec33.firebasestorage.app',
    measurementId: 'G-NX68FXT1NN',
  );
}
