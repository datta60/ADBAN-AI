import 'dart:async';
import 'dart:convert';

import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/chat_api_client.dart';
import 'package:adban_ai/core/network/voice_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/chat/chat_provider.dart';
import 'package:adban_ai/features/voice/services/voice_interfaces.dart';
import 'package:adban_ai/features/voice/voice_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeSttService implements IVoiceSttService {
  _FakeSttService({this.grantPermission = true, this.initOk = true});

  final bool grantPermission;
  final bool initOk;
  bool cancelled = false;
  bool stopped = false;

  @override
  String get providerName => 'fake_stt';

  @override
  Future<bool> initialize() async => initOk;

  @override
  Future<bool> hasPermission() async => grantPermission;

  @override
  Future<bool> requestPermission() async => grantPermission;

  @override
  Future<List<String>> availableLocales() async => ['en_US', 'bn_BD', 'hi_IN'];

  @override
  Future<void> startListening({
    required SupportedLanguage language,
    required SttResultCallback onResult,
    required VoiceErrorCallback onError,
  }) async {
    onResult('Hello ADBAN', true);
  }

  @override
  Future<void> stopListening() async {
    stopped = true;
  }

  @override
  Future<void> cancelListening() async {
    cancelled = true;
  }

  @override
  Future<void> dispose() async {}
}

class _FakeTtsService implements IVoiceTtsService {
  bool stopped = false;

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
  Future<void> stop() async {
    stopped = true;
  }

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
  group('VoiceLanguageConfig', () {
    test('maps strictly en, bn (bn-BD + bn-IN fallback), and hi', () {
      expect(
        VoiceLanguageConfig.forLanguage(SupportedLanguage.en).primarySttLocale,
        'en_US',
      );
      final bn = VoiceLanguageConfig.forLanguage(SupportedLanguage.bn);
      expect(bn.primarySttLocale, 'bn_BD');
      expect(bn.fallbackLocales, contains('bn_IN'));
      expect(
        VoiceLanguageConfig.forLanguage(SupportedLanguage.hi).primarySttLocale,
        'hi_IN',
      );
    });
  });

