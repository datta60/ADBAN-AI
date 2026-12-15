import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/features/voice/services/device_tts_service.dart';
import 'package:adban_ai/features/voice/services/voice_interfaces.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockTtsEngine implements TtsEngineAdapter {
  _MockTtsEngine({
    this.languages = const ['en-US', 'bn-BD', 'hi-IN'],
    this.voices = const [],
    this.throwMissingPlugin = false,
    this.throwOnSpeak = false,
  });

  final List<String> languages;
  final List<Map<String, String>> voices;
  final bool throwMissingPlugin;
  final bool throwOnSpeak;

  String? lastLanguageSet;
  String? lastSpokenText;
  bool speakCalled = false;
  bool stopCalled = false;

  VoiceVoidCallback? _onStart;
  VoiceVoidCallback? _onComplete;
  VoiceVoidCallback? _onCancel;
  VoiceErrorCallback? _onError;

  @override
  Future<List<String>> getLanguages() async => languages;

  @override
  Future<List<Map<String, String>>> getVoices() async => voices;

  @override
  Future<void> setLanguage(String language) async {
    lastLanguageSet = language;
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    if (throwMissingPlugin) {
      throw MissingPluginException('No TTS plugin');
    }
  }

  @override
  Future<void> setPitch(double pitch) async {}

  @override
  Future<void> speak(String text) async {
    if (throwOnSpeak) {
      throw UnsupportedError('TTS unsupported on browser');
    }
    speakCalled = true;
    lastSpokenText = text;
    _onStart?.call();
  }

  @override
  Future<void> stop() async {
    stopCalled = true;
    _onCancel?.call();
  }

  void completePlayback() {
    _onComplete?.call();
  }

  void triggerError(String msg) {
    _onError?.call(msg);
  }

  @override
  void setHandlers({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceVoidCallback? onCancel,
    VoiceErrorCallback? onError,
  }) {
    _onStart = onStart;
    _onComplete = onComplete;
    _onCancel = onCancel;
    _onError = onError;
  }
}

void main() {
  group('DeviceTtsService — Locale & Voice Resolution', () {
    test('resolves en-US, bn-BD, and hi-IN', () {
      final service = DeviceTtsService(engine: _MockTtsEngine());
      const langs = ['en-US', 'bn-BD', 'hi-IN'];

      expect(
        service.resolveLocale(
          SupportedLanguage.en,
          availableLanguages: langs,
          availableVoices: const [],
        ),
        'en-US',
      );
      expect(
        service.resolveLocale(
          SupportedLanguage.bn,
          availableLanguages: langs,
          availableVoices: const [],
        ),
        'bn-BD',
      );
      expect(
        service.resolveLocale(
          SupportedLanguage.hi,
          availableLanguages: langs,
          availableVoices: const [],
        ),
        'hi-IN',
      );
    });

    test('falls back from bn-BD to bn-IN using device voices or languages', () {
      final service = DeviceTtsService(
        engine: _MockTtsEngine(
          languages: const ['en-US'],
          voices: const [
            {'name': 'Bengali India', 'locale': 'bn_IN'},
          ],
        ),
      );
      expect(
        service.resolveLocale(
          SupportedLanguage.bn,
          availableLanguages: const ['en-US'],
          availableVoices: const [
            {'name': 'Bengali India', 'locale': 'bn_IN'},
          ],
        ),
        'bn_IN',
      );
    });

    test('returns null when device lacks requested language voice', () {
      final service = DeviceTtsService(engine: _MockTtsEngine());
      expect(
        service.resolveLocale(
          SupportedLanguage.hi,
          availableLanguages: const ['en-US'],
          availableVoices: const [],
        ),
        isNull,
      );
    });
  });

  group('DeviceTtsService — Playback, Interrupt & Error Handling', () {
    test('reports missing voice gracefully without calling speak', () async {
      final engine = _MockTtsEngine(languages: const ['en-US']);
      final service = DeviceTtsService(engine: engine);
      String? capturedError;

      service.setCallbacks(onError: (err) => capturedError = err);
      await service.speak('नमस्ते', language: SupportedLanguage.hi);

      expect(engine.speakCalled, isFalse);
      expect(capturedError, contains('No TTS voice is available'));
    });

    test('plays speech and fires start and completion callbacks', () async {
      final engine = _MockTtsEngine();
      final service = DeviceTtsService(engine: engine);
      var started = false;
      var completed = false;

      service.setCallbacks(
        onStart: () => started = true,
        onComplete: () => completed = true,
      );

      await service.speak('শুভ সকাল, অর্ণব', language: SupportedLanguage.bn);
      expect(engine.speakCalled, isTrue);
      expect(engine.lastLanguageSet, 'bn-BD');
      expect(engine.lastSpokenText, 'শুভ সকাল, অর্ণব');
      expect(started, isTrue);
      expect(service.isSpeaking, isTrue);

      engine.completePlayback();
      expect(completed, isTrue);
      expect(service.isSpeaking, isFalse);
    });

    test('handles playback errors and resets speaking state', () async {
      final engine = _MockTtsEngine();
      final service = DeviceTtsService(engine: engine);
      String? capturedError;

      service.setCallbacks(onError: (err) => capturedError = err);
      await service.speak('Hello ADBAN', language: SupportedLanguage.en);
      expect(service.isSpeaking, isTrue);

      engine.triggerError('audio_focus_lost');
      expect(service.isSpeaking, isFalse);
      expect(capturedError, contains('audio_focus_lost'));
    });

    test('supports immediate stop() for barge-in interruption', () async {
      final engine = _MockTtsEngine();
      final service = DeviceTtsService(engine: engine);

      await service.speak('Long response...', language: SupportedLanguage.en);
      expect(service.isSpeaking, isTrue);

      await service.stop();
      expect(engine.stopCalled, isTrue);
      expect(service.isSpeaking, isFalse);
    });

    test(
      'handles MissingPluginException and UnsupportedError gracefully',
      () async {
        final missingPlugin = DeviceTtsService(
          engine: _MockTtsEngine(throwMissingPlugin: true),
        );
        String? err1;
        missingPlugin.setCallbacks(onError: (e) => err1 = e);
        await missingPlugin.speak('Hi', language: SupportedLanguage.en);
        expect(missingPlugin.providerName, 'device_tts_unsupported');
        expect(err1, contains('not supported'));

        final unsupportedSpeak = DeviceTtsService(
          engine: _MockTtsEngine(throwOnSpeak: true),
        );
        String? err2;
        unsupportedSpeak.setCallbacks(onError: (e) => err2 = e);
        await unsupportedSpeak.speak('Hi', language: SupportedLanguage.en);
        expect(unsupportedSpeak.providerName, 'device_tts_unsupported');
        expect(err2, contains('not supported'));
      },
    );
  });
}
