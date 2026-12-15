import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../../../core/constants/app_constants.dart';
import 'voice_interfaces.dart';

/// Thin adapter around FlutterTts so DeviceTtsService can be unit-tested
/// without requiring OS audio hardware.
abstract class TtsEngineAdapter {
  Future<List<String>> getLanguages();
  Future<List<Map<String, String>>> getVoices();
  Future<void> setLanguage(String language);
  Future<void> setSpeechRate(double rate);
  Future<void> setPitch(double pitch);
  Future<void> speak(String text);
  Future<void> stop();
  void setHandlers({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceVoidCallback? onCancel,
    VoiceErrorCallback? onError,
  });
}

class FlutterTtsEngineAdapter implements TtsEngineAdapter {
  FlutterTtsEngineAdapter([FlutterTts? instance])
    : _tts = instance ?? FlutterTts();

  final FlutterTts _tts;

  @override
  Future<List<String>> getLanguages() async {
    final raw = await _tts.getLanguages;
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    return const [];
  }

  @override
  Future<List<Map<String, String>>> getVoices() async {
    final raw = await _tts.getVoices;
    if (raw is List) {
      return raw.whereType<Map>().map((m) {
        return m.map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''));
      }).toList();
    }
    return const [];
  }

  @override
  Future<void> setLanguage(String language) => _tts.setLanguage(language);

  @override
  Future<void> setSpeechRate(double rate) => _tts.setSpeechRate(rate);

  @override
  Future<void> setPitch(double pitch) => _tts.setPitch(pitch);

  @override
  Future<void> speak(String text) => _tts.speak(text);

  @override
  Future<void> stop() => _tts.stop();

  @override
  void setHandlers({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceVoidCallback? onCancel,
    VoiceErrorCallback? onError,
  }) {
    _tts.setStartHandler(() => onStart?.call());
    _tts.setCompletionHandler(() => onComplete?.call());
    _tts.setCancelHandler(() => onCancel?.call());
    _tts.setErrorHandler((msg) => onError?.call(msg.toString()));
  }
}

/// Device-local Text-to-Speech service backed by flutter_tts.
/// Checks device voice availability, supports en/bn(bn-BD -> bn-IN)/hi,
/// and supports immediate stop() for barge-in interruption.
class DeviceTtsService implements IVoiceTtsService {
  DeviceTtsService({TtsEngineAdapter? engine})
    : _engine = engine ?? FlutterTtsEngineAdapter();

  final TtsEngineAdapter _engine;
  bool _initialized = false;
  bool _unsupported = false;
  bool _isSpeaking = false;

  VoiceVoidCallback? _onStart;
  VoiceVoidCallback? _onComplete;
  VoiceErrorCallback? _onError;

  @override
  String get providerName =>
      _unsupported ? 'device_tts_unsupported' : 'device_flutter_tts';

  bool get isSpeaking => _isSpeaking;

  @override
  void setCallbacks({
    VoiceVoidCallback? onStart,
    VoiceVoidCallback? onComplete,
    VoiceErrorCallback? onError,
  }) {
    _onStart = onStart;
    _onComplete = onComplete;
    _onError = onError;
    _bindEngineHandlers();
  }

  void _bindEngineHandlers() {
    if (_unsupported) return;
    try {
      _engine.setHandlers(
        onStart: () {
          _isSpeaking = true;
          _onStart?.call();
        },
        onComplete: () {
          _isSpeaking = false;
          _onComplete?.call();
        },
        onCancel: () {
          _isSpeaking = false;
        },
        onError: (msg) {
          _isSpeaking = false;
          _onError?.call('TTS playback error: $msg');
        },
      );
    } on MissingPluginException {
      _unsupported = true;
    } on UnsupportedError {
      _unsupported = true;
    } catch (_) {}
  }

  @override
  Future<void> initialize() async {
    if (_unsupported || _initialized) return;
    try {
      _bindEngineHandlers();
      await _engine.setSpeechRate(0.5);
      await _engine.setPitch(1.0);
      _initialized = true;
    } on MissingPluginException {
      _unsupported = true;
    } on UnsupportedError {
      _unsupported = true;
    } catch (e) {
      _onError?.call('TTS initialization failed: $e');
    }
  }

  /// Resolves an available TTS locale for en, bn (bn-BD -> bn-IN), or hi
  /// using both device language tags and voice entries.
  String? resolveLocale(
    SupportedLanguage language, {
    required List<String> availableLanguages,
    required List<Map<String, String>> availableVoices,
  }) {
    final config = VoiceLanguageConfig.forLanguage(language);
    final combined = <String>[
      ...availableLanguages,
      ...availableVoices
          .map((v) => v['locale'] ?? '')
          .where((loc) => loc.trim().isNotEmpty),
    ];

    if (combined.isEmpty) {
      // Some browsers populate speechSynthesis.getVoices() lazily; allow primary locale.
      return config.primaryTtsLocale;
    }

    String normalize(String id) => id.trim().toLowerCase().replaceAll('_', '-');
    final normalizedMap = <String, String>{
      for (final item in combined) normalize(item): item,
    };

    final candidates = [
      config.primaryTtsLocale,
      ...config.fallbackLocales.map((l) => l.replaceAll('_', '-')),
    ];

    for (final candidate in candidates) {
      final match = normalizedMap[normalize(candidate)];
      if (match != null) return match;
    }

    final prefix = '${language.code.toLowerCase()}-';
    for (final entry in normalizedMap.entries) {
      if (entry.key == language.code.toLowerCase() ||
          entry.key.startsWith(prefix)) {
        return entry.value;
      }
    }

    return null;
  }

  @override
  Future<void> speak(String text, {required SupportedLanguage language}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    await initialize();
    if (_unsupported) {
      _onError?.call('Text-to-Speech is not supported on this platform.');
      return;
    }

    try {
      final langs = await _engine.getLanguages();
      final voices = await _engine.getVoices();
      final locale = resolveLocale(
        language,
        availableLanguages: langs,
        availableVoices: voices,
      );

      if (locale == null) {
        _onError?.call(
          'No TTS voice is available for ${language.englishName} (${language.nativeName}) on this device.',
        );
        return;
      }

      if (_isSpeaking) {
        await stop();
      }

      await _engine.setLanguage(locale);
      await _engine.speak(trimmed);
    } on MissingPluginException {
      _unsupported = true;
      _isSpeaking = false;
      _onError?.call('Text-to-Speech is not supported on this platform.');
    } on UnsupportedError {
      _unsupported = true;
      _isSpeaking = false;
      _onError?.call('Text-to-Speech is not supported on this platform.');
    } catch (e) {
      _isSpeaking = false;
      _onError?.call('TTS playback failed: $e');
    }
  }

  @override
  Future<void> stop() async {
    _isSpeaking = false;
    if (_unsupported) return;
    try {
      await _engine.stop();
    } on MissingPluginException {
      _unsupported = true;
    } on UnsupportedError {
      _unsupported = true;
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stop();
    _onStart = null;
    _onComplete = null;
    _onError = null;
  }
}
