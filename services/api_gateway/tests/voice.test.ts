import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { parseEnv } from '../src/config/env';
import { createLogger } from '../src/config/logger';
import { TokenService } from '../src/modules/auth/token.service';
import { MockVoiceProvider } from '../src/modules/voice/mock.voice.provider';
import { createVoiceProviders } from '../src/modules/voice/voice.factory';

describe('Phase 4 Stage 1 — Voice Architecture & Capabilities', () => {
  it('supports strict en, bn, and hi locales in MockVoiceProvider', async () => {
    const env = parseEnv({});
    const { stt, tts } = createVoiceProviders(env);

    expect(stt).toBeInstanceOf(MockVoiceProvider);
    expect(stt.supportsLocale('en')).toBe(true);
    expect(stt.supportsLocale('bn')).toBe(true);
    expect(stt.supportsLocale('hi')).toBe(true);

    const bnStt = await stt.transcribe({
      language: 'bn',
      transcriptHint: 'আজকের আবহাওয়া কেমন?',
    });
    expect(bnStt.localeUsed).toBe('bn-BD');
    expect(bnStt.text).toBe('আজকের আবহাওয়া কেমন?');

    const hiTts = await tts.synthesize({
      language: 'hi',
      text: 'नमस्ते अर्णब',
    });
    expect(hiTts.accepted).toBe(true);
    expect(hiTts.localeUsed).toBe('hi-IN');
  });

  it('requires authentication on GET /api/v1/voice/capabilities and enforces privacy guarantees', async () => {
    const env = parseEnv({ NODE_ENV: 'test', LOG_LEVEL: 'error' });
    const { app } = createApp(env, createLogger('error'));

    const unauth = await request(app).get('/api/v1/voice/capabilities');
    expect(unauth.status).toBe(401);

    const tokenService = new TokenService(env);
    const accessToken = tokenService.signAccessToken({
      id: '507f1f77bcf86cd799439011',
      email: 'arnob@adban.ai',
      role: 'user',
    });

    const authed = await request(app)
      .get('/api/v1/voice/capabilities')
      .set('Authorization', `Bearer ${accessToken}`)
      .set('X-ADBAN-Lang', 'bn');

    expect(authed.status).toBe(200);
    expect(authed.body.success).toBe(true);
    expect(authed.body.data.providerMode).toBe('device_local');
    expect(authed.body.data.activeLanguage).toBe('bn');
    expect(authed.body.data.supportedLanguages).toEqual(['en', 'bn', 'hi']);
    expect(authed.body.data.privacyGuarantees).toEqual({
      explicitUserConsentRequired: true,
      continuousListeningDefault: false,
      rawAudioUploadedToServer: false,
    });
  });
});
