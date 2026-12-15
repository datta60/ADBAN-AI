import { describe, expect, it } from 'vitest';
import { parseEnv } from '../src/config/env';

describe('parseEnv', () => {
  it('applies safe development defaults when optional vars are omitted', () => {
    const env = parseEnv({});
    expect(env.NODE_ENV).toBe('development');
    expect(env.PORT).toBe(4000);
    expect(env.HOST).toBe('127.0.0.1');
    expect(env.DEFAULT_LANGUAGE).toBe('en');
    expect(env.API_VERSION).toBe('v1');
    expect(env.MONGODB_URI).toBeUndefined();
    expect(env.MONGODB_DB_NAME).toBe('adban_ai');
    expect(env.JWT_ACCESS_SECRET.length).toBeGreaterThanOrEqual(32);
    expect(env.JWT_REFRESH_SECRET.length).toBeGreaterThanOrEqual(32);
    expect(env.JWT_ACCESS_SECRET).not.toBe(env.JWT_REFRESH_SECRET);
    expect(env.COOKIE_SECURE).toBe(false);
    expect(env.CORS_ORIGIN).toEqual(['http://localhost:3000', 'http://localhost:8080']);
  });

  it('rejects unsupported DEFAULT_LANGUAGE outside en/bn/hi', () => {
    expect(() => parseEnv({ DEFAULT_LANGUAGE: 'fr' })).toThrow(/Invalid environment configuration/);
  });

  it('rejects invalid port numbers', () => {
    expect(() => parseEnv({ PORT: '99999' })).toThrow(/Invalid environment configuration/);
  });

  it('requires MONGODB_URI and distinct 32+ char JWT secrets in production', () => {
    expect(() =>
      parseEnv({
        NODE_ENV: 'production',
      }),
    ).toThrow(/MONGODB_URI is required in production/);

    expect(() =>
      parseEnv({
        NODE_ENV: 'production',
        MONGODB_URI: 'mongodb+srv://user:pass@cluster.example.net/adban',
        JWT_ACCESS_SECRET: 'short',
        JWT_REFRESH_SECRET: 'short',
      }),
    ).toThrow(/at least 32 characters/);

    expect(() =>
      parseEnv({
        NODE_ENV: 'production',
        MONGODB_URI: 'mongodb+srv://user:pass@cluster.example.net/adban',
        JWT_ACCESS_SECRET: 'a'.repeat(32),
        JWT_REFRESH_SECRET: 'a'.repeat(32),
      }),
    ).toThrow(/distinct from JWT_ACCESS_SECRET/);

    const prod = parseEnv({
      NODE_ENV: 'production',
      MONGODB_URI: 'mongodb+srv://user:pass@cluster.example.net/adban',
      JWT_ACCESS_SECRET: 'a'.repeat(32),
      JWT_REFRESH_SECRET: 'b'.repeat(32),
    });
    expect(prod.COOKIE_SECURE).toBe(true);
  });
});
