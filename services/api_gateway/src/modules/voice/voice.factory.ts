import type { AppEnv } from '../../config/env';
import { SUPPORTED_LANGUAGES, type SupportedLanguage } from '../../core/constants';
import { MockVoiceProvider } from './mock.voice.provider';
import {
  VOICE_LOCALE_MAPPINGS,
  type ISTTProvider,
  type ITTSProvider,
  type VoiceCapabilities,
} from './voice.provider';

export function createVoiceProviders(_env: AppEnv): {
  stt: ISTTProvider;
  tts: ITTSProvider;
} {
  const mock = new MockVoiceProvider();
  return { stt: mock, tts: mock };
}

export function buildVoiceCapabilities(
  env: AppEnv,
  activeLanguage: SupportedLanguage,
): VoiceCapabilities {
  return {
    providerMode: env.VOICE_PROVIDER,
    supportedLanguages: SUPPORTED_LANGUAGES,
    activeLanguage,
    locales: SUPPORTED_LANGUAGES.map((code) => VOICE_LOCALE_MAPPINGS[code]),
    privacyGuarantees: {
      explicitUserConsentRequired: true,
      continuousListeningDefault: false,
      rawAudioUploadedToServer: false,
    },
    platformCompatibility: {
      android: 'On-device speech_to_text and flutter_tts (RECORD_AUDIO required).',
      ios: 'Apple SFSpeechRecognizer and AVSpeechSynthesizer.',
      macos: 'macOS Speech and AVSpeechSynthesizer (mic entitlement required).',
      windows: 'Windows SAPI TTS; STT depends on installed OS speech pack.',
      web: 'Chrome/Edge Web Speech API; Firefox/Safari fall back to text input.',
    },
  };
}