  group('VoiceSessionController', () {
    test('defaults to idle with continuousMode OFF and blocks listening if mic denied', () async {
      final deniedStt = _FakeSttService(grantPermission: false, initOk: true);
      final container = ProviderContainer(
        overrides: [
          preferencesStorageProvider.overrideWithValue(
            InMemoryPreferencesStorage(),
          ),
          voiceSttServiceProvider.overrideWithValue(deniedStt),
          voiceTtsServiceProvider.overrideWithValue(_FakeTtsService()),
        ],
      );
      addTearDown(container.dispose);

      final initial = container.read(voiceSessionProvider);
      expect(initial.phase, VoiceConversationPhase.idle);
      expect(initial.continuousMode, isFalse);
      expect(initial.isMicActive, isFalse);

      final started = await container
          .read(voiceSessionProvider.notifier)
          .startListening();
      expect(started, isFalse);

      final after = container.read(voiceSessionProvider);
      expect(after.phase, VoiceConversationPhase.error);
      expect(after.isMicActive, isFalse);
    });

    test('supports start, mute, and interrupt cleanly', () async {
      final fakeStt = _FakeSttService(grantPermission: true);
      final fakeTts = _FakeTtsService();
      final container = ProviderContainer(
        overrides: [
          preferencesStorageProvider.overrideWithValue(
            InMemoryPreferencesStorage(),
          ),
          voiceSttServiceProvider.overrideWithValue(fakeStt),
          voiceTtsServiceProvider.overrideWithValue(fakeTts),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(voiceSessionProvider.notifier);
      final started = await notifier.startListening();
      expect(started, isTrue);
      expect(
        container.read(voiceSessionProvider).finalTranscript,
        'Hello ADBAN',
      );

      await notifier.toggleMute();
      expect(container.read(voiceSessionProvider).isMuted, isTrue);
      expect(fakeStt.cancelled, isTrue);

      await notifier.interrupt();
      expect(fakeTts.stopped, isTrue);
      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.idle,
      );
    });
  });

  group('VoiceApiClient', () {
    test('fetches voice capabilities from /voice/capabilities', () async {
      final storage = InMemoryTokenStorage();
      await storage.writeAccessToken('acc-1');

      final mockClient = MockClient((request) async {
        expect(request.url.path.endsWith('/voice/capabilities'), isTrue);
        expect(request.headers['Authorization'], 'Bearer acc-1');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'providerMode': 'device_local',
              'supportedLanguages': ['en', 'bn', 'hi'],
              'privacyGuarantees': {
                'explicitUserConsentRequired': true,
                'continuousListeningDefault': false,
                'rawAudioUploadedToServer': false,
              },
            },
          }),
          200,
        );
      });

      final api = VoiceApiClient(
        AuthApiClient(
          tokenStorage: storage,
          httpClient: mockClient,
          isWeb: false,
        ),
      );

      final caps = await api.getCapabilities(language: SupportedLanguage.bn);
      expect(caps.providerMode, 'device_local');
      expect(caps.continuousListeningDefault, isFalse);
      expect(caps.rawAudioUploadedToServer, isFalse);
      expect(caps.supportedLanguages.length, 3);
    });
  });

  group('Voice-to-Chat Stage 5 Integration', () {
    test('submits final transcript with inputMode voice, unifies text+voice history, and speaks reply', () async {
      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-stage5');

      final sentBodies = <Map<String, dynamic>>[];
      var seq = 0;
      final mockHttp = MockClient((request) async {
        if (request.url.path.endsWith('/chat/messages')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          sentBodies.add(body);
          seq += 1;
          final userSeq = seq;
          seq += 1;
          final assistantSeq = seq;
          final mode = (body['inputMode'] as String?) ?? 'text';
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'conversation': {
                  'id': 'conv-unified-1',
                  'title': 'Unified Chat',
                  'language': 'en',
                  'messageCount': assistantSeq,
                  'lastMessageAt': '2026-12-15T12:00:00.000Z',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                  'updatedAt': '2026-12-15T12:00:00.000Z',
                },
                'userMessage': {
                  'id': 'm-$userSeq',
                  'conversationId': 'conv-unified-1',
                  'sequence': userSeq,
                  'role': 'user',
                  'content': body['content'],
                  'language': 'en',
                  'inputMode': mode,
                  'createdAt': '2026-12-15T12:00:00.000Z',
                },
                'assistantMessage': {
                  'id': 'm-$assistantSeq',
                  'conversationId': 'conv-unified-1',
                  'sequence': assistantSeq,
                  'role': 'assistant',
                  'content': 'Reply to: ${body['content']}',
                  'language': 'en',
                  'inputMode': mode,
                  'createdAt': '2026-12-15T12:00:01.000Z',
                  'aiMeta': {'provider': 'mock', 'model': 'adban-mock-v1'},
                },
              },
            }),
            200,
          );
        }
        return http.Response('{"success":true,"data":{}}', 200);
      });

      final chatClient = ChatApiClient(
        AuthApiClient(
          tokenStorage: tokenStorage,
          httpClient: mockHttp,
          isWeb: false,
        ),
      );
      final stt = _ScriptableSttService();
      final tts = _ScriptableTtsService();

      final container = ProviderContainer(
        overrides: [
          preferencesStorageProvider.overrideWithValue(
            InMemoryPreferencesStorage(),
          ),
          secureTokenStorageProvider.overrideWithValue(tokenStorage),
          authProvider.overrideWith(_AuthenticatedTestAuthNotifier.new),
          chatApiClientProvider.overrideWithValue(chatClient),
          voiceSttServiceProvider.overrideWithValue(stt),
          voiceTtsServiceProvider.overrideWithValue(tts),
        ],
      );
      addTearDown(container.dispose);

      // 1. Send a text message first
      final textOk = await container
          .read(activeChatProvider.notifier)
          .sendMessage('Hello via text');
      expect(textOk, isTrue);
      expect(sentBodies.last['inputMode'], 'text');

      // 2. Start voice listening and emit empty + duplicate final transcripts
      final voice = container.read(voiceSessionProvider.notifier);
      await voice.startListening();
      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.listening,
      );

      // Empty transcript ignored and returns cleanly to idle
      stt.emit('   ', true);
      await Future<void>.delayed(Duration.zero);
      expect(sentBodies.length, 1);
      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.idle,
      );

      // Start listening again; first final transcript triggers submission; second duplicate is ignored
      await voice.startListening();
      stt.emit('Hello via voice', true);
      stt.emit('Hello via voice', true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(sentBodies.length, 2);
      expect(sentBodies[1]['inputMode'], 'voice');
      expect(sentBodies[1]['conversationId'], 'conv-unified-1');
      expect(tts.spokenTexts, ['Reply to: Hello via voice']);
      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.speaking,
      );

      // 3. Complete TTS with continuousMode OFF -> returns to idle
      tts.completePlayback();
      await Future<void>.delayed(Duration.zero);
      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.idle,
      );
      expect(stt.startCount, 2);

      // 4. Unified conversation history holds both text and voice turns
      final msgs = container.read(activeChatProvider).messages;
      expect(msgs.length, 4);
      expect(msgs[0].inputMode, 'text');
      expect(msgs[2].inputMode, 'voice');
    });

    test('continuousMode ON restarts listening after TTS completes, and API failure enters error without TTS', () async {
      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-stage5-cont');

      var shouldFail = false;
      final mockHttp = MockClient((request) async {
        if (shouldFail) {
          return http.Response(
            jsonEncode({'success': false, 'message': 'Server error'}),
            500,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'conversation': {
                'id': 'conv-c1',
                'title': 'Continuous',
                'language': 'en',
                'messageCount': 2,
                'lastMessageAt': '2026-12-15T12:00:00.000Z',
                'createdAt': '2026-12-15T12:00:00.000Z',
                'updatedAt': '2026-12-15T12:00:00.000Z',
              },
              'userMessage': {
                'id': 'mu-1',
                'conversationId': 'conv-c1',
                'sequence': 1,
                'role': 'user',
                'content': 'Continue',
                'language': 'en',
                'inputMode': 'voice',
                'createdAt': '2026-12-15T12:00:00.000Z',
              },
              'assistantMessage': {
                'id': 'ma-1',
                'conversationId': 'conv-c1',
                'sequence': 2,
                'role': 'assistant',
                'content': 'Continuing now.',
                'language': 'en',
                'inputMode': 'voice',
                'createdAt': '2026-12-15T12:00:01.000Z',
                'aiMeta': {'provider': 'mock', 'model': 'adban-mock-v1'},
              },
            },
          }),
          200,
        );
      });

      final chatClient = ChatApiClient(
        AuthApiClient(
          tokenStorage: tokenStorage,
          httpClient: mockHttp,
          isWeb: false,
        ),
      );
      final stt = _ScriptableSttService();
      final tts = _ScriptableTtsService();

      final container = ProviderContainer(
        overrides: [
          preferencesStorageProvider.overrideWithValue(
            InMemoryPreferencesStorage(),
          ),
          secureTokenStorageProvider.overrideWithValue(tokenStorage),
          authProvider.overrideWith(_AuthenticatedTestAuthNotifier.new),
          chatApiClientProvider.overrideWithValue(chatClient),
          voiceSttServiceProvider.overrideWithValue(stt),
          voiceTtsServiceProvider.overrideWithValue(tts),
        ],
      );
      addTearDown(container.dispose);

      final voice = container.read(voiceSessionProvider.notifier);
      voice.setContinuousMode(true);
      await voice.startListening();
      stt.emit('Continue', true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.speaking,
      );
      tts.completePlayback();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(stt.startCount, 2);
      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.listening,
      );

      // Now trigger API error -> enters error phase and does NOT call TTS
      shouldFail = true;
      final ttsCountBefore = tts.spokenTexts.length;
      stt.emit('Fail this turn', true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(
        container.read(voiceSessionProvider).phase,
        VoiceConversationPhase.error,
      );
      expect(tts.spokenTexts.length, ttsCountBefore);
    });

    test(
      'stopListening aborts in-flight submission so TTS does not fire',
      () async {
        final tokenStorage = InMemoryTokenStorage();
        await tokenStorage.writeAccessToken('acc-stage5-abort');
        final completer = Completer<http.Response>();

        final mockHttp = MockClient((request) => completer.future);
        final chatClient = ChatApiClient(
          AuthApiClient(
            tokenStorage: tokenStorage,
            httpClient: mockHttp,
            isWeb: false,
          ),
        );
        final stt = _ScriptableSttService();
        final tts = _ScriptableTtsService();

        final container = ProviderContainer(
          overrides: [
            preferencesStorageProvider.overrideWithValue(
              InMemoryPreferencesStorage(),
            ),
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            authProvider.overrideWith(_AuthenticatedTestAuthNotifier.new),
            chatApiClientProvider.overrideWithValue(chatClient),
            voiceSttServiceProvider.overrideWithValue(stt),
            voiceTtsServiceProvider.overrideWithValue(tts),
          ],
        );
        addTearDown(container.dispose);

        final voice = container.read(voiceSessionProvider.notifier);
        await voice.startListening();
        stt.emit('Abort mid flight', true);
        await Future<void>.delayed(Duration.zero);
        expect(
          container.read(voiceSessionProvider).phase,
          VoiceConversationPhase.thinking,
        );

        await voice.stopListening();
        expect(
          container.read(voiceSessionProvider).phase,
          VoiceConversationPhase.idle,
        );

        // Complete the delayed HTTP response after Stop
        completer.complete(
          http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'conversation': {
                  'id': 'conv-aborted',
                  'title': 'Aborted',
                  'language': 'en',
                  'messageCount': 2,
                  'lastMessageAt': '2026-12-15T12:00:00.000Z',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                  'updatedAt': '2026-12-15T12:00:00.000Z',
                },
                'userMessage': {
                  'id': 'mu-ab',
                  'conversationId': 'conv-aborted',
                  'sequence': 1,
                  'role': 'user',
                  'content': 'Abort mid flight',
                  'language': 'en',
                  'inputMode': 'voice',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                },
                'assistantMessage': {
                  'id': 'ma-ab',
                  'conversationId': 'conv-aborted',
                  'sequence': 2,
                  'role': 'assistant',
                  'content': 'Should not speak',
                  'language': 'en',
                  'inputMode': 'voice',
                  'createdAt': '2026-12-15T12:00:01.000Z',
                  'aiMeta': {'provider': 'mock', 'model': 'adban-mock-v1'},
                },
              },
            }),
            200,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(tts.spokenTexts, isEmpty);
        expect(
          container.read(voiceSessionProvider).phase,
          VoiceConversationPhase.idle,
        );
      },
    );
  });
}

