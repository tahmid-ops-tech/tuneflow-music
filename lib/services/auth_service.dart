import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

class DeviceCodeData {
  final String deviceCode;
  final String userCode;
  final String verificationUrl;
  final int expiresIn;
  final int interval;

  const DeviceCodeData({
    required this.deviceCode,
    required this.userCode,
    required this.verificationUrl,
    required this.expiresIn,
    required this.interval,
  });
}

class OAuthTokenResult {
  final String accessToken;
  final String? refreshToken;
  final int expiresIn;

  const OAuthTokenResult({
    required this.accessToken,
    this.refreshToken,
    required this.expiresIn,
  });
}

class AuthService {
  static const List<String> youtubeScopes = [
    'email',
    'profile',
    'https://www.googleapis.com/auth/youtube.readonly',
  ];

  static const String _deviceCodeEndpoint = 'https://oauth2.googleapis.com/device/code';
  static const String _tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const String _userInfoEndpoint = 'https://www.googleapis.com/oauth2/v3/userinfo';

  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: youtubeScopes);

  GoogleSignInAccount? get currentUser => _googleSignIn.currentUser;

  Future<GoogleSignInAccount?> signInSilently() async {
    try {
      return await _googleSignIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  Future<GoogleSignInAccount?> signIn() async {
    return await _googleSignIn.signIn();
  }

  Future<String?> getNativeAccessToken({bool forceRefresh = false}) async {
    final user = _googleSignIn.currentUser;
    if (user == null) return null;
    if (forceRefresh) {
      await user.clearAuthCache();
    }
    final auth = await user.authentication;
    return auth.accessToken;
  }

  Future<void> signOutNative() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }

  /// Starts Google OAuth 2.0 Device Flow (no SHA-1 / google-services.json needed!).
  /// Works with a Google Cloud OAuth Client ID of type "TVs and Limited Input devices".
  Future<DeviceCodeData> requestDeviceCode({required String clientId}) async {
    final res = await http.post(
      Uri.parse(_deviceCodeEndpoint),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': clientId.trim(),
        'scope': 'openid email profile https://www.googleapis.com/auth/youtube.readonly',
      },
    ).timeout(const Duration(seconds: 15));

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      final msg = data['error_description']?.toString() ??
          data['error']?.toString() ??
          'Device authorization request failed (${res.statusCode})';
      throw Exception(msg);
    }

    return DeviceCodeData(
      deviceCode: data['device_code'].toString(),
      userCode: data['user_code'].toString(),
      verificationUrl: data['verification_url']?.toString() ?? 'https://www.google.com/device',
      expiresIn: (data['expires_in'] as num?)?.toInt() ?? 1800,
      interval: (data['interval'] as num?)?.toInt() ?? 5,
    );
  }

  /// Polls Google's token endpoint once. Returns null while authorization_pending / slow_down.
  Future<OAuthTokenResult?> pollDeviceToken({
    required String clientId,
    required String clientSecret,
    required String deviceCode,
  }) async {
    final body = <String, String>{
      'client_id': clientId.trim(),
      'device_code': deviceCode,
      'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
    };
    if (clientSecret.trim().isNotEmpty) {
      body['client_secret'] = clientSecret.trim();
    }

    final res = await http.post(
      Uri.parse(_tokenEndpoint),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: body,
    ).timeout(const Duration(seconds: 15));

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 200 && data['access_token'] != null) {
      return OAuthTokenResult(
        accessToken: data['access_token'].toString(),
        refreshToken: data['refresh_token']?.toString(),
        expiresIn: (data['expires_in'] as num?)?.toInt() ?? 3600,
      );
    }

    final error = data['error']?.toString() ?? '';
    if (error == 'authorization_pending' || error == 'slow_down') {
      return null;
    }
    final desc = data['error_description']?.toString() ?? error;
    throw Exception(desc.isEmpty ? 'Authorization failed ($error)' : desc);
  }

  Future<OAuthTokenResult> refreshDeviceToken({
    required String clientId,
    required String clientSecret,
    required String refreshToken,
  }) async {
    final body = <String, String>{
      'client_id': clientId.trim(),
      'refresh_token': refreshToken,
      'grant_type': 'refresh_token',
    };
    if (clientSecret.trim().isNotEmpty) {
      body['client_secret'] = clientSecret.trim();
    }

    final res = await http.post(
      Uri.parse(_tokenEndpoint),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: body,
    ).timeout(const Duration(seconds: 15));

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 200 && data['access_token'] != null) {
      return OAuthTokenResult(
        accessToken: data['access_token'].toString(),
        refreshToken: data['refresh_token']?.toString(),
        expiresIn: (data['expires_in'] as num?)?.toInt() ?? 3600,
      );
    }
    throw Exception(data['error_description']?.toString() ?? 'Token refresh failed');
  }

  Future<({String name, String email, String photoUrl})> fetchUserProfile(String accessToken) async {
    try {
      final res = await http.get(
        Uri.parse(_userInfoEndpoint),
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return (
          name: data['name']?.toString() ?? data['email']?.toString() ?? 'YouTube User',
          email: data['email']?.toString() ?? 'Connected via Google OAuth',
          photoUrl: data['picture']?.toString() ?? '',
        );
      }
    } catch (_) {}
    return (name: 'YouTube User', email: 'Connected via Google OAuth', photoUrl: '');
  }
}
