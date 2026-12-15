import 'dart:convert';

import 'package:adban_ai/app/adban_app.dart';
import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/core/network/auth_api_client.dart';
import 'package:adban_ai/core/network/chat_api_client.dart';
import 'package:adban_ai/core/providers/app_settings_provider.dart';
import 'package:adban_ai/core/storage/preferences_storage.dart';
import 'package:adban_ai/core/storage/secure_token_storage.dart';
import 'package:adban_ai/core/widgets/voice_orb.dart';
import 'package:adban_ai/features/auth/auth_provider.dart';
import 'package:adban_ai/features/chat/chat_provider.dart';
import 'package:adban_ai/features/voice/services/voice_interfaces.dart';
import 'package:adban_ai/features/voice/voice_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: AuthUserProfile(
      id: 'u1',
      email: 'arnob@adban.ai',
      displayName: 'Arnob Datta',
      language: SupportedLanguage.en,
      theme: AppThemePreference.dark,
    ),
  );

  @override
  Future<void> hydrateSession() async {}
}

class _WidgetFakeStt implements IVoiceSttService {
  _WidgetFakeStt({this.grantPermission = true, this.emitFinalOnStart = false});

  final bool grantPermission;
  final bool emitFinalOnStart;
  bool stopCalled = false;
  bool cancelCalled = false;

  @override
  String get providerName => 'widget_fake_stt';

  @override
  Future<bool> initialize() async => true;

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
    onResult('Recognized hello from mic', emitFinalOnStart);
  }

  @override
  Future<void> stopListening() async {
    stopCalled = true;
  }

  @override
  Future<void> cancelListening() async {
    cancelCalled = true;
  }

  @override
  Future<void> dispose() async {}
}

class _WidgetFakeTts implements IVoiceTtsService {
  bool stopCalled = false;
  VoiceVoidCallback? _onStart;

  @override
  String get providerName => 'widget_fake_tts';

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required SupportedLanguage language}) async {
    _onStart?.call();
  }

  @override
  Future<void> stop() async {
    stopCalled = true;
  }

  @override
  void setCallbacks({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceErrorCallback? onError,
  }) {
    _onStart = onStart;
  }

  @override
  Future<void> dispose() async {}
}

Widget _buildVoiceTestApp({
  required IVoiceSttService stt,
  required IVoiceTtsService tts,
  ChatApiClient? chatApiClient,
}) {
  return ProviderScope(
    overrides: [
      preferencesStorageProvider.overrideWithValue(
        InMemoryPreferencesStorage(),
      ),
      secureTokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
      authProvider.overrideWith(_TestAuthNotifier.new),
      voiceSttServiceProvider.overrideWithValue(stt),
      voiceTtsServiceProvider.overrideWithValue(tts),
      if (chatApiClient != null)
        chatApiClientProvider.overrideWithValue(chatApiClient),
    ],
    child: const AdbanAiApp(
      initialLocation: '/voice',
      splashAutoNavigate: false,
    ),
  );
}

