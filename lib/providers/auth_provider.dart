import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  User? _user;
  bool _loading = true;
  bool _actionLoading = false;
  String? _errorMessage;

  StreamSubscription<User?>? _authSubscription;

  AuthProvider() {
    _listenToAuthChanges();
  }

  // Current user and loading states.
  User? get user => _user;

  bool get isLoggedIn => _user != null;

  bool get loading => _loading;

  bool get actionLoading => _actionLoading;

  String? get errorMessage => _errorMessage;

  String? get userEmail => _user?.email;

  // Listen for Firebase login and logout changes.
  void _listenToAuthChanges() {
    _authSubscription = _authService.authStateChanges().listen(
      (User? user) {
        _user = user;
        _loading = false;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object error) {
        _loading = false;
        _errorMessage = 'Unable to check your login status. Please try again.';
        notifyListeners();
      },
    );
  }

  // Email and password login.
  Future<String?> login(String email, String password) async {
    if (_actionLoading) return 'Please wait. Your request is processing.';

    _startAction();

    try {
      final String? error = await _authService.login(email, password);
      _errorMessage = error;
      return error;
    } catch (_) {
      _errorMessage = 'Unable to sign in. Please try again.';
      return _errorMessage;
    } finally {
      _finishAction();
    }
  }

  // Create an account using email and password.
  Future<String?> register(String email, String password) async {
    if (_actionLoading) return 'Please wait. Your request is processing.';

    _startAction();

    try {
      final String? error = await _authService.register(email, password);
      _errorMessage = error;
      return error;
    } catch (_) {
      _errorMessage = 'Unable to create your account. Please try again.';
      return _errorMessage;
    } finally {
      _finishAction();
    }
  }

  // Sign in with Google.
  Future<String?> signInWithGoogle() async {
    if (_actionLoading) return 'Please wait. Your request is processing.';

    _startAction();

    try {
      final String? error = await _authService.signInWithGoogle();
      _errorMessage = error;
      return error;
    } catch (_) {
      _errorMessage = 'Google sign-in failed. Please try again.';
      return _errorMessage;
    } finally {
      _finishAction();
    }
  }

  // Sign out of the current account.
  Future<String?> logout() async {
    if (_actionLoading) return 'Please wait. Your request is processing.';

    _startAction();

    try {
      await _authService.logout();
      _errorMessage = null;
      return null;
    } catch (_) {
      _errorMessage = 'Unable to sign out. Please try again.';
      return _errorMessage;
    } finally {
      _finishAction();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  void _startAction() {
    _actionLoading = true;
    _errorMessage = null;
    notifyListeners();
  }

  void _finishAction() {
    _actionLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
