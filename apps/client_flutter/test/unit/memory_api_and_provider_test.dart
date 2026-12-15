import 'dart:convert';

import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/memory_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/memory/memory_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SwitchableAuthNotifier extends AuthNotifier {
  _SwitchableAuthNotifier(this._initialUserId);

  final String _initialUserId;

  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: AuthUserProfile(
      id: _initialUserId,
      email: '$_initialUserId@adban.ai',
      displayName: 'User $_initialUserId',
      language: SupportedLanguage.en,
      theme: AppThemePreference.dark,
    ),
  );

  @override
  Future<void> hydrateSession() async {}

  void switchUser(String newUserId) {
    state = AuthState(
      status: AuthStatus.authenticated,
      user: AuthUserProfile(
        id: newUserId,
        email: '$newUserId@adban.ai',
        displayName: 'User $newUserId',
        language: SupportedLanguage.en,
        theme: AppThemePreference.dark,
      ),
    );
  }

  void forceLogout() {
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

Map<String, dynamic> _memJson(
  String id,
  String content, {
  String category = 'fact',
  String status = 'active',
  bool isPinned = false,
  bool isSensitive = false,
}) => {
  'id': id,
  'category': category,
  'content': content,
  'normalizedKey': '$category:$id',
  'keywords': const <String>[],
  'language': 'en',
  'sourceType': 'manual',
  'confidence': 1.0,
  'status': status,
  'isPinned': isPinned,
  'isSensitive': isSensitive,
  'lastAccessedAt': null,
  'accessCount': 0,
  'expiresAt': null,
  'createdAt': '2026-12-15T12:00:00.000Z',
  'updatedAt': '2026-12-15T12:00:00.000Z',
};

void main() {
  group('MemoryApiClient', () {
    test('calls all memory endpoints, retries 401 via refresh, and surfaces API errors', () async {
      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('expired-acc');
      await storage.writeRefreshToken('ref-1');

      var refreshed = false;
      final mockClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/auth/refresh')) {
          refreshed = true;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': 'fresh-acc',
                'refreshToken': 'ref-2',
                'user': {
                  'id': 'u1',
                  'email': 'u1@adban.ai',
                  'displayName': 'Arnob',
                  'preferences': {'language': 'en', 'theme': 'dark'},
                },
              },
            }),
            200,
          );
        }

        if (request.headers['Authorization'] == 'Bearer expired-acc') {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {'code': 'AUTH_EXPIRED', 'message': 'Expired'},
            }),
            401,
          );
        }

        if (path.endsWith('/memories/settings') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'settings': {
                  'memoryEnabled': true,
                  'autoExtractEnabled': true,
                  'askBeforeSavingSensitive': true,
                  'retentionDays': 90,
                },
              },
            }),
            200,
          );
        }

        if (path.endsWith('/memories/settings') && request.method == 'PATCH') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'settings': {
                  'memoryEnabled': false,
                  'autoExtractEnabled': true,
                  'askBeforeSavingSensitive': true,
                  'retentionDays': null,
                },
              },
            }),
            200,
          );
        }

        if (path.endsWith('/memories') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memories': [_memJson('m1', 'Prefers dark mode')],
                'counts': {'active': 1, 'pending': 0},
                'nextCursor': '2026-12-15T11:00:00.000Z',
              },
            }),
            200,
          );
        }

        if (path.endsWith('/memories') && request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'memory': _memJson('m2', 'Lives in Dhaka')},
            }),
            201,
          );
        }

        if (path.endsWith('/memories/m2') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'memory': _memJson('m2', 'Lives in Dhaka')},
            }),
            200,
          );
        }

        if (path.endsWith('/memories/m2/pin')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memory': _memJson('m2', 'Lives in Dhaka', isPinned: true),
              },
            }),
            200,
          );
        }

        if (path.endsWith('/memories/m2/approve')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'memory': _memJson('m2', 'Lives in Dhaka')},
            }),
            200,
          );
        }

        if (path.endsWith('/memories/m2/dismiss')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'dismissed': true, 'id': 'm2'},
            }),
            200,
          );
        }

        if (path.endsWith('/memories/m2') && request.method == 'PATCH') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'memory': _memJson('m2', 'Lives in Sylhet')},
            }),
            200,
          );
        }

        if (path.endsWith('/memories/m2') && request.method == 'DELETE') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'deleted': true, 'id': 'm2'},
            }),
            200,
          );
        }

        if (path.endsWith('/memories') && request.method == 'DELETE') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'deletedCount': 2},
            }),
            200,
          );
        }

        if (path.endsWith('/memories/rate-limited')) {
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {
                'code': 'RATE_LIMIT_EXCEEDED',
                'message': 'Too many requests',
              },
            }),
            429,
          );
        }

        return http.Response(
          jsonEncode({
            'success': false,
            'error': {'code': 'DATABASE_UNAVAILABLE', 'message': 'DB down'},
          }),
          503,
        );
      });

      final api = MemoryApiClient(
        AuthApiClient(
          tokenStorage: storage,
          httpClient: mockClient,
          isWeb: false,
        ),
      );

      final page = await api.listMemories(query: 'dark');
      expect(refreshed, isTrue);
      expect(page.memories.single.content, 'Prefers dark mode');
      expect(page.nextCursor, isNotNull);

      final created = await api.createMemory(
        category: MemoryCategoryType.profile,
        content: 'Lives in Dhaka',
      );
      expect(created.id, 'm2');

      expect((await api.getMemory('m2')).id, 'm2');
      expect((await api.setPinned('m2', true)).isPinned, isTrue);
      expect(
        (await api.updateMemory('m2', content: 'Lives in Sylhet')).content,
        'Lives in Sylhet',
      );
      expect((await api.approveMemory('m2')).status, 'active');
      await api.dismissMemory('m2');
      await api.deleteMemory('m2');
      expect(await api.clearMemories(), 2);

      final s1 = await api.getSettings();
      expect(s1.retentionDays, 90);
      final s2 = await api.updateSettings(
        memoryEnabled: false,
        clearRetentionDays: true,
      );
      expect(s2.memoryEnabled, isFalse);
      expect(s2.retentionDays, isNull);

      await expectLater(
        () => api.getMemory('rate-limited'),
        throwsA(
          isA<AuthApiException>().having((e) => e.statusCode, 'status', 429),
        ),
      );
      await expectLater(
        () => api.getMemory('db-down'),
        throwsA(
          isA<AuthApiException>().having((e) => e.statusCode, 'status', 503),
        ),
      );
    });
  });

  group('MemoryNotifier', () {
    test('supports CRUD, pagination, approve/dismiss, settings, and clears state on logout/account switch', () async {
      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-mem');

      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/memories/settings') && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'settings': {
                  'memoryEnabled': true,
                  'autoExtractEnabled': true,
                  'askBeforeSavingSensitive': true,
                  'retentionDays': null,
                },
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories/settings') && request.method == 'PATCH') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'settings': {
                  'memoryEnabled': true,
                  'autoExtractEnabled': false,
                  'askBeforeSavingSensitive': true,
                  'retentionDays': 30,
                },
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories') && request.method == 'GET') {
          final status = request.url.queryParameters['status'] ?? 'active';
          final cursor = request.url.queryParameters['cursor'];
          if (status == 'pending_consent') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'memories': [
                    _memJson(
                      'p1',
                      'Sensitive passport',
                      status: 'pending_consent',
                      isSensitive: true,
                    ),
                  ],
                  'counts': {'active': 1, 'pending': 1},
                  'nextCursor': null,
                },
              }),
              200,
            );
          }
          if (cursor != null) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'memories': [_memJson('m-page2', 'Page 2 memory')],
                  'counts': {'active': 2, 'pending': 1},
                  'nextCursor': null,
                },
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memories': [_memJson('m1', 'Active memory 1')],
                'counts': {'active': 2, 'pending': 1},
                'nextCursor': 'cursor-1',
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories') && request.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'memory': _memJson('m-new', 'Created memory')},
            }),
            201,
          );
        }
        if (path.endsWith('/memories/p1/approve')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memory': _memJson('p1', 'Approved memory', isSensitive: true),
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories/m1/pin')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memory': _memJson('m1', 'Active memory 1', isPinned: true),
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories') && request.method == 'DELETE') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'deletedCount': 3},
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final api = MemoryApiClient(
        AuthApiClient(
          tokenStorage: tokenStorage,
          httpClient: mockHttp,
          isWeb: false,
        ),
      );
      final authNotifier = _SwitchableAuthNotifier('user-1');

      final container = ProviderContainer(
        overrides: [
          preferencesStorageProvider.overrideWithValue(
            InMemoryPreferencesStorage(),
          ),
          secureTokenStorageProvider.overrideWithValue(tokenStorage),
          authProvider.overrideWith(() => authNotifier),
          memoryApiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(memoryProvider.notifier);
      await notifier.refresh();

      var st = container.read(memoryProvider);
      expect(st.activeMemories.length, 1);
      expect(st.pendingMemories.length, 1);
      expect(st.nextCursor, 'cursor-1');

      await notifier.loadMore();
      st = container.read(memoryProvider);
      expect(st.activeMemories.length, 2);
      expect(st.nextCursor, isNull);

      expect(
        await notifier.createMemory(
          category: MemoryCategoryType.fact,
          content: 'Created memory',
        ),
        isTrue,
      );
      expect(await notifier.togglePin(st.activeMemories.first), isTrue);
      expect(await notifier.approvePending('p1'), isTrue);
      expect(container.read(memoryProvider).pendingMemories, isEmpty);

      expect(
        await notifier.updateSettings(
          autoExtractEnabled: false,
          retentionDays: 30,
        ),
        isTrue,
      );
      expect(container.read(memoryProvider).settings.retentionDays, 30);

      // Account switch must immediately clear private memory state
      authNotifier.switchUser('user-2');
      expect(container.read(memoryProvider).activeMemories, isEmpty);
      expect(container.read(memoryProvider).pendingMemories, isEmpty);

      // Re-load and test logout clearing
      await container.read(memoryProvider.notifier).refresh();
      expect(container.read(memoryProvider).activeMemories, isNotEmpty);
      authNotifier.forceLogout();
      expect(container.read(memoryProvider).activeMemories, isEmpty);
    });
  });
}
