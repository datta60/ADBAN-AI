import 'secure_token_storage.dart';

/// Web token storage keeps access and CSRF tokens in memory only.
/// Refresh tokens on Web are stored exclusively in HttpOnly cookies by the API.
class WebMemoryTokenStorage extends InMemoryTokenStorage {
  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<void> writeRefreshToken(String? token) async {
    // Intentionally a no-op: never persist refresh tokens in browser JS storage.
  }
}

SecureTokenStorage createDefaultTokenStorage() => WebMemoryTokenStorage();
