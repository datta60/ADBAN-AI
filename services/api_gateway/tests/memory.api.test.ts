import express from 'express';
import { MongoMemoryServer } from 'mongodb-memory-server';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { parseEnv } from '../src/config/env';
import { createLogger } from '../src/config/logger';
import { createErrorHandler } from '../src/core/errors';
import { MongoAtlasAdapter } from '../src/db/mongoClient';
import { TokenService } from '../src/modules/auth/token.service';
import { createMemoryRouter } from '../src/modules/memory/memory.router';
import { MemoryService } from '../src/modules/memory/memory.service';

async function registerUser(
  app: ReturnType<typeof createApp>['app'],
  email: string,
  displayName: string,
) {
  const res = await request(app).post('/api/v1/auth/register').send({
    email,
    password: 'StrongPassword!2026',
    displayName,
    preferredLanguage: 'en',
  });
  expect(res.status).toBe(201);
  return {
    token: res.body.data.accessToken as string,
    userId: res.body.data.user.id as string,
  };
}

describe('Phase 5 Stage 3 — Memory REST APIs & Service Layer', () => {
  let mongod: MongoMemoryServer;
  let adapter: MongoAtlasAdapter;
  let app: ReturnType<typeof createApp>['app'];

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    const env = parseEnv({
      NODE_ENV: 'test',
      LOG_LEVEL: 'error',
      MONGODB_URI: mongod.getUri(),
      MONGODB_DB_NAME: 'adban_ai_phase5_s3_test',
      JWT_ACCESS_SECRET: 'test-access-secret-minimum-32-chars-ok',
      JWT_REFRESH_SECRET: 'test-refresh-secret-minimum-32-chars-ok',
    });
    const logger = createLogger('error');
    const built = createApp(env, logger);
    adapter = built.dbAdapter;
    await adapter.initialize();
    app = built.app;
  }, 60_000);

  afterAll(async () => {
    await adapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('requires authentication on all memory and settings endpoints', async () => {
    const fakeId = '507f1f77bcf86cd799439011';
    const checks = await Promise.all([
      request(app).get('/api/v1/memories'),
      request(app).post('/api/v1/memories').send({ content: 'Test' }),
      request(app).get(`/api/v1/memories/${fakeId}`),
      request(app).patch(`/api/v1/memories/${fakeId}`).send({ content: 'Test' }),
      request(app).delete(`/api/v1/memories/${fakeId}`),
      request(app).patch(`/api/v1/memories/${fakeId}/pin`).send({ isPinned: true }),
      request(app).post(`/api/v1/memories/${fakeId}/approve`),
      request(app).post(`/api/v1/memories/${fakeId}/dismiss`),
      request(app).delete('/api/v1/memories'),
      request(app).get('/api/v1/memories/settings'),
      request(app).patch('/api/v1/memories/settings').send({ memoryEnabled: false }),
    ]);

    for (const res of checks) {
      expect(res.status).toBe(401);
      expect(res.body.success).toBe(false);
    }
  });

  it('supports manual CRUD, pin/unpin, mass-assignment rejection, and cross-user 404 isolation', async () => {
    const userA = await registerUser(app, 'mem-a@adban.ai', 'User A');
    const userB = await registerUser(app, 'mem-b@adban.ai', 'User B');

    // Mass assignment of internal fields must fail strict Zod validation
    const massAssign = await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({
        category: 'fact',
        content: 'Uses Flutter daily',
        userId: userB.userId,
        status: 'active',
        confidence: 1,
      });
    expect(massAssign.status).toBe(400);

    // Valid manual creation
    const created = await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({
        category: 'preference',
        content: 'Prefers Bangla UI with dark theme',
        language: 'bn',
      });
    expect(created.status).toBe(201);
    const memId = created.body.data.memory.id as string;
    expect(created.body.data.memory.status).toBe('active');

    // Get by ID (owner succeeds, userB gets 404)
    const getOwn = await request(app)
      .get(`/api/v1/memories/${memId}`)
      .set('Authorization', `Bearer ${userA.token}`);
    expect(getOwn.status).toBe(200);

    const getCross = await request(app)
      .get(`/api/v1/memories/${memId}`)
      .set('Authorization', `Bearer ${userB.token}`);
    expect(getCross.status).toBe(404);
    expect(getCross.body.error.code).toBe('MEMORY_NOT_FOUND');

    // Pin / Unpin (cross-user gets 404)
    const crossPin = await request(app)
      .patch(`/api/v1/memories/${memId}/pin`)
      .set('Authorization', `Bearer ${userB.token}`)
      .send({ isPinned: true });
    expect(crossPin.status).toBe(404);

    const pinRes = await request(app)
      .patch(`/api/v1/memories/${memId}/pin`)
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ isPinned: true });
    expect(pinRes.status).toBe(200);
    expect(pinRes.body.data.memory.isPinned).toBe(true);

    // Update content and category
    const patchRes = await request(app)
      .patch(`/api/v1/memories/${memId}`)
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ content: 'Prefers Bangla and English UI', category: 'profile' });
    expect(patchRes.status).toBe(200);
    expect(patchRes.body.data.memory.content).toBe('Prefers Bangla and English UI');
    expect(patchRes.body.data.memory.category).toBe('profile');

    // List and search
    const listRes = await request(app)
      .get('/api/v1/memories?q=Bangla&category=profile')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(listRes.status).toBe(200);
    expect(listRes.body.data.memories).toHaveLength(1);
    expect(listRes.body.data.counts.active).toBe(1);

    // Cross-user delete fails with 404; owner delete removes physically
    const crossDel = await request(app)
      .delete(`/api/v1/memories/${memId}`)
      .set('Authorization', `Bearer ${userB.token}`);
    expect(crossDel.status).toBe(404);

    const delRes = await request(app)
      .delete(`/api/v1/memories/${memId}`)
      .set('Authorization', `Bearer ${userA.token}`);
    expect(delRes.status).toBe(200);
    expect(delRes.body.data.deleted).toBe(true);

    const afterDel = await request(app)
      .get(`/api/v1/memories/${memId}`)
      .set('Authorization', `Bearer ${userA.token}`);
    expect(afterDel.status).toBe(404);
  });

  it('blocks secrets, enforces pending_consent on sensitive info, and supports approve/dismiss', async () => {
    const userA = await registerUser(app, 'consent-a@adban.ai', 'Consent A');
    const userB = await registerUser(app, 'consent-b@adban.ai', 'Consent B');

    // Secret credential must be blocked
    const secretCreate = await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({
        category: 'fact',
        content: 'My API key is sk-proj-abcdefghijklmnopqrstuvwxyz1234',
      });
    expect(secretCreate.status).toBe(400);
    expect(secretCreate.body.error.code).toBe('MEMORY_SECRET_BLOCKED');

    // Sensitive personal info enters pending_consent, never active
    const sensitiveCreate = await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({
        category: 'profile',
        content: 'My passport number is BG9988776',
        isPinned: true,
      });
    expect(sensitiveCreate.status).toBe(201);
    const pendingId = sensitiveCreate.body.data.memory.id as string;
    expect(sensitiveCreate.body.data.memory.status).toBe('pending_consent');
    expect(sensitiveCreate.body.data.memory.isSensitive).toBe(true);

    // Active listing must NOT include pending_consent memory
    const activeList = await request(app)
      .get('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(activeList.body.data.memories).toHaveLength(0);
    expect(activeList.body.data.counts.pending).toBe(1);

    // Cross-user approve must return 404
    const crossApprove = await request(app)
      .post(`/api/v1/memories/${pendingId}/approve`)
      .set('Authorization', `Bearer ${userB.token}`);
    expect(crossApprove.status).toBe(404);

    // Owner approve activates the memory
    const approveRes = await request(app)
      .post(`/api/v1/memories/${pendingId}/approve`)
      .set('Authorization', `Bearer ${userA.token}`);
    expect(approveRes.status).toBe(200);
    expect(approveRes.body.data.memory.status).toBe('active');

    // Second sensitive memory -> dismiss physically deletes it
    const pending2 = await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({
        category: 'fact',
        content: 'My NID number is 1990123456789',
      });
    const pending2Id = pending2.body.data.memory.id as string;

    const crossDismiss = await request(app)
      .post(`/api/v1/memories/${pending2Id}/dismiss`)
      .set('Authorization', `Bearer ${userB.token}`);
    expect(crossDismiss.status).toBe(404);

    const dismissRes = await request(app)
      .post(`/api/v1/memories/${pending2Id}/dismiss`)
      .set('Authorization', `Bearer ${userA.token}`);
    expect(dismissRes.status).toBe(200);
    expect(dismissRes.body.data.dismissed).toBe(true);

    const checkDeleted = await request(app)
      .get(`/api/v1/memories/${pending2Id}`)
      .set('Authorization', `Bearer ${userA.token}`);
    expect(checkDeleted.status).toBe(404);
  });

  it('supports settings defaults/updates and isolated clear-all', async () => {
    const userA = await registerUser(app, 'settings-a@adban.ai', 'Settings A');
    const userB = await registerUser(app, 'settings-b@adban.ai', 'Settings B');

    const defRes = await request(app)
      .get('/api/v1/memories/settings')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(defRes.status).toBe(200);
    expect(defRes.body.data.settings.memoryEnabled).toBe(true);
    expect(defRes.body.data.settings.askBeforeSavingSensitive).toBe(true);

    const updRes = await request(app)
      .patch('/api/v1/memories/settings')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ autoExtractEnabled: false, retentionDays: 30 });
    expect(updRes.status).toBe(200);
    expect(updRes.body.data.settings.autoExtractEnabled).toBe(false);
    expect(updRes.body.data.settings.retentionDays).toBe(30);

    // Create memories for both users, then clear-all for userA
    await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ category: 'fact', content: 'User A fact one' });
    await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userB.token}`)
      .send({ category: 'fact', content: 'User B fact one' });

    const clearRes = await request(app)
      .delete('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(clearRes.status).toBe(200);
    expect(clearRes.body.data.deletedCount).toBe(1);

    // User A settings preserved; User B memories untouched
    const settingsAfter = await request(app)
      .get('/api/v1/memories/settings')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(settingsAfter.body.data.settings.retentionDays).toBe(30);

    const listB = await request(app)
      .get('/api/v1/memories')
      .set('Authorization', `Bearer ${userB.token}`);
    expect(listB.body.data.memories).toHaveLength(1);
  });

  it('validates ObjectIds/payloads, enforces rate limits, and handles disconnected DB safely', async () => {
    const userA = await registerUser(app, 'edge-a@adban.ai', 'Edge A');

    const badId = await request(app)
      .get('/api/v1/memories/not-a-valid-id')
      .set('Authorization', `Bearer ${userA.token}`);
    expect(badId.status).toBe(400);

    const badPayload = await request(app)
      .post('/api/v1/memories')
      .set('Authorization', `Bearer ${userA.token}`)
      .send({ category: 'invalid_cat', content: 'x' });
    expect(badPayload.status).toBe(400);

    // Disconnected DB returns 503 DATABASE_UNAVAILABLE
    const disconnectedEnv = parseEnv({
      NODE_ENV: 'test',
      LOG_LEVEL: 'error',
      JWT_ACCESS_SECRET: 'test-access-secret-minimum-32-chars-ok',
      JWT_REFRESH_SECRET: 'test-refresh-secret-minimum-32-chars-ok',
    });
    const disconnectedApp = createApp(disconnectedEnv, createLogger('error')).app;
    const tokenService = new TokenService(disconnectedEnv);
    const syntheticToken = tokenService.signAccessToken({
      id: userA.userId,
      email: 'edge-a@adban.ai',
      role: 'user',
    });
    const dbDownRes = await request(disconnectedApp)
      .get('/api/v1/memories')
      .set('Authorization', `Bearer ${syntheticToken}`);
    expect(dbDownRes.status).toBe(503);
    expect(dbDownRes.body.error.code).toBe('DATABASE_UNAVAILABLE');

    // Rate limit enforcement with tight per-user limit
    const limitedApp = express();
    limitedApp.use(express.json());
    limitedApp.use(
      '/api/v1/memories',
      createMemoryRouter(
        disconnectedEnv,
        new MemoryService(adapter),
        tokenService,
        { rateLimitMax: 2 },
      ),
    );
    limitedApp.use(createErrorHandler(createLogger('error')));

    const r1 = await request(limitedApp)
      .get('/api/v1/memories/settings')
      .set('Authorization', `Bearer ${syntheticToken}`);
    const r2 = await request(limitedApp)
      .get('/api/v1/memories/settings')
      .set('Authorization', `Bearer ${syntheticToken}`);
    const r3 = await request(limitedApp)
      .get('/api/v1/memories/settings')
      .set('Authorization', `Bearer ${syntheticToken}`);

    expect(r1.status).toBe(200);
    expect(r2.status).toBe(200);
    expect(r3.status).toBe(429);
    expect(r3.body.error.code).toBe('RATE_LIMIT_EXCEEDED');
  });
});
