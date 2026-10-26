import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Thrown when sign-in fails in a way worth showing to the learner.
class SignInException implements Exception {
  const SignInException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AuthService {
  AuthService(this._auth);

  final FirebaseAuth _auth;
  bool _googleReady = false;

  Stream<User?> authChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  /// Google sign-in works natively on Android, iOS and macOS, and through a
  /// popup on the web. Windows and Linux have no Google sign-in for Firebase.
  static bool get googleSupported =>
      kIsWeb ||
      const {TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform);

  /// Returns the signed-in user, or null if the learner cancelled.
  Future<User?> signInWithGoogle() async {
    if (kIsWeb) {
      try {
        final result = await _auth.signInWithPopup(GoogleAuthProvider());
        return result.user;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') return null;
        if (e.code == 'popup-blocked') {
          // Fall back to a full-page redirect; the app reloads signed in.
          await _auth.signInWithRedirect(GoogleAuthProvider());
          return null;
        }
        throw SignInException(e.message ?? e.code);
      }
    }
    if (!googleSupported) {
      throw const SignInException('Google sign-in is not available on this platform yet.');
    }

    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize();
      _googleReady = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw SignInException(e.description ?? 'Google sign-in failed (${e.code.name}).');
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const SignInException('Google did not return an ID token.');
    try {
      final result = await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      return result.user;
    } on FirebaseAuthException catch (e) {
      throw SignInException(e.message ?? e.code);
    }
  }

  Future<void> signOut() async {
    if (!kIsWeb && googleSupported && _googleReady) {
      await GoogleSignIn.instance.signOut();
    }
    await _auth.signOut();
  }
}
