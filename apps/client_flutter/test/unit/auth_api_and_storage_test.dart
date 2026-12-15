import 'dart:convert';

import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage_web.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('WebMemoryTokenStorage', () {
    test(
      'never persists refreshToken while keeping access/csrf in memory',
      () async {
        final storage = WebMemoryTokenStorage();
        await storage.writeAccessToken('acc-1');
        await storage.writeCsrfToken('csrf-1');
        await storage.writeRefreshToken('should-not-persist');

        expect(await storage.readAccessToken(), 'acc-1');
        expect(await storage.readCsrfToken(), 'csrf-1');
        expect(await storage.readRefreshToken(), isNull);
      },
    );
  });

  group('AuthApiClient', () {
    test(
      'login stores tokens in native mode and retries 401 via refresh',
      () async {
        final storage = InMemoryTokenStorage();
        var meCalls = 0;

        final mockHttp = MockClient((request) async {
          if (request.url.path.endsWith('/auth/login')) {
            expect(request.headers['X-Client-Platform'], 'native');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'access-1',
                  'refreshToken': 'refresh-1',
                  'user': {
                    'id': 'u1',
                    'email': 'arnob@adban.ai',
                    'displayName': 'Arnob Datta',
                    'preferences': {'language': 'bn', 'theme': 'dark'},
                  },
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/auth/refresh')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['refreshToken'], 'refresh-1');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'access-2',
                  'refreshToken': 'refresh-2',
                  'user': {
                    'id': 'u1',
                    'email': 'arnob@adban.ai',
                    'displayName': 'Arnob Datta',
                    'preferences': {'language': 'bn', 'theme': 'dark'},
                  },
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/users/me')) {
            meCalls++;
            if (meCalls == 1) {
              expect(request.headers['Authorization'], 'Bearer access-1');
              return http.Response(
                jsonEncode({
                  'success': false,
                  'error': {'code': 'TOKEN_EXPIRED', 'message': 'Expired'},
                }),
                401,
              );
            }
            expect(request.headers['Authorization'], 'Bearer access-2');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'u1',
                    'email': 'arnob@adban.ai',
                    'displayName': 'Arnob Datta',
                    'preferences': {'language': 'bn', 'theme': 'dark'},
                  },
                },
              }),
              200,
            );
          }

          return http.Response('{}', 404);
        });

        final client = AuthApiClient(
          tokenStorage: storage,
          httpClient: mockHttp,
          isWeb: false,
        );

        final loggedIn = await client.login(
          email: 'arnob@adban.ai',
          password: 'Password123',
          language: SupportedLanguage.bn,
        );
        expect(loggedIn.displayName, 'Arnob Datta');
        expect(await storage.readRefreshToken(), 'refresh-1');

        final profile = await client.getMe(language: SupportedLanguage.bn);
        expect(profile.email, 'arnob@adban.ai');
        expect(meCalls, 2);
        expect(await storage.readAccessToken(), 'access-2');
        expect(await storage.readRefreshToken(), 'refresh-2');
      },
    );

    test(
      'web mode sends X-CSRF-Token on refresh and clears tokens on logout',
      () async {
        final storage = WebMemoryTokenStorage();
        final mockHttp = MockClient((request) async {
          if (request.url.path.endsWith('/auth/login')) {
            expect(request.headers['X-Client-Platform'], 'web');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'web-acc-1',
                  'csrfToken': 'csrf-1',
                  'user': {
                    'id': 'u1',
                    'email': 'arnob@adban.ai',
                    'displayName': 'Arnob Datta',
                    'preferences': {'language': 'en', 'theme': 'dark'},
                  },
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/auth/refresh')) {
            expect(request.headers['X-Client-Platform'], 'web');
            expect(request.headers['X-CSRF-Token'], 'csrf-1');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'accessToken': 'web-acc-2',
                  'csrfToken': 'csrf-2',
                  'user': {
                    'id': 'u1',
                    'email': 'arnob@adban.ai',
                    'displayName': 'Arnob Datta',
                    'preferences': {'language': 'en', 'theme': 'dark'},
                  },
                },
              }),
              200,
            );
          }

          if (request.url.path.endsWith('/auth/logout')) {
            expect(request.headers['X-CSRF-Token'], 'csrf-2');
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'loggedOut': true},
              }),
              200,
            );
          }

          return http.Response('{}', 404);
        });

        final client = AuthApiClient(
          tokenStorage: storage,
          httpClient: mockHttp,
          isWeb: true,
        );

        await client.login(email: 'arnob@adban.ai', password: 'Password123');
        expect(await storage.readCsrfToken(), 'csrf-1');

        final refreshed = await client.refreshSession();
        expect(refreshed?.email, 'arnob@adban.ai');
        expect(await storage.readCsrfToken(), 'csrf-2');

        await client.logout();
        expect(await storage.readAccessToken(), isNull);
        expect(await storage.readCsrfToken(), isNull);
      },
    );
  });

  group('Release-mode offline preview protection', () {
    test('blocks localPreview when isDebugMode is false', () {
      expect(
        canAccessWorkspaceForMode(
          status: AuthStatus.localPreview,
          isDebugMode: false,
        ),
        isFalse,
      );
      expect(
        canAccessWorkspaceForMode(
          status: AuthStatus.localPreview,
          isDebugMode: true,
        ),
        isTrue,
      );
      expect(
        canAccessWorkspaceForMode(
          status: AuthStatus.authenticated,
          isDebugMode: false,
        ),
        isTrue,
      );
    });
  });
}
