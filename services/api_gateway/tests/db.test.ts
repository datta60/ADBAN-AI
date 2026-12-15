import { MongoMemoryServer } from 'mongodb-memory-server';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { MongoAtlasAdapter } from '../src/db/mongoClient';
import { ConversationRepository } from '../src/db/repositories/conversation.repository';
import { MessageRepository } from '../src/db/repositories/message.repository';
import { SessionRepository } from '../src/db/repositories/session.repository';
import { toPublicUser, UserRepository } from '../src/db/repositories/user.repository';

describe('MongoDB Adapter & Repositories (In-Memory MongoDB)', () => {
  let mongod: MongoMemoryServer;
  let adapter: MongoAtlasAdapter;

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    adapter = new MongoAtlasAdapter(mongod.getUri(), 'adban_ai_test');
    await adapter.initialize();
  }, 60_000);

  afterAll(async () => {
    await adapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('connects, reports connected status, and creates required indexes', async () => {
    expect(adapter.isConnected()).toBe(true);
    expect(adapter.getStatus().state).toBe('connected');

    const db = adapter.getDb();
    const userIndexes = await db.collection('users').indexes();
    const sessionIndexes = await db.collection('refresh_sessions').indexes();
    const convIndexes = await db.collection('conversations').indexes();
    const msgIndexes = await db.collection('messages').indexes();

    expect(userIndexes.some((idx) => idx.name === 'idx_users_email_unique')).toBe(true);
    expect(sessionIndexes.some((idx) => idx.name === 'idx_sessions_tokenHash_unique')).toBe(true);
    expect(sessionIndexes.some((idx) => idx.name === 'idx_sessions_expiresAt_ttl')).toBe(true);
    expect(convIndexes.some((idx) => idx.name === 'idx_conversations_user_recent')).toBe(true);
    expect(msgIndexes.some((idx) => idx.name === 'idx_messages_conv_seq_unique')).toBe(true);
  });

  it('creates users, enforces unique email, and strips passwordHash in PublicUser', async () => {
    const users = new UserRepository(adapter.getDb());
    const created = await users.createUser({
      email: 'Arnob@Example.com',
      passwordHash: '$argon2id$fakehash',
      displayName: 'Arnob Datta',
      preferredLanguage: 'bn',
    });

    expect(created.email).toBe('arnob@example.com');
    expect(created.preferences.language).toBe('bn');

    const pub = toPublicUser(created);
    expect('passwordHash' in pub).toBe(false);
    expect(pub.email).toBe('arnob@example.com');

    await expect(
      users.createUser({
        email: 'arnob@example.com',
        passwordHash: '$argon2id$other',
        displayName: 'Duplicate',
        preferredLanguage: 'en',
      }),
    ).rejects.toThrow(/duplicate key/i);
  });

  it('creates, rotates, and revokes refresh sessions', async () => {
    const users = new UserRepository(adapter.getDb());
    const sessions = new SessionRepository(adapter.getDb());

    const user = await users.createUser({
      email: 'session-test@example.com',
      passwordHash: '$argon2id$hash',
      displayName: 'Session Tester',
      preferredLanguage: 'en',
    });

    const expiresAt = new Date(Date.now() + 3600_000);
    await sessions.createSession({
      userId: user._id.toHexString(),
      tokenHash: 'hash_1',
      familyId: 'fam_1',
      expiresAt,
      devicePlatform: 'web',
    });

    const rotated = await sessions.rotateSession('hash_1', 'hash_2', expiresAt);
    expect(rotated?.tokenHash).toBe('hash_2');

    const oldSession = await sessions.findByTokenHash('hash_1');
    expect(oldSession?.revokedAt).not.toBeNull();
    expect(oldSession?.replacedByTokenHash).toBe('hash_2');

    const activeBefore = await sessions.listActiveForUser(user._id.toHexString());
    expect(activeBefore).toHaveLength(1);

    await sessions.revokeFamily('fam_1');
    const activeAfter = await sessions.listActiveForUser(user._id.toHexString());
    expect(activeAfter).toHaveLength(0);
  });

  it('stores conversations and ordered messages with strict user ownership', async () => {
    const users = new UserRepository(adapter.getDb());
    const conversations = new ConversationRepository(adapter.getDb());
    const messages = new MessageRepository(adapter.getDb());

    const owner = await users.createUser({
      email: 'chat-owner@example.com',
      passwordHash: '$argon2id$hash',
      displayName: 'Owner',
      preferredLanguage: 'bn',
    });
    const other = await users.createUser({
      email: 'chat-other@example.com',
      passwordHash: '$argon2id$hash',
      displayName: 'Other',
      preferredLanguage: 'en',
    });

    const ownerId = owner._id.toHexString();
    const otherId = other._id.toHexString();

    const conv = await conversations.create({
      userId: ownerId,
      title: 'Dhaka Plan',
      language: 'bn',
    });
    const convId = conv._id.toHexString();

    expect(await conversations.findOwnedById(convId, otherId)).toBeNull();

    const m1 = await messages.appendMessage({
      conversationId: convId,
      userId: ownerId,
      role: 'user',
      content: 'Ajke amar kaj ki?',
      language: 'bn',
    });
    const m2 = await messages.appendMessage({
      conversationId: convId,
      userId: ownerId,
      role: 'assistant',
      content: 'Mock reply',
      language: 'bn',
      aiMeta: { provider: 'mock-local', model: 'adban-mock-v1', inputTokens: 5, outputTokens: 3 },
    });

    expect(m1.sequence).toBe(1);
    expect(m2.sequence).toBe(2);

    const ordered = await messages.listByConversation({
      conversationId: convId,
      userId: ownerId,
      limit: 50,
    });
    expect(ordered.map((m) => m.sequence)).toEqual([1, 2]);
    expect(
      await messages.listByConversation({ conversationId: convId, userId: otherId, limit: 50 }),
    ).toEqual([]);

    expect(await conversations.softDeleteOwned(convId, ownerId)).toBe(true);
    expect(await conversations.findOwnedById(convId, ownerId)).toBeNull();
  });
});
