import 'dart:convert';

import 'package:adban_ai/app/adban_app.dart';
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
import 'package:adban_ai/features/voice/services/voice_interfaces.dart';
import 'package:adban_ai/features/voice/voice_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _WidgetIntelAuth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUserProfile(
      id: 'u-ui-intel',
      email: 'ui@adban.ai',
      displayName: 'Arnob Datta',
      language: SupportedLanguage.en,
      theme: AppThemePreference.dark,
    ),
  );

  @override
  Future<void> hydrateSession() async {}
}

class _FakeIntelStt implements IVoiceSttService {
  @override
  String get providerName => 'fake_stt';
  @override
  Future<bool> initialize() async => true;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<List<String>> availableLocales() async => ['en_US'];
  @override
  Future<void> startListening({
    required SupportedLanguage language,
    required SttResultCallback onResult,
    required VoiceErrorCallback onError,
  }) async {
    onResult('Plan my day', true);
  }

  @override
  Future<void> stopListening() async {}
  @override
  Future<void> cancelListening() async {}
  @override
  Future<void> dispose() async {}
}

class _FakeIntelTts implements IVoiceTtsService {
  @override
  String get providerName => 'fake_tts';
  @override
  Future<void> initialize() async {}
  @override
  Future<void> speak(
    String text, {
    required SupportedLanguage language,
  }) async {}
  @override
  Future<void> stop() async {}
  @override
  void setCallbacks({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceErrorCallback? onError,
  }) {}
  @override
  Future<void> dispose() async {}
}

void main() {
  testWidgets(
    'ChatScreen shows expandable intelligence transparency, pending-consent banner without sensitive content, and en/bn/hi localization',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-ui');

      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/chat/messages')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'conversation': {
                  'id': 'c-1',
                  'title': 'Plan',
                  'language': 'en',
                  'messageCount': 2,
                  'lastMessageAt': '2026-12-15T12:00:00.000Z',
                },
                'userMessage': {
                  'id': 'mu-1',
                  'conversationId': 'c-1',
                  'sequence': 1,
                  'role': 'user',
                  'content': 'My passport is AB123456. Plan my trip.',
                  'language': 'en',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                },
                'assistantMessage': {
                  'id': 'ma-1',
                  'conversationId': 'c-1',
                  'sequence': 2,
                  'role': 'assistant',
                  'content': '[ADBAN Local Mock AI] Planning milestones ready.',
                  'language': 'en',
                  'createdAt': '2026-12-15T12:00:01.000Z',
                },
                'intelligenceMeta': {
                  'detectedIntent': 'planning_or_goal',
                  'languageRegister': 'en',
                  'usedMemoryCount': 2,
                  'inputMode': 'text',
                  'isMockEngine': true,
                },
                'memoryEvents': {'savedCount': 0, 'pendingConsentCount': 1},
              },
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'conversations': const [],
              'memories': const [],
              'counts': {'active': 0, 'pending': 1},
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
      });

      final authClient = AuthApiClient(
        tokenStorage: tokenStorage,
        httpClient: mockHttp,
        isWeb: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesStorageProvider.overrideWithValue(
              InMemoryPreferencesStorage(),
            ),
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            authProvider.overrideWith(_WidgetIntelAuth.new),
            chatApiClientProvider.overrideWithValue(ChatApiClient(authClient)),
            memoryApiClientProvider.overrideWithValue(
              MemoryApiClient(authClient),
            ),
          ],
          child: const AdbanAiApp(
            initialLocation: '/chat',
            splashAutoNavigate: false,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      await tester.enterText(
        find.byType(TextField).last,
        'My passport is AB123456. Plan my trip.',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Intelligence details'), findsOneWidget);
      expect(find.text('Planning & Goal'), findsOneWidget);
      expect(find.text('Personal memory context used (2)'), findsOneWidget);
      expect(
        find.text('Sensitive memory awaiting your approval.'),
        findsOneWidget,
      );
      expect(find.text('Review Memory'), findsOneWidget);

      // Expand details to confirm local mock transparency
      await tester.tap(find.text('Intelligence details'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Local Mock Engine (No external LLM)'), findsOneWidget);

      // Switch to Bangla and Hindi localization
      final container = ProviderScope.containerOf(
        tester.element(find.text('Intelligence details')),
      );
      await container
          .read(appSettingsProvider.notifier)
          .setLanguage(SupportedLanguage.bn);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('ইন্টেলিজেন্স তথ্য'), findsOneWidget);
      expect(find.text('মেমরি দেখুন'), findsOneWidget);

      await container
          .read(appSettingsProvider.notifier)
          .setLanguage(SupportedLanguage.hi);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('इंटेलिजेंस विवरण'), findsOneWidget);
      expect(find.text('मेमोरी देखें'), findsOneWidget);
    },
  );

  testWidgets(
    'VoiceScreen displays backend intelligence metadata on voice reply',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-v-intel');

      final mockHttp = MockClient((request) async {
        if (request.url.path.endsWith('/chat/messages')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'conversation': {
                  'id': 'cv-1',
                  'title': 'Voice Plan',
                  'language': 'en',
                  'messageCount': 2,
                  'lastMessageAt': '2026-12-15T12:00:00.000Z',
                },
                'userMessage': {
                  'id': 'mvu-1',
                  'conversationId': 'cv-1',
                  'sequence': 1,
                  'role': 'user',
                  'content': 'Plan my day',
                  'language': 'en',
                  'inputMode': 'voice',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                },
                'assistantMessage': {
                  'id': 'mva-1',
                  'conversationId': 'cv-1',
                  'sequence': 2,
                  'role': 'assistant',
                  'content': '[ADBAN Local Mock AI] Quick voice plan ready.',
                  'language': 'en',
                  'inputMode': 'voice',
                  'createdAt': '2026-12-15T12:00:01.000Z',
                },
                'intelligenceMeta': {
                  'detectedIntent': 'planning_or_goal',
                  'languageRegister': 'en',
                  'usedMemoryCount': 1,
                  'inputMode':
                      (jsonDecode(request.body)['inputMode'] as String?) ??
                      'voice',
                  'isMockEngine': true,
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

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesStorageProvider.overrideWithValue(
              InMemoryPreferencesStorage(),
            ),
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            authProvider.overrideWith(_WidgetIntelAuth.new),
            chatApiClientProvider.overrideWithValue(ChatApiClient(authClient)),
            voiceSttServiceProvider.overrideWithValue(_FakeIntelStt()),
            voiceTtsServiceProvider.overrideWithValue(_FakeIntelTts()),
          ],
          child: const AdbanAiApp(
            initialLocation: '/voice',
            splashAutoNavigate: false,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Intelligence details'), findsOneWidget);
      expect(find.text('Planning & Goal'), findsOneWidget);
      expect(find.text('Personal memory context used (1)'), findsOneWidget);

      // Regression: text-mode intelligenceMeta must not leak into VoiceScreen
      final container = ProviderScope.containerOf(
        tester.element(find.text('Intelligence details')),
      );
      await container
          .read(activeChatProvider.notifier)
          .sendMessage('Text turn', inputMode: 'text');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Intelligence details'), findsNothing);
    },
  );
}
