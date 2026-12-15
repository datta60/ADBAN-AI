import type { SupportedLanguage } from '../../core/constants';

export interface VoiceLocaleMapping {
  language: SupportedLanguage;
  primaryLocale: string;
  fallbackLocales: string[];
  notes: string;
}

export interface STTTranscriptionRequest {
  language: SupportedLanguage;
  transcriptHint?: string;
}

export interface STTTranscriptionResult {
  text: string;
  language: SupportedLanguage;
  localeUsed: string;
  provider: string;
  confidence: number;
}

export interface TTSSynthesisRequest {
  text: string;
  language: SupportedLanguage;
}

export interface TTSSynthesisResult {
  accepted: boolean;
  language: SupportedLanguage;
  localeUsed: string;
  provider: string;
  characterCount: number;
}

export interface ISTTProvider {
  readonly name: string;
  supportsLocale(language: SupportedLanguage): boolean;
  transcribe(request: STTTranscriptionRequest): Promise<STTTranscriptionResult>;
}

export interface ITTSProvider {
  readonly name: string;
  supportsLocale(language: SupportedLanguage): boolean;
  synthesize(request: TTSSynthesisRequest): Promise<TTSSynthesisResult>;
}

export const VOICE_LOCALE_MAPPINGS: Record<SupportedLanguage, VoiceLocaleMapping> = {
  en: {
    language: 'en',
    primaryLocale: 'en-US',
    fallbackLocales: ['en-GB'],
    notes: 'Standard English speech recognition and synthesis.',
  },
  bn: {
    language: 'bn',
    primaryLocale: 'bn-BD',
    fallbackLocales: ['bn-IN'],
    notes: 'Bangladesh-first Bangla; falls back to bn-IN if bn-BD OS pack is absent.',
  },
  hi: {
    language: 'hi',
    primaryLocale: 'hi-IN',
    fallbackLocales: [],
    notes: 'Standard Hindi speech recognition and synthesis.',
  },
};

export interface VoiceCapabilities {
  providerMode: 'device_local' | 'mock';
  supportedLanguages: readonly SupportedLanguage[];
  activeLanguage: SupportedLanguage;
  locales: VoiceLocaleMapping[];
  privacyGuarantees: {
    explicitUserConsentRequired: boolean;
    continuousListeningDefault: false;
    rawAudioUploadedToServer: false;
  };
  platformCompatibility: {
    android: string;
    ios: string;
    macos: string;
    windows: string;
    web: string;
  };
}
