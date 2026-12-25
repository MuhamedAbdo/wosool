import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  static Future<void>? _googleSignInInitialization;
  static bool _googleSignInInitialized = false;

  static bool get isFirebaseInitialized => Firebase.apps.isNotEmpty;

  static User? get currentUser =>
      isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;

  Future<UserCredential> signInWithGoogle() async {
    if (!isFirebaseInitialized) {
      throw StateError('Firebase is not available.');
    }

    await _ensureGoogleSignInInitialized();
    final googleUser = await _googleSignIn.authenticate();
    final idToken = googleUser.authentication.idToken;
    if (idToken == null) {
      throw StateError('Google Sign-In did not return an ID token.');
    }

    final credential = GoogleAuthProvider.credential(idToken: idToken);
    return FirebaseAuth.instance.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    if (!isFirebaseInitialized) {
      throw StateError('Firebase is not available.');
    }

    await FirebaseAuth.instance.signOut();
    await _ensureGoogleSignInInitialized();
    await _googleSignIn.signOut();
  }

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized) return;

    final pendingInitialization = _googleSignInInitialization;
    if (pendingInitialization != null) {
      await pendingInitialization;
      return;
    }

    final initialization = _googleSignIn.initialize();
    _googleSignInInitialization = initialization;
    try {
      await initialization;
      _googleSignInInitialized = true;
    } finally {
      _googleSignInInitialization = null;
    }
  }
}