void main() {
  testWidgets(
    'VoiceScreen renders Orb, Start/Stop controls, and Continuous Mode OFF by default',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final stt = _WidgetFakeStt();
      final tts = _WidgetFakeTts();

      await tester.pumpWidget(_buildVoiceTestApp(stt: stt, tts: tts));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(VoiceOrb), findsOneWidget);
      expect(find.text('Ready to listen'), findsOneWidget);
      expect(find.text('Microphone Off · Tap Start to Speak'), findsOneWidget);

      final continuousSwitch = tester.widget<Switch>(find.byType(Switch));
      expect(continuousSwitch.value, isFalse);

      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Listening to your voice...'), findsOneWidget);
      expect(
        find.text('Microphone Active · Local On-Device STT'),
        findsOneWidget,
      );
      expect(find.text('Recognized hello from mic'), findsOneWidget);

      await tester.tap(find.text('Stop'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(stt.stopCalled, isTrue);
      expect(find.text('Ready to listen'), findsOneWidget);
    },
  );

  testWidgets('VoiceScreen shows mic permission error and text chat fallback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final deniedStt = _WidgetFakeStt(grantPermission: false);
    final tts = _WidgetFakeTts();

    await tester.pumpWidget(_buildVoiceTestApp(stt: deniedStt, tts: tts));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text('Microphone permission is required for voice input.'),
      findsOneWidget,
    );
    expect(find.text('Type in Chat Instead'), findsOneWidget);
  });

  testWidgets('VoiceScreen handles unsupported STT fallback cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      _buildVoiceTestApp(stt: FallbackSttService(), tts: _WidgetFakeTts()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text('Speech recognition is unavailable on this device or browser.'),
      findsOneWidget,
    );
    expect(find.text('Type in Chat Instead'), findsOneWidget);
  });

  testWidgets(
    'VoiceScreen speaking state and Interrupt control stop TTS immediately',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final stt = _WidgetFakeStt();
      final tts = _WidgetFakeTts();

      await tester.pumpWidget(_buildVoiceTestApp(stt: stt, tts: tts));
      await tester.pump(const Duration(milliseconds: 200));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(VoiceOrb)),
      );
      await container
          .read(voiceSessionProvider.notifier)
          .speakResponse('Good morning, Arnob.');
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Speaking naturally...'), findsOneWidget);
      expect(find.text('Good morning, Arnob.'), findsOneWidget);

      await tester.tap(find.text('Interrupt'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(tts.stopCalled, isTrue);
      expect(find.text('Ready to listen'), findsOneWidget);
    },
  );

  testWidgets('VoiceScreen supports en, bn, and hi localization cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      _buildVoiceTestApp(stt: _WidgetFakeStt(), tts: _WidgetFakeTts()),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Voice Assistant'), findsOneWidget);

    final bnChip = find.text('বাংলা (BN)');
    await tester.ensureVisible(bnChip);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(bnChip);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('ভয়েস অ্যাসিস্ট্যান্ট'), findsOneWidget);

    final hiChip = find.text('हिन्दी (HI)');
    await tester.ensureVisible(hiChip);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(hiChip);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('वॉइस असिस्टेंट'), findsOneWidget);
  });

  testWidgets(
    'VoiceScreen submits final transcript to Chat Engine with inputMode voice and speaks reply',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 950);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final tokenStorage = InMemoryTokenStorage();
      await tokenStorage.writeAccessToken('acc-voice-1');

      String? capturedInputMode;
      final mockHttp = MockClient((request) async {
        if (request.url.path.endsWith('/chat/messages')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          capturedInputMode = body['inputMode'] as String?;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'conversation': {
                  'id': 'conv-voice-1',
                  'title': 'Recognized hello from mic',
                  'language': 'en',
                  'messageCount': 2,
                  'lastMessageAt': '2026-12-15T12:00:00.000Z',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                  'updatedAt': '2026-12-15T12:00:00.000Z',
                },
                'userMessage': {
                  'id': 'm-u1',
                  'conversationId': 'conv-voice-1',
                  'sequence': 1,
                  'role': 'user',
                  'content': 'Recognized hello from mic',
                  'language': 'en',
                  'inputMode': 'voice',
                  'createdAt': '2026-12-15T12:00:00.000Z',
                },
                'assistantMessage': {
                  'id': 'm-a1',
                  'conversationId': 'conv-voice-1',
                  'sequence': 2,
                  'role': 'assistant',
                  'content': 'Hello Arnob, I heard you clearly.',
                  'language': 'en',
                  'inputMode': 'voice',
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

      final stt = _WidgetFakeStt(emitFinalOnStart: true);
      final tts = _WidgetFakeTts();

      await tester.pumpWidget(
        _buildVoiceTestApp(stt: stt, tts: tts, chatApiClient: chatClient),
      );
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(capturedInputMode, 'voice');
      expect(find.text('Hello Arnob, I heard you clearly.'), findsOneWidget);
      expect(find.text('Speaking naturally...'), findsOneWidget);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(VoiceOrb)),
      );
      expect(container.read(activeChatProvider).messages.length, 2);
      expect(
        container.read(activeChatProvider).messages.first.inputMode,
        'voice',
      );
    },
  );
}
