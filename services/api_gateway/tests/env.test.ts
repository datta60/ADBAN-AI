import { describe, expect, it } from 'vitest';
import { parseEnv } from '../src/config/env';

describe('parseEnv', () => {
  it('applies safe Phase 1 defaults when optional vars are omitted', () => {
    const env = parseEnv({});
    expect(env.NODE_ENV).toBe('development');
    expect(env.PORT).toBe(4000);
    expect(env.HOST).toBe('127.0.0.1');
    expect(env.DEFAULT_LANGUAGE).toBe('en');
    expect(env.API_VERSION).toBe('v1');
    expect(env.MONGODB_URI).toBeUndefined();
    expect(env.CORS_ORIGIN).toEqual(['http://localhost:3000', 'http://localhost:8080']);
  });

  it('rejects unsupported DEFAULT_LANGUAGE outside en/bn/hi', () => {
    expect(() => parseEnv({ DEFAULT_LANGUAGE: 'fr' })).toThrow(/Invalid environment configuration/);
  });

  it('rejects invalid port numbers', () => {
    expect(() => parseEnv({ PORT: '99999' })).toThrow(/Invalid environment configuration/);
  });
});
