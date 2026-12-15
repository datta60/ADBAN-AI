import { describe, expect, it } from 'vitest';
import { parseEnv } from '../src/config/env';
import { createAIProvider } from '../src/modules/ai/ai.factory';
import { looksLikeBanglish, MockAIProvider } from '../src/modules/ai/mock.provider';

describe('Stage 1 — AI Provider Foundation', () => {
  it('selects mock-local provider by default via createAIProvider', () => {
    const env = parseEnv({});
    const provider = createAIProvider(env);
    expect(provider.name).toBe('mock-local');
    expect(provider).toBeInstanceOf(MockAIProvider);
  });

  it('detects Banglish input accurately without false-positiving Bengali script', () => {
    expect(looksLikeBanglish('Ajke amar meeting ache 4 tay, remind koro')).toBe(true);
    expect(looksLikeBanglish('আজকে আমার মিটিং আছে')).toBe(false);
    expect(looksLikeBanglish('Schedule a meeting for 4 PM')).toBe(false);
  });

  it('generates truthful local mock responses in en, bn (Bangla & Banglish), and hi', async () => {
    const provider = new MockAIProvider();

    const enRes = await provider.generateReply({
      userId: 'u1',
      conversationId: 'c1',
      language: 'en',
      messages: [{ role: 'user', content: 'Summarize today tasks' }],
      personality: { proactivityLevel: 'balanced', banglishResponseMode: 'bangla_script' },
    });
    expect(enRes.provider).toBe('mock-local');
    expect(enRes.model).toBe('adban-mock-v1');
    expect(enRes.content).toContain('ADBAN Local Mock AI');
    expect(enRes.usage.inputTokens).toBeGreaterThan(0);
    expect(enRes.usage.outputTokens).toBeGreaterThan(0);

    const bnBanglishRes = await provider.generateReply({
      userId: 'u1',
      conversationId: 'c1',
      language: 'bn',
      messages: [{ role: 'user', content: 'Ajke amar kaj ki ache bolo' }],
      personality: { proactivityLevel: 'off', banglishResponseMode: 'bangla_script' },
    });
    expect(bnBanglishRes.content).toContain('বাংলিশ ইনপুট শনাক্ত হয়েছে');
    expect(bnBanglishRes.content).toContain('লোকাল মক');

    const bnMatchUserRes = await provider.generateReply({
      userId: 'u1',
      conversationId: 'c1',
      language: 'bn',
      messages: [{ role: 'user', content: 'Kemon acho tumi?' }],
      personality: { proactivityLevel: 'proactive', banglishResponseMode: 'match_user' },
    });
    expect(bnMatchUserRes.content).toContain('[ADBAN Mock AI]');

    const hiRes = await provider.generateReply({
      userId: 'u1',
      conversationId: 'c1',
      language: 'hi',
      messages: [{ role: 'user', content: 'आज का सारांश बताएं' }],
      personality: { proactivityLevel: 'balanced', banglishResponseMode: 'bangla_script' },
    });
    expect(hiRes.content).toContain('लोकल मॉक AI');
  });
});
