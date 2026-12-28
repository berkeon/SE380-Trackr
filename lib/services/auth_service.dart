// Built with AI help: account sign-in.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Who is using the app: a signed-in [user], a [guest] on this phone, or nobody
/// yet. There is one AuthService and it lives as long as the app.
class AuthService extends ChangeNotifier {
  final bool configured; // Is Firebase set up in this build?
  User? user;
  bool guest = false;
  bool busy = false;
  Future<void>? _googleInit;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  AuthService({required this.configured}) {
    if (!configured) return;
    user = _auth.currentUser;
    _auth.userChanges().listen((value) {
      user = value;
      if (value != null) guest = false;
      notifyListeners();
    });
  }

  /// Without Firebase the app still opens, but only in guest mode.
  static Future<AuthService> initialize() async {
    try {
      await Firebase.initializeApp();
      return AuthService(configured: true);
    } catch (_) {
      return AuthService(configured: false);
    }
  }

  // ---- Guest mode ----

  void continueLocally() {
    guest = true;
    notifyListeners();
  }

  void openSignIn() {
    guest = false;
    notifyListeners();
  }

  // ---- Account actions ----

  /// Runs one account action at a time; buttons are disabled while [busy].
  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String password) => _run(
    () => _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ),
  );

  Future<void> register(String email, String password, String name) =>
      _run(() async {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        await credential.user!.updateDisplayName(name.trim());
        try {
          await credential.user!.sendEmailVerification();
        } on FirebaseAuthException {
          // The account exists; the email can be sent again from Profile.
        }
      });

  /// Google gives us a token, and Firebase opens the session with it.
  Future<void> googleSignIn() => _run(() async {
    await (_googleInit ??= GoogleSignIn.instance.initialize());
    final account = await GoogleSignIn.instance.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('Google did not return an ID token');
    await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token),
    );
  });

  Future<void> resetPassword(String email) =>
      _run(() => _auth.sendPasswordResetEmail(email: email.trim()));

  Future<void> verifyEmail() => _run(() async {
    await user?.sendEmailVerification();
  });

  /// Asks Firebase again, for example after the email was verified.
  Future<void> refreshUser() => _run(() async {
    await user?.reload();
  });

  Future<void> signOut() => _run(() async {
    if (_googleInit != null) await GoogleSignIn.instance.signOut();
    await _auth.signOut();
    guest = false;
  });
}

/// Turns a sign-in error into a sentence the user can understand.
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
