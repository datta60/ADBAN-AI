import 'dart:convert';

import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/chat_api_client.dart';
import 'package:adban_ai/core/network/memory_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/chat/chat_provider.dart';
import 'package:adban_ai/features/memory/memory_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Stage5AuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUserProfile(
      id: 'u-intel',
      email: 'intel@adban.ai',
      displayName: 'Arnob Datta',
      language: SupportedLanguage.en,
      theme: AppThemePreference.dark,
    ),
  );

  @override
  Future<void> hydrateSession() async {}

  void switchAccount(String nextId) {
    state = AuthState(
      status: AuthStatus.authenticated,
      user: AuthUserProfile(
        id: nextId,
        email: '$nextId@adban.ai',
        displayName: 'User $nextId',
        language: SupportedLanguage.en,
        theme: AppThemePreference.dark,
      ),
    );
  }

  void logoutNow() {
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

void main() {
  group('ChatIntelligenceMeta & ChatMemoryEvents parsing', () {
    test(
      'parses valid metadata and handles missing/malformed values safely',
      () {
        expect(ChatIntelligenceMeta.tryFromJson(null), isNull);
        expect(ChatIntelligenceMeta.tryFromJson('bad'), isNull);
        expect(
          ChatIntelligenceMeta.tryFromJson({'detectedIntent': 'question'}),
          isNull,
        );

        final meta = ChatIntelligenceMeta.tryFromJson({
          'detectedIntent': 'planning_or_goal',
          'languageRegister': 'banglish',
          'usedMemoryCount': 2,
          'inputMode': 'voice',
          'isMockEngine': true,
        });
        expect(meta, isNotNull);
        expect(meta!.detectedIntent, 'planning_or_goal');
        expect(meta.languageRegister, 'banglish');
        expect(meta.usedMemoryCount, 2);
        expect(meta.inputMode, 'voice');
        expect(meta.isMockEngine, isTrue);

        expect(ChatMemoryEvents.tryFromJson(null), isNull);
        expect(
          ChatMemoryEvents.tryFromJson({
            'savedCount': 0,
            'pendingConsentCount': 0,
          }),
          isNull,
        );
        final events = ChatMemoryEvents.tryFromJson({
          'savedCount': 1,
          'pendingConsentCount': 1,
        });
        expect(events, isNotNull);
        expect(events!.hasEvents, isTrue);
      },
    );
  });

  group('ActiveChatNotifier Stage 5 sync & state clearing', () {
    test('stores intelligenceMeta, refreshes memoryProvider on memoryEvents, and clears on logout/switch', () async {
      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-intel');

      var memoryRefreshCalls = 0;
      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/chat/messages')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'conversation': {
                  'id': 'c-intel',
                  'title': 'Roadmap',
                  'language': 'en',
                  'messageCount': 2,
                  'lastMessageAt': '2026-12-15T12:00:00.000Z',
                },
                'userMessage': {
                  'id': 'mu-1',
                  'conversationId': 'c-intel',
                  'sequence': 1,
                  'role': 'user',
                  'content': 'My name is Arnob. Plan ADBAN AI.',
                  'language': 'en',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                },
                'assistantMessage': {
                  'id': 'ma-1',
                  'conversationId': 'c-intel',
                  'sequence': 2,
                  'role': 'assistant',
                  'content': '[ADBAN Local Mock AI] Plan ready.',
                  'language': 'en',
                  'createdAt': '2026-12-15T12:00:01.000Z',
                },
                'intelligenceMeta': {
                  'detectedIntent': 'planning_or_goal',
                  'languageRegister': 'en',
                  'usedMemoryCount': 1,
                  'inputMode': 'text',
                  'isMockEngine': true,
                },
                'memoryEvents': {'savedCount': 1, 'pendingConsentCount': 0},
              },
            }),
            200,
          );
        }
        if (path.endsWith('/memories') || path.endsWith('/memories/settings')) {
          memoryRefreshCalls += 1;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'memories': const [],
                'counts': {'active': 1, 'pending': 0},
                'nextCursor': null,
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
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final authClient = AuthApiClient(
        tokenStorage: tokenStorage,
        httpClient: mockHttp,
        isWeb: false,
      );
      final authNotifier = _Stage5AuthNotifier();

      final container = ProviderContainer(
        overrides: [
          preferencesStorageProvider.overrideWithValue(
            InMemoryPreferencesStorage(),
          ),
          secureTokenStorageProvider.overrideWithValue(tokenStorage),
          authProvider.overrideWith(() => authNotifier),
          chatApiClientProvider.overrideWithValue(ChatApiClient(authClient)),
          memoryApiClientProvider.overrideWithValue(
            MemoryApiClient(authClient),
          ),
        ],
      );
      addTearDown(container.dispose);

      final ok = await container
          .read(activeChatProvider.notifier)
          .sendMessage('My name is Arnob. Plan ADBAN AI.');
      expect(ok, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final chatState = container.read(activeChatProvider);
      expect(
        chatState.lastIntelligenceMeta?.detectedIntent,
        'planning_or_goal',
      );
      expect(chatState.lastIntelligenceMeta?.usedMemoryCount, 1);
      expect(chatState.lastMemoryEvents?.savedCount, 1);
      expect(chatState.messageIntelligence['ma-1']?.isMockEngine, isTrue);
      expect(memoryRefreshCalls, greaterThan(0));

      // Account switch clears chat intelligence state
      authNotifier.switchAccount('u-other');
      expect(container.read(activeChatProvider).lastIntelligenceMeta, isNull);
      expect(container.read(activeChatProvider).lastMemoryEvents, isNull);
      expect(container.read(activeChatProvider).messageIntelligence, isEmpty);

      // Logout clears chat intelligence state
      await container
          .read(activeChatProvider.notifier)
          .sendMessage('Another turn');
      expect(
        container.read(activeChatProvider).lastIntelligenceMeta,
        isNotNull,
      );
      authNotifier.logoutNow();
      expect(container.read(activeChatProvider).lastIntelligenceMeta, isNull);
      expect(container.read(activeChatProvider).messages, isEmpty);
    });
  });
}
