import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  final StorageService _storage;

  GoogleSignInAccount? _nativeUser;
  bool _isLoading = false;
  String? _error;
  String _apiKey = '';

  // Device Code OAuth state (no SHA-1 needed!)
  String _oauthClientId = '';
  String _oauthClientSecret = '';
  String _oauthAccessToken = '';
  String _oauthRefreshToken = '';
  DateTime? _oauthExpiry;
  String _oauthName = '';
  String _oauthEmail = '';
  String _oauthPhoto = '';

  AuthProvider(this._authService, this._storage) {
    _apiKey = _storage.loadApiKey();
    _oauthClientId = _storage.loadOauthClientId();
    _oauthClientSecret = _storage.loadOauthClientSecret();
    _oauthAccessToken = _storage.loadOauthAccessToken();
    _oauthRefreshToken = _storage.loadOauthRefreshToken();
    _oauthExpiry = _storage.loadOauthExpiry();
    _oauthName = _storage.loadOauthName();
    _oauthEmail = _storage.loadOauthEmail();
    _oauthPhoto = _storage.loadOauthPhoto();
  }

  GoogleSignInAccount? get user => _nativeUser;
  bool get isDeviceSignedIn => _oauthAccessToken.isNotEmpty || _oauthRefreshToken.isNotEmpty;
  bool get isSignedIn => _nativeUser != null || isDeviceSignedIn;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get apiKey => _apiKey;
  String get oauthClientId => _oauthClientId;
  String get oauthClientSecret => _oauthClientSecret;
  bool get hasYouTubeAccess => isSignedIn || _apiKey.isNotEmpty;
  AuthService get authService => _authService;

  String get displayName {
    if (_nativeUser?.displayName != null) return _nativeUser!.displayName!;
    if (_oauthName.isNotEmpty) return _oauthName;
    return 'Guest Listener';
  }

  String get email {
    if (_nativeUser?.email != null) return _nativeUser!.email;
    if (_oauthEmail.isNotEmpty) return _oauthEmail;
    return 'Sign in to sync YouTube';
  }

  String? get photoUrl {
    if (_nativeUser?.photoUrl != null && _nativeUser!.photoUrl!.isNotEmpty) {
      return _nativeUser!.photoUrl;
    }
    if (_oauthPhoto.isNotEmpty) return _oauthPhoto;
    return null;
  }

  Future<void> initSilent() async {
    if (isDeviceSignedIn) {
      // Try refreshing silently if token expired
      await getAccessToken();
      notifyListeners();
      return;
    }
    final account = await _authService.signInSilently();
    if (account != null) {
      _nativeUser = account;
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
      _nativeUser = account;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      final raw = e.toString();
      if (raw.contains('10')) {
        _error =
            'Native Google Sign-In failed (Error 10: SHA-1 mismatch). Use "Sign in with Browser Code (No SHA-1!)" below — it works without rebuilding the APK!';
      } else {
        _error = 'Google Sign-In failed: $raw';
      }
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> saveOauthCredentials({
    required String clientId,
    required String clientSecret,
  }) async {
    _oauthClientId = clientId.trim();
    _oauthClientSecret = clientSecret.trim();
    await _storage.saveOauthClientId(_oauthClientId);
    await _storage.saveOauthClientSecret(_oauthClientSecret);
    notifyListeners();
  }

  Future<void> completeDeviceSignIn(OAuthTokenResult tokens) async {
    _oauthAccessToken = tokens.accessToken;
    if (tokens.refreshToken != null && tokens.refreshToken!.isNotEmpty) {
      _oauthRefreshToken = tokens.refreshToken!;
    }
    _oauthExpiry = DateTime.now().add(Duration(seconds: tokens.expiresIn - 60));
    await _storage.saveOauthTokens(
      accessToken: _oauthAccessToken,
      refreshToken: tokens.refreshToken,
      expiry: _oauthExpiry!,
    );

    final profile = await _authService.fetchUserProfile(_oauthAccessToken);
    _oauthName = profile.name;
    _oauthEmail = profile.email;
    _oauthPhoto = profile.photoUrl;
    await _storage.saveOauthProfile(
      name: _oauthName,
      email: _oauthEmail,
      photoUrl: _oauthPhoto,
    );

    _error = null;
    notifyListeners();
  }

  Future<String?> getAccessToken({bool forceRefresh = false}) async {
    if (isDeviceSignedIn) {
      final expired = _oauthExpiry == null || DateTime.now().isAfter(_oauthExpiry!);
      if ((expired || forceRefresh) &&
          _oauthRefreshToken.isNotEmpty &&
          _oauthClientId.isNotEmpty) {
        try {
          final refreshed = await _authService.refreshDeviceToken(
            clientId: _oauthClientId,
            clientSecret: _oauthClientSecret,
            refreshToken: _oauthRefreshToken,
          );
          _oauthAccessToken = refreshed.accessToken;
          _oauthExpiry = DateTime.now().add(Duration(seconds: refreshed.expiresIn - 60));
          await _storage.saveOauthTokens(
            accessToken: _oauthAccessToken,
            refreshToken: refreshed.refreshToken,
            expiry: _oauthExpiry!,
          );
        } catch (_) {}
      }
      return _oauthAccessToken.isEmpty ? null : _oauthAccessToken;
    }

    try {
      return await _authService.getNativeAccessToken(forceRefresh: forceRefresh);
    } catch (_) {
      return null;
    }
  }

  Future<void> signOut() async {
    await _authService.signOutNative();
    await _storage.clearOauthSession();
    _nativeUser = null;
    _oauthAccessToken = '';
    _oauthRefreshToken = '';
    _oauthExpiry = null;
    _oauthName = '';
    _oauthEmail = '';
    _oauthPhoto = '';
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
