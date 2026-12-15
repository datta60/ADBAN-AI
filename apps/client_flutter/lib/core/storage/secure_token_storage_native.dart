import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'secure_token_storage.dart';

/// Native secure token storage (Keychain / Keystore / Credential Manager).
/// Access tokens remain in memory; refresh tokens persist in OS secure storage.
class NativeSecureTokenStorage implements SecureTokenStorage {
  NativeSecureTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _refreshKey = 'adban_ai_refresh_token';
  final FlutterSecureStorage _storage;
  String? _accessToken;
  String? _csrfToken;

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<void> writeAccessToken(String? token) async {
    _accessToken = token;
  }

  @override
  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  @override
  Future<void> writeRefreshToken(String? token) async {
    if (token == null || token.isEmpty) {
      await _storage.delete(key: _refreshKey);
    } else {
      await _storage.write(key: _refreshKey, value: token);
    }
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
    _csrfToken = null;
    await _storage.delete(key: _refreshKey);
  }
}

SecureTokenStorage createDefaultTokenStorage() => NativeSecureTokenStorage();
