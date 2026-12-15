import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/constants/app_constants.dart';
import 'voice_interfaces.dart';

/// Thin adapter around speech_to_text so DeviceSttService is testable
/// without requiring a live hardware microphone.
abstract class SttEngineAdapter {
  bool get isAvailable;
  Future<bool> get hasPermission;

  Future<bool> initialize({
    void Function(String errorMessage, bool permanent)? onError,
    void Function(String status)? onStatus,
  });

  Future<List<String>> locales();

  Future<void> listen({
    required String? localeId,
    required void Function(String recognizedWords, bool isFinal) onResult,
  });

  Future<void> stop();
  Future<void> cancel();
}

class SpeechToTextEngineAdapter implements SttEngineAdapter {
  SpeechToTextEngineAdapter([stt.SpeechToText? instance])
    : _speech = instance ?? stt.SpeechToText();

  final stt.SpeechToText _speech;

  @override
  bool get isAvailable => _speech.isAvailable;

  @override
  Future<bool> get hasPermission => _speech.hasPermission;

  @override
  Future<bool> initialize({
    void Function(String errorMessage, bool permanent)? onError,
    void Function(String status)? onStatus,
  }) {
    return _speech.initialize(
      onError: (err) => onError?.call(err.errorMsg, err.permanent),
      onStatus: onStatus,
    );
  }

  @override
  Future<List<String>> locales() async {
    final list = await _speech.locales();
    return list.map((l) => l.localeId).toList();
  }

  @override
  Future<void> listen({
    required String? localeId,
    required void Function(String recognizedWords, bool isFinal) onResult,
  }) {
    return _speech.listen(
      onResult: (result) =>
          onResult(result.recognizedWords, result.finalResult),
      listenOptions: stt.SpeechListenOptions(
        localeId: localeId,
        listenMode: stt.ListenMode.confirmation,
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  @override
  Future<void> stop() => _speech.stop();

  @override
  Future<void> cancel() => _speech.cancel();
}

/// Device-local Speech-to-Text service backed by speech_to_text.
/// Never uploads raw audio to the backend and requires explicit user consent.
class DeviceSttService implements IVoiceSttService {
  DeviceSttService({SttEngineAdapter? engine})
    : _engine = engine ?? SpeechToTextEngineAdapter();

  final SttEngineAdapter _engine;
  bool _initialized = false;
  bool _unsupported = false;
  VoiceErrorCallback? _activeErrorCallback;

  @override
  String get providerName =>
      _unsupported ? 'device_stt_unsupported' : 'device_speech_to_text';

  @override
  Future<bool> initialize() async {
    if (_unsupported) return false;
    if (_initialized && _engine.isAvailable) return true;

    try {
      final ok = await _engine.initialize(
        onError: (msg, _) {
          _activeErrorCallback?.call('Speech recognition error: $msg');
        },
      );
      _initialized = ok;
      return ok;
    } on MissingPluginException {
      _unsupported = true;
      return false;
    } on UnsupportedError {
      _unsupported = true;
      return false;
    } catch (_) {
      _initialized = false;
      return false;
    }
  }

  @override
  Future<bool> hasPermission() async {
    if (_unsupported) return false;
    try {
      return await _engine.hasPermission;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (_unsupported) return false;
    if (await hasPermission()) return true;
    await initialize();
    return hasPermission();
  }

  @override
  Future<List<String>> availableLocales() async {
    if (_unsupported) return const [];
    try {
      return await _engine.locales();
    } catch (_) {
      return const [];
    }
  }

  /// Resolves the best available locale ID for en, bn (bn_BD -> bn_IN), or hi.
  /// Returns null when the device reports available locales and none match.
  String? resolveLocale(
    SupportedLanguage language,
    List<String> deviceLocales,
  ) {
    final config = VoiceLanguageConfig.forLanguage(language);
    if (deviceLocales.isEmpty) {
      // Some browsers (e.g., Web Speech API) do not enumerate locales upfront.
      return config.primarySttLocale;
    }

    String normalize(String id) => id.trim().toLowerCase().replaceAll('-', '_');
    final normalizedMap = <String, String>{
      for (final loc in deviceLocales) normalize(loc): loc,
    };

    final candidates = [config.primarySttLocale, ...config.fallbackLocales];

    for (final candidate in candidates) {
      final match = normalizedMap[normalize(candidate)];
      if (match != null) return match;
    }

    // Check base language prefix (e.g., 'bn' or 'hi') as a last resort
    final prefix = '${language.code.toLowerCase()}_';
    for (final entry in normalizedMap.entries) {
      if (entry.key == language.code.toLowerCase() ||
          entry.key.startsWith(prefix)) {
        return entry.value;
      }
    }

    return null;
  }

  @override
  Future<void> startListening({
    required SupportedLanguage language,
    required SttResultCallback onResult,
    required VoiceErrorCallback onError,
  }) async {
    _activeErrorCallback = onError;

    final ready = await initialize();
    if (!ready) {
      onError(
        'Speech recognition is unavailable on this device or browser. You can type your message instead.',
      );
      return;
    }

    final permitted = await hasPermission();
    if (!permitted) {
      onError('Microphone permission was denied.');
      return;
    }

    final deviceLocales = await availableLocales();
    final localeId = resolveLocale(language, deviceLocales);
    if (localeId == null) {
      onError(
        'No speech recognition pack is installed for ${language.englishName} (${language.nativeName}).',
      );
      return;
    }

    try {
      await _engine.listen(localeId: localeId, onResult: onResult);
    } on MissingPluginException {
      _unsupported = true;
      onError('Speech recognition is not supported on this platform.');
    } on UnsupportedError {
      _unsupported = true;
      onError('Speech recognition is not supported on this platform.');
    } catch (e) {
      onError('Unable to start speech recognition: $e');
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      await _engine.stop();
    } catch (_) {}
  }

  @override
  Future<void> cancelListening() async {
    try {
      await _engine.cancel();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    _activeErrorCallback = null;
    await cancelListening();
  }
}
