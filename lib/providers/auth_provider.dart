import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  final StorageService _storage;

  GoogleSignInAccount? _user;
  bool _isLoading = false;
  String? _error;
  String _apiKey = '';

  AuthProvider(this._authService, this._storage) {
    _apiKey = _storage.loadApiKey();
  }

  GoogleSignInAccount? get user => _user;
  bool get isSignedIn => _user != null;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get apiKey => _apiKey;
  bool get hasYouTubeAccess => isSignedIn || _apiKey.isNotEmpty;

  String get displayName => _user?.displayName ?? 'Guest Listener';
  String get email => _user?.email ?? 'Sign in to sync YouTube';
  String? get photoUrl => _user?.photoUrl;

  Future<void> initSilent() async {
    final account = await _authService.signInSilently();
    if (account != null) {
      _user = account;
      notifyListeners();
    }
  }

  Future<bool> signIn() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final account = await _authService.signIn();
      if (account == null) {
        _isLoading = false;
        notifyListeners();
        return false;
      }
      _user = account;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error =
          'Google Sign-In failed. Make sure SHA-1 & OAuth Client ID are configured in Google Cloud Console.\n\nDetails: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<String?> getAccessToken({bool forceRefresh = false}) async {
    try {
      return await _authService.getAccessToken(forceRefresh: forceRefresh);
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    _error = null;
    notifyListeners();
  }

  Future<void> setApiKey(String key) async {
    _apiKey = key.trim();
    await _storage.saveApiKey(_apiKey);
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
