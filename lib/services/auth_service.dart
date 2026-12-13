import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService extends ChangeNotifier {
  final bool configured;
  final String? setupError;
  StreamSubscription<User?>? _subscription;
  Future<void>? _googleInit;
  User? user;
  bool guest = false;
  bool busy = false;
  bool _disposed = false;
  AuthService({required this.configured, this.setupError}) {
    if (configured) {
      user = FirebaseAuth.instance.currentUser;
      _subscription = FirebaseAuth.instance.userChanges().listen((value) {
        user = value;
        if (value != null) guest = false;
        if (!_disposed) notifyListeners();
      });
    }
  }
  static Future<AuthService> initialize() async {
    try {
      await Firebase.initializeApp();
      return AuthService(configured: true);
    } catch (error) {
      return AuthService(configured: false, setupError: error.toString());
    }
  }

  void continueLocally() {
    guest = true;
    notifyListeners();
  }

  void openSignIn() {
    guest = false;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) => _run(() async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  });
  Future<void> register(String email, String password, String name) =>
      _run(() async {
        final credential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: email.trim(),
              password: password,
            );
        await credential.user!.updateDisplayName(name.trim());
        // Verification can be retried from Profile if delivery fails.
        try {
          await credential.user!.sendEmailVerification();
        } on FirebaseAuthException {
          /* Retry in Profile. */
        }
      });
  Future<void> googleSignIn() => _run(() async {
    _googleInit ??= GoogleSignIn.instance.initialize();
    await _googleInit;
    final account = await GoogleSignIn.instance.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('Google did not return an ID token');
    await FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
  });
  Future<void> resetPassword(String email) => _run(() async {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  });
  Future<void> signOut() => _run(() async {
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
    await FirebaseAuth.instance.signOut();
    guest = false;
  });
  Future<void> verifyEmail() => _run(() async {
    await user?.sendEmailVerification();
  });
  Future<void> refreshUser() => _run(() async {
    await user?.reload();
  });
  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}

String authError(Object error) {
  if (error is GoogleSignInException &&
      error.code == GoogleSignInExceptionCode.canceled) {
    return 'Google sign-in was canceled.';
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'email-already-in-use' =>
        'An account already uses this email. Try signing in.',
      'weak-password' =>
        'Choose a stronger password with at least 8 characters.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'Email or password is incorrect.',
      'network-request-failed' =>
        'No connection. Check your internet and try again.',
      'too-many-requests' => 'Too many attempts. Please wait and try again.',
      'operation-not-allowed' =>
        'This sign-in method must be enabled in Firebase.',
      'account-exists-with-different-credential' =>
        'Sign in with your existing method for this email.',
      'requires-recent-login' => 'Sign in again before continuing.',
      _ => 'Could not complete this account action. Please try again.',
    };
  }
  return 'Could not complete sign-in. Check the Google/Firebase setup and try again.';
}
