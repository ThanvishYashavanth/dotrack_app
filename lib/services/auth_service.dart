import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  // Initialize Google Sign-In only once.
  static Future<void>? _googleInitialization;

  bool _isGoogleInitialized = false;

  /// Current authenticated user.
  User? get currentUser => _auth.currentUser;

  /// Authentication state stream.
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Login with email and password.
  /// Returns null on success, or an error message on failure.
  Future<String?> login(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      return _getErrorMessage(e);
    } catch (_) {
      return 'Unable to sign in. Please check your connection and try again.';
    }
  }

  /// Register a new account with email and password.
  /// Returns null on success, or an error message on failure.
  Future<String?> register(String email, String password) async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      return _getErrorMessage(e);
    } catch (_) {
      return 'Unable to create your account. Please try again.';
    }
  }

  /// Sign in with Google using google_sign_in 7.x.
  /// Returns null on success, or a message on failure.
  Future<String?> signInWithGoogle() async {
    try {
      _googleInitialization ??= _googleSignIn.initialize();
      await _googleInitialization;
      _isGoogleInitialized = true;

      // Show the Google account selection flow.
      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();

      // Obtain the Google ID token for Firebase Authentication.
      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final String? idToken = googleAuth.idToken;

      if (idToken == null || idToken.isEmpty) {
        return 'Google sign-in could not get an ID token. '
            'Please check your Firebase Google sign-in configuration.';
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      await _auth.signInWithCredential(credential);
      return null;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return 'Google sign-in was cancelled.';
      }

      return 'Google sign-in failed. Please try again.';
    } on FirebaseAuthException catch (e) {
      return _getErrorMessage(e);
    } catch (_) {
      return 'Unable to sign in with Google. Check your internet connection '
          'and Firebase configuration.';
    }
  }

  /// Sign out of Firebase and Google.
  Future<void> logout() async {
    try {
      if (_isGoogleInitialized) {
        await _googleSignIn.signOut();
      }
    } finally {
      await _auth.signOut();
    }
  }

  /// Convert Firebase authentication errors into readable messages.
  String _getErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'user-not-found':
        return 'No account found with this email.';

      case 'wrong-password':
        return 'Incorrect password.';

      case 'invalid-credential':
        return 'Invalid email or password.';

      case 'email-already-in-use':
        return 'This email is already registered.';

      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';

      case 'user-disabled':
        return 'This account has been disabled.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'network-request-failed':
        return 'Network error. Check your internet connection.';

      case 'operation-not-allowed':
        return 'This sign-in method is not enabled in Firebase.';

      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using another '
            'sign-in method.';

      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
