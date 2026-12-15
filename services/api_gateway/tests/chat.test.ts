import express from 'express';
import { MongoMemoryServer } from 'mongodb-memory-server';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { ObjectId } from 'mongodb';
import { createApp } from '../src/app';
import { parseEnv } from '../src/config/env';
import { createLogger } from '../src/config/logger';
import { createErrorHandler } from '../src/core/errors';
import { createRateLimiter } from '../src/middleware/rateLimit';
import type { IAIProvider } from '../src/modules/ai/ai.provider';
import { ChatService } from '../src/modules/chat/chat.service';

describe('Phase 3 Chat & Conversation APIs', () => {
  let mongod: MongoMemoryServer;
  let app: ReturnType<typeof createApp>['app'];
  let dbAdapter: ReturnType<typeof createApp>['dbAdapter'];
  let tokenA: string;
  let tokenB: string;

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    const env = parseEnv({
      NODE_ENV: 'test',
      LOG_LEVEL: 'error',
      MONGODB_URI: mongod.getUri(),
      MONGODB_DB_NAME: 'adban_chat_test',
      JWT_ACCESS_SECRET: 'test-access-secret-must-be-32-chars-minimum-1',
      JWT_REFRESH_SECRET: 'test-refresh-secret-must-be-32-chars-minimum-2',
    });
    const ctx = createApp(env, createLogger('error'));
    app = ctx.app;
    dbAdapter = ctx.dbAdapter;
    await dbAdapter.initialize();

    const regA = await request(app).post('/api/v1/auth/register').send({
      email: 'usera@adban.ai',
      password: 'Password123',
      displayName: 'User A',
      preferredLanguage: 'bn',
    });
    tokenA = regA.body.data.accessToken as string;

    const regB = await request(app).post('/api/v1/auth/register').send({
      email: 'userb@adban.ai',
      password: 'Password123',
      displayName: 'User B',
      preferredLanguage: 'en',
    });
    tokenB = regB.body.data.accessToken as string;
  }, 60_000);

  afterAll(async () => {
    await dbAdapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('requires authentication on all chat and conversation routes', async () => {
    expect((await request(app).get('/api/v1/conversations')).status).toBe(401);
    expect((await request(app).post('/api/v1/conversations').send({})).status).toBe(401);
    expect(
      (await request(app).post('/api/v1/chat/messages').send({ content: 'Hi' })).status,
    ).toBe(401);
  });

  it('validates message length, ObjectId, and supported en/bn/hi languages with Zod', async () => {
    const emptyMsg = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ content: '   ' });
    expect(emptyMsg.status).toBe(400);

    const tooLongMsg = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ content: 'a'.repeat(4001) });
    expect(tooLongMsg.status).toBe(400);

    const badLang = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ content: 'Hello', language: 'fr' });
    expect(badLang.status).toBe(400);

    const badId = await request(app)
      .get('/api/v1/conversations/not-an-object-id')
      .set('Authorization', `Bearer ${tokenA}`);
    expect(badId.status).toBe(400);
  });

  it('creates conversation via chat/messages, preserves sequence, renames, pins, and isolates ownership', async () => {
    const send1 = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({
        content: 'Ajke amar meeting ache 4 tay, remind koro',
        language: 'bn',
      });

    expect(send1.status).toBe(201);
    const convId = send1.body.data.conversation.id as string;
    expect(send1.body.data.userMessage.sequence).toBe(1);
    expect(send1.body.data.assistantMessage.sequence).toBe(2);
    expect(send1.body.data.assistantMessage.content).toContain('বাংলিশ ইনপুট শনাক্ত হয়েছে');

    const send2 = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({
        conversationId: convId,
        content: 'Summarize in Hindi please',
        language: 'hi',
      });
    expect(send2.status).toBe(201);
    expect(send2.body.data.userMessage.sequence).toBe(3);
    expect(send2.body.data.assistantMessage.sequence).toBe(4);
    expect(send2.body.data.assistantMessage.content).toContain('लोकल मॉक AI');

    // User B cannot access, rename, post into, or delete User A's conversation
    const bGet = await request(app)
      .get(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenB}`);
    expect(bGet.status).toBe(404);

    const bPatch = await request(app)
      .patch(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenB}`)
      .send({ title: 'Hijacked' });
    expect(bPatch.status).toBe(404);

    const bPost = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenB}`)
      .send({ conversationId: convId, content: 'Injected' });
    expect(bPost.status).toBe(404);

    const bDelete = await request(app)
      .delete(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenB}`);
    expect(bDelete.status).toBe(404);

    // User A renames & pins
    const aPatch = await request(app)
      .patch(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ title: 'Dhaka Meeting Plan', isPinned: true });
    expect(aPatch.status).toBe(200);
    expect(aPatch.body.data.conversation.title).toBe('Dhaka Meeting Plan');
    expect(aPatch.body.data.conversation.isPinned).toBe(true);

    // User A lists & fetches messages in order
    const listRes = await request(app)
      .get('/api/v1/conversations?pinned=true')
      .set('Authorization', `Bearer ${tokenA}`);
    expect(listRes.status).toBe(200);
    expect(listRes.body.data.conversations.length).toBe(1);

    const historyRes = await request(app)
      .get(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`);
    expect(historyRes.status).toBe(200);
    expect(
      historyRes.body.data.messages.map((m: { sequence: number }) => m.sequence),
    ).toEqual([1, 2, 3, 4]);

    // User A soft-deletes conversation
    const delRes = await request(app)
      .delete(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`);
    expect(delRes.status).toBe(200);

    const afterDel = await request(app)
      .get(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`);
    expect(afterDel.status).toBe(404);
  });

  it('enforces per-user rate limiting with 429 RATE_LIMIT_EXCEEDED', async () => {
    const limitedApp = express();
    const limiter = createRateLimiter({
      windowMs: 60_000,
      maxRequests: 2,
      keyBy: 'user',
    });
    limitedApp.use((req, _res, next) => {
      req.user = {
        id: req.header('x-test-user') ?? 'user-1',
        email: 'test@adban.ai',
        role: 'user',
      };
      next();
    });
    limitedApp.post('/messages', limiter, (_req, res) => res.json({ ok: true }));
    limitedApp.use(createErrorHandler(createLogger('error')));

    expect(
      (await request(limitedApp).post('/messages').set('x-test-user', 'u1')).status,
    ).toBe(200);
    expect(
      (await request(limitedApp).post('/messages').set('x-test-user', 'u1')).status,
    ).toBe(200);
    expect(
      (await request(limitedApp).post('/messages').set('x-test-user', 'u1')).status,
    ).toBe(429);
    // Different user has independent quota
    expect(
      (await request(limitedApp).post('/messages').set('x-test-user', 'u2')).status,
    ).toBe(200);
  });

  it('rejects sending messages to deleted conversations and isolates user listings', async () => {
    const createRes = await request(app)
      .post('/api/v1/conversations')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ title: 'To Be Deleted', language: 'en' });
    expect(createRes.status).toBe(201);
    const convId = createRes.body.data.conversation.id as string;

    // User B cannot see User A's conversations in list
    const bList = await request(app)
      .get('/api/v1/conversations')
      .set('Authorization', `Bearer ${tokenB}`);
    expect(bList.status).toBe(200);
    expect(
      bList.body.data.conversations.some((c: { id: string }) => c.id === convId),
    ).toBe(false);

    // Delete as User A
    const delRes = await request(app)
      .delete(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`);
    expect(delRes.status).toBe(200);

    // Sending a message to deleted conversation returns 404
    const sendAfterDel = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ conversationId: convId, content: 'Should fail' });
    expect(sendAfterDel.status).toBe(404);
    expect(sendAfterDel.body.error.code).toBe('CONVERSATION_NOT_FOUND');
  });

  it('handles concurrent messages cleanly with unique monotonic sequences', async () => {
    const createRes = await request(app)
      .post('/api/v1/conversations')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ title: 'Concurrency Test', language: 'en' });
    const convId = createRes.body.data.conversation.id as string;

    const results = await Promise.all(
      [1, 2, 3, 4, 5].map((n) =>
        request(app)
          .post('/api/v1/chat/messages')
          .set('Authorization', `Bearer ${tokenA}`)
          .send({ conversationId: convId, content: `Concurrent #${n}` }),
      ),
    );

    for (const r of results) {
      expect(r.status).toBe(201);
    }

    const historyRes = await request(app)
      .get(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`);
    expect(historyRes.status).toBe(200);
    const seqs = historyRes.body.data.messages.map(
      (m: { sequence: number }) => m.sequence,
    );
    expect(seqs).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
  });

  it('enforces unique sequence index and leaves zero orphans if AI generation fails', async () => {
    const db = dbAdapter.getDb();
    const convOid = new ObjectId();
    const userOid = new ObjectId();

    await db.collection('messages').insertOne({
      conversationId: convOid,
      userId: userOid,
      sequence: 1,
      role: 'user',
      content: 'First',
      language: 'en',
      aiMeta: null,
      isDeleted: false,
      createdAt: new Date(),
    });

    await expect(
      db.collection('messages').insertOne({
        conversationId: convOid,
        userId: userOid,
        sequence: 1,
        role: 'assistant',
        content: 'Duplicate sequence',
        language: 'en',
        aiMeta: null,
        isDeleted: false,
        createdAt: new Date(),
      }),
    ).rejects.toThrow(/duplicate key/i);

    const failingProvider: IAIProvider = {
      name: 'failing-mock',
      async generateReply() {
        throw new Error('Simulated AI failure');
      },
    };
    const failingService = new ChatService(dbAdapter, failingProvider);
    const beforeConvs = await db
      .collection('conversations')
      .countDocuments({ userId: userOid });
    const beforeMsgs = await db
      .collection('messages')
      .countDocuments({ userId: userOid });

    await expect(
      failingService.sendMessage({
        userId: userOid.toHexString(),
        content: 'Should not orphan DB records',
        language: 'en',
      }),
    ).rejects.toThrow('Simulated AI failure');

    expect(
      await db.collection('conversations').countDocuments({ userId: userOid }),
    ).toBe(beforeConvs);
    expect(
      await db.collection('messages').countDocuments({ userId: userOid }),
    ).toBe(beforeMsgs);
  });

  it('persists inputMode: voice alongside text messages in unified conversation history', async () => {
    const textTurn = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({ content: 'Start via text', language: 'en' });

    expect(textTurn.status).toBe(201);
    expect(textTurn.body.data.userMessage.inputMode).toBe('text');
    expect(textTurn.body.data.assistantMessage.inputMode).toBe('text');
    const convId = textTurn.body.data.conversation.id as string;

    const voiceTurn = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({
        conversationId: convId,
        content: 'Follow up via voice',
        language: 'bn',
        inputMode: 'voice',
      });

    expect(voiceTurn.status).toBe(201);
    expect(voiceTurn.body.data.userMessage.inputMode).toBe('voice');
    expect(voiceTurn.body.data.assistantMessage.inputMode).toBe('voice');
    expect(voiceTurn.body.data.userMessage.sequence).toBe(3);
    expect(voiceTurn.body.data.assistantMessage.sequence).toBe(4);

    const badInputMode = await request(app)
      .post('/api/v1/chat/messages')
      .set('Authorization', `Bearer ${tokenA}`)
      .send({
        conversationId: convId,
        content: 'Invalid mode',
        inputMode: 'telepathy',
      });
    expect(badInputMode.status).toBe(400);

    const history = await request(app)
      .get(`/api/v1/conversations/${convId}`)
      .set('Authorization', `Bearer ${tokenA}`);
    expect(history.status).toBe(200);
    expect(
      history.body.data.messages.map(
        (m: { inputMode: string; sequence: number }) => ({
          sequence: m.sequence,
          inputMode: m.inputMode,
        }),
      ),
    ).toEqual([
      { sequence: 1, inputMode: 'text' },
      { sequence: 2, inputMode: 'text' },
      { sequence: 3, inputMode: 'voice' },
      { sequence: 4, inputMode: 'voice' },
    ]);
  });
});
