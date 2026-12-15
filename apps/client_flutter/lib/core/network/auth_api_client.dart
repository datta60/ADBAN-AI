import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';
import '../storage/secure_token_storage.dart';
import 'http_client_factory.dart';

class AuthApiException implements Exception {
  const AuthApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  final int statusCode;
  final String code;
  final String message;

  @override
  String toString() => 'AuthApiException($statusCode, $code): $message';
}

class AuthUserProfile {
  const AuthUserProfile({
    required this.id,
    required this.email,
    required this.displayName,
    required this.language,
    required this.theme,
  });

  final String id;
  final String email;
  final String displayName;
  final SupportedLanguage language;
  final AppThemePreference theme;

  factory AuthUserProfile.fromJson(Map<String, dynamic> json) {
    final prefs =
        (json['preferences'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final themeStr = prefs['theme'] as String? ?? 'dark';
    return AuthUserProfile(
      id: json['id'] as String,
      email: json['email'] as String,
      displayName: json['displayName'] as String,
      language: SupportedLanguage.fromCode(prefs['language'] as String?),
      theme: AppThemePreference.values.firstWhere(
        (t) => t.name == themeStr,
        orElse: () => AppThemePreference.dark,
      ),
    );
  }
}

class AuthApiClient {
  AuthApiClient({
    required this.tokenStorage,
    http.Client? httpClient,
    this.baseUrl = 'http://localhost:4000/api/v1',
    bool? isWeb,
  }) : _client = httpClient ?? createPlatformHttpClient(),
       _isWeb = isWeb ?? kIsWeb;

  final SecureTokenStorage tokenStorage;
  final http.Client _client;
  final String baseUrl;
  final bool _isWeb;
  Completer<bool>? _refreshInFlight;

  String get _platformHeader => _isWeb ? 'web' : 'native';

  Map<String, String> _baseHeaders({
    SupportedLanguage language = SupportedLanguage.en,
    String? accessToken,
    String? csrfToken,
  }) {
    return {
      'Content-Type': 'application/json',
      'X-Client-Platform': _platformHeader,
      'X-ADBAN-Lang': language.code,
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
      if (csrfToken != null && csrfToken.isNotEmpty) 'X-CSRF-Token': csrfToken,
    };
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw AuthApiException(
        statusCode: response.statusCode,
        code: 'INVALID_RESPONSE',
        message: 'Invalid server response (${response.statusCode}).',
      );
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        decoded['success'] == true) {
      return (decoded['data'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    }

    final error = (decoded['error'] as Map<String, dynamic>?) ?? {};
    throw AuthApiException(
      statusCode: response.statusCode,
      code: (error['code'] as String?) ?? 'REQUEST_FAILED',
      message:
          (error['message'] as String?) ?? 'Authentication request failed.',
    );
  }

  Future<AuthUserProfile> _persistSessionData(Map<String, dynamic> data) async {
    final accessToken = data['accessToken'] as String?;
    final refreshToken = data['refreshToken'] as String?;
    final csrfToken = data['csrfToken'] as String?;
    final userJson = data['user'] as Map<String, dynamic>;

    await tokenStorage.writeAccessToken(accessToken);
    if (!_isWeb && refreshToken != null) {
      await tokenStorage.writeRefreshToken(refreshToken);
    }
    if (csrfToken != null) {
      await tokenStorage.writeCsrfToken(csrfToken);
    }

    return AuthUserProfile.fromJson(userJson);
  }

  Future<AuthUserProfile> register({
    required String email,
    required String password,
    required String displayName,
    required SupportedLanguage preferredLanguage,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/auth/register'),
          headers: _baseHeaders(language: preferredLanguage),
          body: jsonEncode({
            'email': email,
            'password': password,
            'displayName': displayName,
            'preferredLanguage': preferredLanguage.code,
            'deviceInfo': {'platform': _isWeb ? 'web' : 'macos'},
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = _decodeResponse(response);
    return _persistSessionData(data);
  }

  Future<AuthUserProfile> login({
    required String email,
    required String password,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final response = await _client
        .post(
          Uri.parse('$baseUrl/auth/login'),
          headers: _baseHeaders(language: language),
          body: jsonEncode({
            'email': email,
            'password': password,
            'deviceInfo': {'platform': _isWeb ? 'web' : 'macos'},
          }),
        )
        .timeout(const Duration(seconds: 8));

    final data = _decodeResponse(response);
    return _persistSessionData(data);
  }

  Future<AuthUserProfile?> refreshSession({
    SupportedLanguage language = SupportedLanguage.en,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (_refreshInFlight != null) {
      final ok = await _refreshInFlight!.future;
      if (!ok) return null;
      return getMe(language: language);
    }

    final completer = Completer<bool>();
    _refreshInFlight = completer;

    try {
      final refreshToken = await tokenStorage.readRefreshToken();
      final csrfToken = await tokenStorage.readCsrfToken();

      if (!_isWeb && (refreshToken == null || refreshToken.isEmpty)) {
        completer.complete(false);
        return null;
      }

      final response = await _client
          .post(
            Uri.parse('$baseUrl/auth/refresh'),
            headers: _baseHeaders(
              language: language,
              csrfToken: _isWeb ? csrfToken : null,
            ),
            body: jsonEncode(
              _isWeb ? <String, dynamic>{} : {'refreshToken': refreshToken},
            ),
          )
          .timeout(timeout);

      final data = _decodeResponse(response);
      final user = await _persistSessionData(data);
      completer.complete(true);
      return user;
    } catch (_) {
      await tokenStorage.clearAll();
      if (!completer.isCompleted) {
        completer.complete(false);
      }
      return null;
    } finally {
      _refreshInFlight = null;
    }
  }

  Future<Map<String, dynamic>> _authorizedRequest(
    Future<http.Response> Function(String? accessToken) send, {
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final token = await tokenStorage.readAccessToken();
    var response = await send(token).timeout(const Duration(seconds: 8));

    if (response.statusCode == 401) {
      final refreshed = await refreshSession(language: language);
      if (refreshed != null) {
        final nextToken = await tokenStorage.readAccessToken();
        response = await send(nextToken).timeout(const Duration(seconds: 8));
      }
    }

    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> authorizedGet(
    String path, {
    SupportedLanguage language = SupportedLanguage.en,
  }) {
    return _authorizedRequest(
      (token) => _client.get(
        Uri.parse('$baseUrl$path'),
        headers: _baseHeaders(language: language, accessToken: token),
      ),
      language: language,
    );
  }

  Future<Map<String, dynamic>> authorizedPost(
    String path, {
    Map<String, dynamic>? body,
    SupportedLanguage language = SupportedLanguage.en,
  }) {
    return _authorizedRequest(
      (token) => _client.post(
        Uri.parse('$baseUrl$path'),
        headers: _baseHeaders(language: language, accessToken: token),
        body: jsonEncode(body ?? <String, dynamic>{}),
      ),
      language: language,
    );
  }

  Future<Map<String, dynamic>> authorizedPatch(
    String path, {
    required Map<String, dynamic> body,
    SupportedLanguage language = SupportedLanguage.en,
  }) {
    return _authorizedRequest(
      (token) => _client.patch(
        Uri.parse('$baseUrl$path'),
        headers: _baseHeaders(language: language, accessToken: token),
        body: jsonEncode(body),
      ),
      language: language,
    );
  }

  Future<Map<String, dynamic>> authorizedDelete(
    String path, {
    SupportedLanguage language = SupportedLanguage.en,
  }) {
    return _authorizedRequest(
      (token) => _client.delete(
        Uri.parse('$baseUrl$path'),
        headers: _baseHeaders(language: language, accessToken: token),
      ),
      language: language,
    );
  }

  Future<AuthUserProfile> getMe({
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authorizedRequest(
      (token) => _client.get(
        Uri.parse('$baseUrl/users/me'),
        headers: _baseHeaders(language: language, accessToken: token),
      ),
      language: language,
    );
    return AuthUserProfile.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<AuthUserProfile> updateProfile({
    String? displayName,
    SupportedLanguage? language,
    AppThemePreference? theme,
  }) async {
    final activeLang = language ?? SupportedLanguage.en;
    final body = <String, dynamic>{
      'displayName': ?displayName,
      if (language != null || theme != null)
        'preferences': {
          if (language != null) 'language': language.code,
          if (theme != null) 'theme': theme.name,
        },
    };

    final data = await _authorizedRequest(
      (token) => _client.patch(
        Uri.parse('$baseUrl/users/me'),
        headers: _baseHeaders(language: activeLang, accessToken: token),
        body: jsonEncode(body),
      ),
      language: activeLang,
    );
    return AuthUserProfile.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    await _authorizedRequest(
      (token) => _client.patch(
        Uri.parse('$baseUrl/users/me/password'),
        headers: _baseHeaders(language: language, accessToken: token),
        body: jsonEncode({
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        }),
      ),
      language: language,
    );
    await tokenStorage.clearAll();
  }

  Future<void> logout({
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    try {
      final refreshToken = await tokenStorage.readRefreshToken();
      final csrfToken = await tokenStorage.readCsrfToken();
      await _client
          .post(
            Uri.parse('$baseUrl/auth/logout'),
            headers: _baseHeaders(
              language: language,
              csrfToken: _isWeb ? csrfToken : null,
            ),
            body: jsonEncode(
              _isWeb ? <String, dynamic>{} : {'refreshToken': ?refreshToken},
            ),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Clear local credentials even if server is unreachable
    } finally {
      await tokenStorage.clearAll();
    }
  }

  Future<void> logoutAll({
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    try {
      final csrfToken = await tokenStorage.readCsrfToken();
      await _authorizedRequest(
        (token) => _client.post(
          Uri.parse('$baseUrl/auth/logout-all'),
          headers: _baseHeaders(
            language: language,
            accessToken: token,
            csrfToken: _isWeb ? csrfToken : null,
          ),
          body: jsonEncode(<String, dynamic>{}),
        ),
        language: language,
      );
    } finally {
      await tokenStorage.clearAll();
    }
  }
}
