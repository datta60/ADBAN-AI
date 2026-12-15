import 'secure_token_storage_stub.dart'
    if (dart.library.io) 'secure_token_storage_native.dart'
    if (dart.library.js_interop) 'secure_token_storage_web.dart';

abstract class SecureTokenStorage {
  Future<String?> readAccessToken();
  Future<void> writeAccessToken(String? token);

  Future<String?> readRefreshToken();
  Future<void> writeRefreshToken(String? token);

  Future<String?> readCsrfToken();
  Future<void> writeCsrfToken(String? token);

  Future<void> clearAll();
}

/// In-memory token store used in tests and as the memory layer for Web.
class InMemoryTokenStorage implements SecureTokenStorage {
  String? _accessToken;
  String? _refreshToken;
  String? _csrfToken;

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<void> writeAccessToken(String? token) async {
    _accessToken = token;
  }

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> writeRefreshToken(String? token) async {
    _refreshToken = token;
  }

  @override
  Future<String?> readCsrfToken() async => _csrfToken;

  @override
  Future<void> writeCsrfToken(String? token) async {
    _csrfToken = token;
  }

  @override
  Future<void> clearAll() async {
    _accessToken = null;
    _refreshToken = null;
    _csrfToken = null;
  }
}

SecureTokenStorage createPlatformTokenStorage() => createDefaultTokenStorage();
