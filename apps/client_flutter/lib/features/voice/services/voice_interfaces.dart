import '../../../core/constants/app_constants.dart';

/// Strict locale mappings for ADBAN AI's three supported languages.
class VoiceLanguageConfig {
  const VoiceLanguageConfig({
    required this.language,
    required this.primarySttLocale,
    required this.primaryTtsLocale,
    required this.fallbackLocales,
  });

  final SupportedLanguage language;
  final String primarySttLocale;
  final String primaryTtsLocale;
  final List<String> fallbackLocales;

  static const Map<SupportedLanguage, VoiceLanguageConfig> byLanguage = {
    SupportedLanguage.en: VoiceLanguageConfig(
      language: SupportedLanguage.en,
      primarySttLocale: 'en_US',
      primaryTtsLocale: 'en-US',
      fallbackLocales: ['en_GB', 'en-GB'],
    ),
    SupportedLanguage.bn: VoiceLanguageConfig(
      language: SupportedLanguage.bn,
      primarySttLocale: 'bn_BD',
      primaryTtsLocale: 'bn-BD',
      fallbackLocales: ['bn_IN', 'bn-IN'],
    ),
    SupportedLanguage.hi: VoiceLanguageConfig(
      language: SupportedLanguage.hi,
      primarySttLocale: 'hi_IN',
      primaryTtsLocale: 'hi-IN',
      fallbackLocales: [],
    ),
  };

  static VoiceLanguageConfig forLanguage(SupportedLanguage language) {
    return byLanguage[language]!;
  }
}

/// Honest platform capability documentation for Stage 1+ voice integration.
class VoicePlatformCompatibility {
  static const Map<String, String> notes = {
    'android':
        'On-device STT/TTS supported (RECORD_AUDIO permission required).',
    'ios': 'Apple SFSpeechRecognizer + AVSpeechSynthesizer (mic & speech permissions).',
    'macos':
        'macOS Speech + AVSpeechSynthesizer (microphone entitlement required).',
    'windows': 'Windows SAPI TTS; STT depends on installed OS speech pack.',
    'web':
        'Chrome/Edge Web Speech API; Firefox/Safari fall back to text input.',
  };
}

typedef SttResultCallback = void Function(String transcript, bool isFinal);
typedef VoiceErrorCallback = void Function(String message);
typedef VoiceVoidCallback = void Function();

/// Provider-independent Speech-to-Text interface.
abstract class IVoiceSttService {
  String get providerName;

  Future<bool> initialize();
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<List<String>> availableLocales();

  Future<void> startListening({
    required SupportedLanguage language,
    required SttResultCallback onResult,
    required VoiceErrorCallback onError,
  });

  Future<void> stopListening();
  Future<void> cancelListening();
  Future<void> dispose();
}

/// Provider-independent Text-to-Speech interface.
abstract class IVoiceTtsService {
  String get providerName;

  Future<void> initialize();
  Future<void> speak(String text, {required SupportedLanguage language});
  Future<void> stop();
  void setCallbacks({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceErrorCallback? onError,
  });
  Future<void> dispose();
}

/// Safe Stage 1 fallback STT adapter (active until Stage 2 binds speech_to_text).
class FallbackSttService implements IVoiceSttService {
  @override
  String get providerName => 'fallback_unavailable';

  @override
  Future<bool> initialize() async => false;

  @override
  Future<bool> hasPermission() async => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<List<String>> availableLocales() async => const [];

  @override
  Future<void> startListening({
    required SupportedLanguage language,
    required SttResultCallback onResult,
    required VoiceErrorCallback onError,
  }) async {
    onError('Speech recognition adapter is scheduled for Phase 4 Stage 2.');
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancelListening() async {}

  @override
  Future<void> dispose() async {}
}

/// Safe Stage 1 fallback TTS adapter (active until Stage 3 binds flutter_tts).
class FallbackTtsService implements IVoiceTtsService {
  VoiceVoidCallback? _onComplete;

  @override
  String get providerName => 'fallback_silent';

  @override
  Future<void> initialize() async {}

  @override
  Future<void> speak(String text, {required SupportedLanguage language}) async {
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
    _onComplete = onComplete;
  }

  @override
  Future<void> dispose() async {}
}
