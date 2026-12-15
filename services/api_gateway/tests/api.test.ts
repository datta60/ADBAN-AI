import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { parseEnv } from '../src/config/env';
import { createLogger } from '../src/config/logger';

function buildTestApp() {
  const env = parseEnv({ NODE_ENV: 'test', LOG_LEVEL: 'error' });
  const logger = createLogger('error');
  return createApp(env, logger).app;
}

describe('ADBAN AI API Gateway Phase 1 endpoints', () => {
  it('returns healthy status at GET /api/v1/health', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/health');

    expect(res.status).toBe(200);
    expect(res.headers['x-request-id']).toBeTruthy();
    expect(res.body.success).toBe(true);
    expect(res.body.data.service).toBe('ADBAN AI');
    expect(res.body.data.phase).toBe(1);
    expect(res.body.data.supportedLanguages).toEqual(['en', 'bn', 'hi']);
    expect(res.body.data.database.state).toBe('not_configured');
  });

  it('returns readiness status at GET /api/v1/health/ready', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/health/ready');

    expect(res.status).toBe(200);
    expect(res.body.data.ready).toBe(true);
  });

  it('enforces strict en/bn/hi language guard and rejects unsupported explicit languages', async () => {
    const app = buildTestApp();

    const bnRes = await request(app).get('/api/v1/meta/capabilities').set('x-adban-lang', 'bn-BD');
    expect(bnRes.status).toBe(200);
    expect(bnRes.body.data.activeLanguage).toBe('bn');

    const hiRes = await request(app).get('/api/v1/meta/capabilities?lang=hi');
    expect(hiRes.status).toBe(200);
    expect(hiRes.body.data.activeLanguage).toBe('hi');

    const badRes = await request(app).get('/api/v1/meta/capabilities').set('x-adban-lang', 'es');
    expect(badRes.status).toBe(400);
    expect(badRes.body.success).toBe(false);
    expect(badRes.body.error.code).toBe('UNSUPPORTED_LANGUAGE');
  });

  it('returns 501 PHASE_NOT_ENABLED for future phase modular routes', async () => {
    const app = buildTestApp();
    const res = await request(app).post('/api/v1/memories');

    expect(res.status).toBe(501);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe('PHASE_NOT_ENABLED');
  });

  it('returns 404 ROUTE_NOT_FOUND for unknown routes', async () => {
    const app = buildTestApp();
    const res = await request(app).get('/api/v1/nonexistent');

    expect(res.status).toBe(404);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe('ROUTE_NOT_FOUND');
  });
});
