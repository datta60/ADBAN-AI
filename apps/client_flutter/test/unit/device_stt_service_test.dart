import 'package:adban_ai/core/constants/app_constants.dart';
import 'package:adban_ai/features/voice/services/device_stt_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockSttEngine implements SttEngineAdapter {
  _MockSttEngine({
    this.initResult = true,
    this.permissionResult = true,
    this.deviceLocales = const ['en_US', 'bn_BD', 'hi_IN'],
    this.throwMissingPlugin = false,
    this.throwUnsupportedOnListen = false,
  });

  final bool initResult;
  final bool permissionResult;
  final List<String> deviceLocales;
  final bool throwMissingPlugin;
  final bool throwUnsupportedOnListen;

  bool _available = false;
  bool listenCalled = false;
  bool stopCalled = false;
  bool cancelCalled = false;
  String? lastLocaleUsed;
  void Function(String errorMessage, bool permanent)? _errorCb;

  @override
  bool get isAvailable => _available;

  @override
  Future<bool> get hasPermission async => permissionResult;

  @override
  Future<bool> initialize({
    void Function(String errorMessage, bool permanent)? onError,
    void Function(String status)? onStatus,
  }) async {
    if (throwMissingPlugin) {
      throw MissingPluginException('No STT plugin');
    }
    _errorCb = onError;
    _available = initResult;
    return initResult;
  }

  @override
  Future<List<String>> locales() async => deviceLocales;

  @override
  Future<void> listen({
    required String? localeId,
    required void Function(String recognizedWords, bool isFinal) onResult,
  }) async {
    if (throwUnsupportedOnListen) {
      throw UnsupportedError('Unsupported browser');
    }
    listenCalled = true;
    lastLocaleUsed = localeId;
    onResult('Partial', false);
    onResult('Final transcript', true);
  }

  void triggerError(String msg) {
    _errorCb?.call(msg, false);
  }

  @override
  Future<void> stop() async {
    stopCalled = true;
  }

  @override
  Future<void> cancel() async {
    cancelCalled = true;
  }
}

void main() {
  group('DeviceSttService — Locale Resolution', () {
    test('resolves primary en_US, bn_BD, and hi_IN locales', () {
      final service = DeviceSttService(engine: _MockSttEngine());
      const locales = ['en_US', 'bn_BD', 'hi_IN'];

      expect(service.resolveLocale(SupportedLanguage.en, locales), 'en_US');
      expect(service.resolveLocale(SupportedLanguage.bn, locales), 'bn_BD');
      expect(service.resolveLocale(SupportedLanguage.hi, locales), 'hi_IN');
    });

    test('falls back from bn_BD to bn_IN when bn_BD is unavailable', () {
      final service = DeviceSttService(engine: _MockSttEngine());
      expect(
        service.resolveLocale(SupportedLanguage.bn, ['en-US', 'bn-IN']),
        'bn-IN',
      );
    });

    test('returns null when device locales are present and requested language is missing', () {
      final service = DeviceSttService(engine: _MockSttEngine());
      expect(service.resolveLocale(SupportedLanguage.hi, ['en_US']), isNull);
    });
  });

  group('DeviceSttService — Lifecycle, Permissions & Error Handling', () {
    test('handles initialization failure safely', () async {
      final engine = _MockSttEngine(initResult: false);
      final service = DeviceSttService(engine: engine);
      String? capturedError;

      await service.startListening(
        language: SupportedLanguage.en,
        onResult: (_, _) {},
        onError: (err) => capturedError = err,
      );

      expect(engine.listenCalled, isFalse);
      expect(capturedError, contains('unavailable'));
    });

    test('blocks listening when microphone permission is denied', () async {
      final engine = _MockSttEngine(initResult: true, permissionResult: false);
      final service = DeviceSttService(engine: engine);
      String? capturedError;

      await service.startListening(
        language: SupportedLanguage.bn,
        onResult: (_, _) {},
        onError: (err) => capturedError = err,
      );

      expect(engine.listenCalled, isFalse);
      expect(capturedError, contains('permission'));
    });

    test(
      'reports unsupported locale gracefully without calling listen',
      () async {
        final engine = _MockSttEngine(deviceLocales: const ['en_US']);
        final service = DeviceSttService(engine: engine);
        String? capturedError;

        await service.startListening(
          language: SupportedLanguage.hi,
          onResult: (_, _) {},
          onError: (err) => capturedError = err,
        );

        expect(engine.listenCalled, isFalse);
        expect(capturedError, contains('Hindi'));
      },
    );

    test('streams partial/final transcripts, forwards recognition errors, and cancels', () async {
      final engine = _MockSttEngine(deviceLocales: const ['en_US', 'bn-IN']);
      final service = DeviceSttService(engine: engine);
      final results = <(String, bool)>[];
      String? capturedError;

      await service.startListening(
        language: SupportedLanguage.bn,
        onResult: (text, isFinal) => results.add((text, isFinal)),
        onError: (err) => capturedError = err,
      );

      expect(engine.listenCalled, isTrue);
      expect(engine.lastLocaleUsed, 'bn-IN');
      expect(results, [('Partial', false), ('Final transcript', true)]);

      engine.triggerError('error_no_match');
      expect(capturedError, contains('error_no_match'));

      await service.stopListening();
      await service.cancelListening();
      expect(engine.stopCalled, isTrue);
      expect(engine.cancelCalled, isTrue);
    });

    test(
      'handles MissingPluginException and UnsupportedError gracefully',
      () async {
        final missingPlugin = DeviceSttService(
          engine: _MockSttEngine(throwMissingPlugin: true),
        );
        expect(await missingPlugin.initialize(), isFalse);
        expect(missingPlugin.providerName, 'device_stt_unsupported');

        final unsupportedListen = DeviceSttService(
          engine: _MockSttEngine(throwUnsupportedOnListen: true),
        );
        String? capturedError;
        await unsupportedListen.startListening(
          language: SupportedLanguage.en,
          onResult: (_, _) {},
          onError: (err) => capturedError = err,
        );
        expect(unsupportedListen.providerName, 'device_stt_unsupported');
        expect(capturedError, contains('not supported'));
      },
    );
  });
}