class _AuthenticatedTestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUserProfile(
      id: 'u-voice',
      email: 'voice@adban.ai',
      displayName: 'Arnob Datta',
      language: SupportedLanguage.en,
      theme: AppThemePreference.dark,
    ),
  );

  @override
  Future<void> hydrateSession() async {}
}

class _ScriptableSttService implements IVoiceSttService {
  SttResultCallback? _onResult;
  int startCount = 0;

  @override
  String get providerName => 'scriptable_stt';

  @override
  Future<bool> initialize() async => true;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<List<String>> availableLocales() async => ['en_US', 'bn_BD', 'hi_IN'];

  @override
  Future<void> startListening({
    required SupportedLanguage language,
    required SttResultCallback onResult,
    required VoiceErrorCallback onError,
  }) async {
    startCount += 1;
    _onResult = onResult;
  }

  void emit(String transcript, bool isFinal) {
    _onResult?.call(transcript, isFinal);
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancelListening() async {}

  @override
  Future<void> dispose() async {}
}

class _ScriptableTtsService implements IVoiceTtsService {
  final List<String> spokenTexts = [];
  VoiceVoidCallback? _onStart;
  VoiceVoidCallback? _onComplete;

  @override
  String get providerName => 'scriptable_tts';

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required SupportedLanguage language}) async {
    spokenTexts.add(text);
    _onStart?.call();
  }

  void completePlayback() {
    _onComplete?.call();
  }

  @override
  Future<void> stop() async {}

  @override
  void setCallbacks({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceErrorCallback? onError,
  }) {
    _onStart = onStart;
    _onComplete = onComplete;
  }

  @override
  Future<void> dispose() async {}
}
