import type { SupportedLanguage } from '../../core/constants';
import {
  VOICE_LOCALE_MAPPINGS,
  type ISTTProvider,
  type ITTSProvider,
  type STTTranscriptionRequest,
  type STTTranscriptionResult,
  type TTSSynthesisRequest,
  type TTSSynthesisResult,
} from './voice.provider';

/**
 * Deterministic local mock voice provider for Stage 1 testing and contract checks.
 * Never makes external API calls or requires API keys.
 */
export class MockVoiceProvider implements ISTTProvider, ITTSProvider {
  public readonly name = 'mock-local-voice';

  public supportsLocale(language: SupportedLanguage): boolean {
    return language === 'en' || language === 'bn' || language === 'hi';
  }

  public async transcribe(
    request: STTTranscriptionRequest,
  ): Promise<STTTranscriptionResult> {
    const mapping = VOICE_LOCALE_MAPPINGS[request.language];
    const fallbackText =
      request.language === 'bn'
        ? 'লোকাল মক ভয়েস ইনপুট'
        : request.language === 'hi'
          ? 'लोकल मॉक वॉइस इनपुट'
          : 'Local mock voice input';

    return {
      text: request.transcriptHint?.trim() || fallbackText,
      language: request.language,
      localeUsed: mapping.primaryLocale,
      provider: this.name,
      confidence: 1.0,
    };
  }

  public async synthesize(
    request: TTSSynthesisRequest,
  ): Promise<TTSSynthesisResult> {
    const mapping = VOICE_LOCALE_MAPPINGS[request.language];
    return {
      accepted: true,
      language: request.language,
      localeUsed: mapping.primaryLocale,
      provider: this.name,
      characterCount: request.text.length,
    };
  }
}
