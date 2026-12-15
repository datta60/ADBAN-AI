import express from 'express';
import { MongoMemoryServer } from 'mongodb-memory-server';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { createApp } from '../src/app';
import { parseEnv } from '../src/config/env';
import { createLogger } from '../src/config/logger';
import { createErrorHandler } from '../src/core/errors';
import { createRateLimiter } from '../src/middleware/rateLimit';
import { PasswordService } from '../src/modules/auth/password.service';

describe('Phase 2 Auth, Security & User Management', () => {
  let mongod: MongoMemoryServer;
  let app: ReturnType<typeof createApp>['app'];
  let dbAdapter: ReturnType<typeof createApp>['dbAdapter'];

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    const env = parseEnv({
      NODE_ENV: 'test',
      LOG_LEVEL: 'error',
      MONGODB_URI: mongod.getUri(),
      MONGODB_DB_NAME: 'adban_auth_test',
      JWT_ACCESS_SECRET: 'test-access-secret-must-be-32-chars-minimum-1',
      JWT_REFRESH_SECRET: 'test-refresh-secret-must-be-32-chars-minimum-2',
    });
    const ctx = createApp(env, createLogger('error'));
    app = ctx.app;
    dbAdapter = ctx.dbAdapter;
    await dbAdapter.initialize();
  }, 60_000);

  afterAll(async () => {
    await dbAdapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('hashes with Argon2id by default and supports bcryptjs fallback verification', async () => {
    const argonSvc = new PasswordService();
    const argonHash = await argonSvc.hash('StrongPass123');
    expect(argonHash.startsWith('$argon2id$')).toBe(true);
    expect(await argonSvc.verify('StrongPass123', argonHash)).toBe(true);
    expect(await argonSvc.verify('WrongPass123', argonHash)).toBe(false);

    const bcryptSvc = new PasswordService({ preferBcryptFallback: true });
    const bcryptHash = await bcryptSvc.hash('StrongPass123');
    expect(bcryptHash.startsWith('$2')).toBe(true);
    expect(await argonSvc.verify('StrongPass123', bcryptHash)).toBe(true);
  });

  it('registers, validates input with Zod, enforces unique email, and never leaks passwordHash', async () => {
    const badLang = await request(app).post('/api/v1/auth/register').send({
      email: 'bad@example.com',
      password: 'Password123',
      displayName: 'Bad Lang',
      preferredLanguage: 'fr',
    });
    expect(badLang.status).toBe(400);
    expect(badLang.body.error.code).toBe('VALIDATION_ERROR');

    const weakPwd = await request(app).post('/api/v1/auth/register').send({
      email: 'weak@example.com',
      password: 'short',
      displayName: 'Weak Pwd',
      preferredLanguage: 'bn',
    });
    expect(weakPwd.status).toBe(400);

    const regRes = await request(app).post('/api/v1/auth/register').send({
      email: 'arnob@adban.ai',
      password: 'SecurePassword123',
      displayName: 'Arnob Datta',
      preferredLanguage: 'bn',
      deviceInfo: { platform: 'macos', deviceName: 'MacBook Pro' },
    });

    expect(regRes.status).toBe(201);
    expect(regRes.body.success).toBe(true);
    expect(regRes.body.data.accessToken).toBeTruthy();
    expect(regRes.body.data.refreshToken).toBeTruthy();
    expect(regRes.body.data.user.email).toBe('arnob@adban.ai');
    expect(regRes.body.data.user.preferences.language).toBe('bn');
    expect(regRes.body.data.user.passwordHash).toBeUndefined();

    const dupRes = await request(app).post('/api/v1/auth/register').send({
      email: 'ARNOB@adban.ai',
      password: 'SecurePassword123',
      displayName: 'Duplicate',
      preferredLanguage: 'en',
    });
    expect(dupRes.status).toBe(409);
    expect(dupRes.body.error.code).toBe('EMAIL_ALREADY_EXISTS');
  });

  it('logs in, protects /users/me, rotates refresh tokens, and detects token reuse', async () => {
    const wrongLogin = await request(app).post('/api/v1/auth/login').send({
      email: 'arnob@adban.ai',
      password: 'WrongPassword123',
    });
    expect(wrongLogin.status).toBe(401);

    const loginRes = await request(app).post('/api/v1/auth/login').send({
      email: 'arnob@adban.ai',
      password: 'SecurePassword123',
      deviceInfo: { platform: 'windows', deviceName: 'Win Workstation' },
    });
    expect(loginRes.status).toBe(200);

    const access1 = loginRes.body.data.accessToken as string;
    const refresh1 = loginRes.body.data.refreshToken as string;

    // Unauthenticated access rejected
    const noAuth = await request(app).get('/api/v1/users/me');
    expect(noAuth.status).toBe(401);

    // Refresh token cannot be used as Bearer access token
    const wrongTokenType = await request(app)
      .get('/api/v1/users/me')
      .set('Authorization', `Bearer ${refresh1}`);
    expect(wrongTokenType.status).toBe(401);

    // Valid access token succeeds
    const meRes = await request(app)
      .get('/api/v1/users/me')
      .set('Authorization', `Bearer ${access1}`);
    expect(meRes.status).toBe(200);
    expect(meRes.body.data.user.email).toBe('arnob@adban.ai');
    expect(meRes.body.data.user.passwordHash).toBeUndefined();

    // Rotate refresh1 -> refresh2
    const rotRes = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: refresh1 });
    expect(rotRes.status).toBe(200);
    const refresh2 = rotRes.body.data.refreshToken as string;
    expect(refresh2).not.toBe(refresh1);

    // Replay old refresh1 -> triggers reuse detection & revokes family (invalidating refresh2!)
    const replayRes = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: refresh1 });
    expect(replayRes.status).toBe(401);
    expect(replayRes.body.error.code).toBe('AUTH_TOKEN_REUSE_DETECTED');

    const compromisedFamilyRes = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: refresh2 });
    expect(compromisedFamilyRes.status).toBe(401);
  });

  it('uses HttpOnly refresh cookie + CSRF double-submit protection for Web clients', async () => {
    const agent = request.agent(app);

    const loginRes = await agent
      .post('/api/v1/auth/login')
      .set('X-Client-Platform', 'web')
      .send({
        email: 'arnob@adban.ai',
        password: 'SecurePassword123',
      });

    expect(loginRes.status).toBe(200);
    expect(loginRes.body.data.refreshToken).toBeUndefined();
    expect(loginRes.body.data.accessToken).toBeTruthy();
    const csrf1 = loginRes.body.data.csrfToken as string;
    expect(csrf1).toBeTruthy();

    const setCookies = loginRes.headers['set-cookie'] as unknown as string[];
    expect(setCookies.some((c) => c.includes('adban_refresh_token=') && c.includes('HttpOnly'))).toBe(true);

    // Missing CSRF token on cookie refresh -> 403
    const missingCsrf = await agent
      .post('/api/v1/auth/refresh')
      .set('X-Client-Platform', 'web')
      .send({});
    expect(missingCsrf.status).toBe(403);
    expect(missingCsrf.body.error.code).toBe('CSRF_TOKEN_INVALID');

    // Valid CSRF token rotates Web cookie & returns new accessToken + csrfToken
    const refreshRes = await agent
      .post('/api/v1/auth/refresh')
      .set('X-Client-Platform', 'web')
      .set('X-CSRF-Token', csrf1)
      .send({});
    expect(refreshRes.status).toBe(200);
    expect(refreshRes.body.data.refreshToken).toBeUndefined();
    expect(refreshRes.body.data.accessToken).toBeTruthy();
    const csrf2 = refreshRes.body.data.csrfToken as string;

    // Logout with CSRF clears cookies and revokes session
    const logoutRes = await agent
      .post('/api/v1/auth/logout')
      .set('X-Client-Platform', 'web')
      .set('X-CSRF-Token', csrf2)
      .send({});
    expect(logoutRes.status).toBe(200);
    expect(logoutRes.body.data.loggedOut).toBe(true);
  });

  it('updates user profile, changes password, and revokes active sessions', async () => {
    const loginRes = await request(app).post('/api/v1/auth/login').send({
      email: 'arnob@adban.ai',
      password: 'SecurePassword123',
    });
    const accessToken = loginRes.body.data.accessToken as string;
    const refreshToken = loginRes.body.data.refreshToken as string;

    const patchRes = await request(app)
      .patch('/api/v1/users/me')
      .set('Authorization', `Bearer ${accessToken}`)
      .send({
        displayName: 'Arnob Datta (BD)',
        preferences: { language: 'hi', theme: 'light' },
      });
    expect(patchRes.status).toBe(200);
    expect(patchRes.body.data.user.displayName).toBe('Arnob Datta (BD)');
    expect(patchRes.body.data.user.preferences.language).toBe('hi');

    const badPatch = await request(app)
      .patch('/api/v1/users/me')
      .set('Authorization', `Bearer ${accessToken}`)
      .send({ preferences: { language: 'de' } });
    expect(badPatch.status).toBe(400);

    const pwdRes = await request(app)
      .patch('/api/v1/users/me/password')
      .set('Authorization', `Bearer ${accessToken}`)
      .send({
        currentPassword: 'SecurePassword123',
        newPassword: 'NewSecurePassword456',
      });
    expect(pwdRes.status).toBe(200);
    expect(pwdRes.body.data.passwordUpdated).toBe(true);
    expect(pwdRes.body.data.revokedSessions).toBeGreaterThanOrEqual(1);

    // Prior refresh token is now revoked
    const postChangeRefresh = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken });
    expect(postChangeRefresh.status).toBe(401);
  });

  it('enforces sliding-window rate limiting with 429 RATE_LIMIT_EXCEEDED', async () => {
    const limitedApp = express();
    const limiter = createRateLimiter({ windowMs: 60_000, maxRequests: 2 });
    limitedApp.post('/login', limiter, (_req, res) => res.json({ ok: true }));
    limitedApp.use(createErrorHandler(createLogger('error')));

    expect((await request(limitedApp).post('/login')).status).toBe(200);
    expect((await request(limitedApp).post('/login')).status).toBe(200);
    const blocked = await request(limitedApp).post('/login');
    expect(blocked.status).toBe(429);
    expect(blocked.body.error.code).toBe('RATE_LIMIT_EXCEEDED');
  });
});
