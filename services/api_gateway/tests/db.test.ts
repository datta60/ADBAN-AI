import { MongoMemoryServer } from 'mongodb-memory-server';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { MongoAtlasAdapter } from '../src/db/mongoClient';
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

    expect(userIndexes.some((idx) => idx.name === 'idx_users_email_unique')).toBe(true);
    expect(sessionIndexes.some((idx) => idx.name === 'idx_sessions_tokenHash_unique')).toBe(true);
    expect(sessionIndexes.some((idx) => idx.name === 'idx_sessions_expiresAt_ttl')).toBe(true);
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
});
