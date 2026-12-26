import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static const List<String> youtubeScopes = [
    'email',
    'profile',
    'https://www.googleapis.com/auth/youtube.readonly',
  ];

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

  Future<String?> getAccessToken({bool forceRefresh = false}) async {
    final user = _googleSignIn.currentUser;
    if (user == null) return null;
    if (forceRefresh) {
      await user.clearAuthCache();
    }
    final auth = await user.authentication;
    return auth.accessToken;
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
  }

  Future<void> disconnect() async {
    try {
      await _googleSignIn.disconnect();
    } catch (_) {}
  }
}
