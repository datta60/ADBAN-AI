import { ObjectId } from 'mongodb';
import { MongoMemoryServer } from 'mongodb-memory-server';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { MongoAtlasAdapter } from '../src/db/mongoClient';
import {
  MemoryRepository,
  toPublicMemory,
} from '../src/db/repositories/memory.repository';
import {
  DEFAULT_MEMORY_SETTINGS,
  MemorySettingsRepository,
} from '../src/db/repositories/memorySettings.repository';

describe('Phase 5 Stage 1 — Memory & MemorySettings Repositories (In-Memory MongoDB)', () => {
  let mongod: MongoMemoryServer;
  let adapter: MongoAtlasAdapter;

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    adapter = new MongoAtlasAdapter(mongod.getUri(), 'adban_ai_phase5_s1_test');
    await adapter.initialize();
  }, 60_000);

  afterAll(async () => {
    await adapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('creates required indexes for memories and memory_settings', async () => {
    const db = adapter.getDb();
    const memoryIndexes = await db.collection('memories').indexes();
    const settingsIndexes = await db.collection('memory_settings').indexes();

    expect(memoryIndexes.some((i) => i.name === 'idx_memories_user_status')).toBe(true);
    expect(memoryIndexes.some((i) => i.name === 'idx_memories_user_normkey')).toBe(true);
    expect(memoryIndexes.some((i) => i.name === 'idx_memories_user_category')).toBe(true);
    expect(memoryIndexes.some((i) => i.name === 'idx_memories_expiresAt_ttl')).toBe(true);
    expect(
      settingsIndexes.some((i) => i.name === 'idx_memory_settings_user_unique'),
    ).toBe(true);
  });

  it('creates, retrieves, lists, and converts memories with strict user isolation', async () => {
    const repo = new MemoryRepository(adapter.getDb());
    const userA = new ObjectId().toHexString();
    const userB = new ObjectId().toHexString();

    const m1 = await repo.create({
      userId: userA,
      category: 'profile',
      content: 'Lives in Dhaka, Bangladesh.',
      normalizedKey: 'Profile:City',
      keywords: ['dhaka', 'bangladesh'],
      language: 'en',
      sourceType: 'chat',
      confidence: 0.95,
    });

    await repo.create({
      userId: userB,
      category: 'preference',
      content: 'Prefers green tea.',
      normalizedKey: 'preference:tea',
      keywords: ['tea'],
      language: 'bn',
      sourceType: 'voice',
    });

    const foundOwn = await repo.findOwnedById(m1._id.toHexString(), userA);
    expect(foundOwn?.content).toBe('Lives in Dhaka, Bangladesh.');
    expect(foundOwn?.normalizedKey).toBe('profile:city');

    const pub = toPublicMemory(foundOwn!);
    expect(pub.id).toBe(m1._id.toHexString());
    expect(pub.normalizedKey).toBe('profile:city');

    // Cross-user ID lookup must return null
    const crossUser = await repo.findOwnedById(m1._id.toHexString(), userB);
    expect(crossUser).toBeNull();

    const listA = await repo.listForUser({ userId: userA });
    const listB = await repo.listForUser({ userId: userB });
    expect(listA.items).toHaveLength(1);
    expect(listB.items).toHaveLength(1);
    expect(listA.items[0].content).toBe('Lives in Dhaka, Bangladesh.');
    expect(listB.items[0].content).toBe('Prefers green tea.');
  });

  it('supports update, pin/unpin, normalizedKey lookup, and blocks cross-user mutations', async () => {
    const repo = new MemoryRepository(adapter.getDb());
    const userA = new ObjectId().toHexString();
    const userB = new ObjectId().toHexString();

    const mem = await repo.create({
      userId: userA,
      category: 'routine',
      content: 'Morning standup at 10 AM',
      normalizedKey: 'routine:standup',
      keywords: ['standup', '10am'],
      language: 'en',
      sourceType: 'manual',
    });

    const crossUpdate = await repo.updateOwned(mem._id.toHexString(), userB, {
      content: 'Tampered',
    });
    expect(crossUpdate).toBeNull();

    const pinned = await repo.setPinnedOwned(mem._id.toHexString(), userA, true);
    expect(pinned?.isPinned).toBe(true);

    const updated = await repo.updateOwned(mem._id.toHexString(), userA, {
      content: 'Morning standup at 10:30 AM',
      isPinned: false,
    });
    expect(updated?.content).toBe('Morning standup at 10:30 AM');
    expect(updated?.isPinned).toBe(false);

    const byKeyA = await repo.findByNormalizedKey({
      userId: userA,
      normalizedKey: 'routine:standup',
    });
    const byKeyB = await repo.findByNormalizedKey({
      userId: userB,
      normalizedKey: 'routine:standup',
    });
    expect(byKeyA).toHaveLength(1);
    expect(byKeyB).toHaveLength(0);
  });

  it('physically hard-deletes individual memories and enforces delete-all user isolation', async () => {
    const db = adapter.getDb();
    const repo = new MemoryRepository(db);
    const userA = new ObjectId().toHexString();
    const userB = new ObjectId().toHexString();

    const a1 = await repo.create({
      userId: userA,
      category: 'fact',
      content: 'Uses Flutter for mobile apps',
      normalizedKey: 'fact:framework',
      language: 'en',
      sourceType: 'chat',
    });
    await repo.create({
      userId: userA,
      category: 'project',
      content: 'Building ADBAN AI',
      normalizedKey: 'project:adban',
      language: 'en',
      sourceType: 'chat',
    });
    const b1 = await repo.create({
      userId: userB,
      category: 'fact',
      content: 'User B private memory',
      normalizedKey: 'fact:b',
      language: 'hi',
      sourceType: 'chat',
    });

    // Cross-user hard delete must fail
    const crossDelete = await repo.hardDeleteOwned(a1._id.toHexString(), userB);
    expect(crossDelete).toBe(false);

    // Owner hard delete physically removes document
    const ownDelete = await repo.hardDeleteOwned(a1._id.toHexString(), userA);
    expect(ownDelete).toBe(true);
    const rawDoc = await db.collection('memories').findOne({ _id: a1._id });
    expect(rawDoc).toBeNull();

    // Delete-all for userA leaves userB untouched
    const deletedCount = await repo.hardDeleteAllForUser(userA);
    expect(deletedCount).toBe(1);
    expect((await repo.listForUser({ userId: userA })).items).toHaveLength(0);
    expect((await repo.listForUser({ userId: userB })).items).toHaveLength(1);
    expect((await repo.findOwnedById(b1._id.toHexString(), userB))?.content).toBe(
      'User B private memory',
    );
  });

  it('returns safe defaults and updates per-user memory settings', async () => {
    const settingsRepo = new MemorySettingsRepository(adapter.getDb());
    const userA = new ObjectId().toHexString();
    const userB = new ObjectId().toHexString();

    const defaults = await settingsRepo.getForUser(userA);
    expect(defaults).toEqual(DEFAULT_MEMORY_SETTINGS);
    expect(defaults.memoryEnabled).toBe(true);
    expect(defaults.autoExtractEnabled).toBe(true);
    expect(defaults.askBeforeSavingSensitive).toBe(true);

    const updated = await settingsRepo.updateForUser(userA, {
      autoExtractEnabled: false,
      retentionDays: 90,
    });
    expect(updated.memoryEnabled).toBe(true);
    expect(updated.autoExtractEnabled).toBe(false);
    expect(updated.askBeforeSavingSensitive).toBe(true);
    expect(updated.retentionDays).toBe(90);
    expect(updated.updatedAt).not.toBeNull();

    // User B still receives safe defaults
    const userBSettings = await settingsRepo.getForUser(userB);
    expect(userBSettings).toEqual(DEFAULT_MEMORY_SETTINGS);
  });

  it('handles invalid IDs and disconnected database errors safely', async () => {
    const repo = new MemoryRepository(adapter.getDb());
    const settingsRepo = new MemorySettingsRepository(adapter.getDb());

    await expect(
      repo.create({
        userId: 'not-an-objectid',
        category: 'fact',
        content: 'Invalid',
        normalizedKey: 'fact:invalid',
        language: 'en',
        sourceType: 'manual',
      }),
    ).rejects.toThrow(/Invalid userId/i);

    expect(await repo.findOwnedById('bad-id', new ObjectId().toHexString())).toBeNull();
    expect(await repo.hardDeleteOwned('bad-id', new ObjectId().toHexString())).toBe(false);
    await expect(settingsRepo.getForUser('bad-id')).rejects.toThrow(/Invalid userId/i);

    const disconnected = new MongoAtlasAdapter(undefined, 'adban_ai_disconnected');
    expect(() => disconnected.getDb()).toThrow(/not connected/i);
  });
});
