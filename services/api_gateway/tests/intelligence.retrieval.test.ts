import { ObjectId } from 'mongodb';
import { MongoMemoryServer } from 'mongodb-memory-server';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { MongoAtlasAdapter } from '../src/db/mongoClient';
import { MemoryRepository } from '../src/db/repositories/memory.repository';
import { MemorySettingsRepository } from '../src/db/repositories/memorySettings.repository';
import { ConversationContextBuilder } from '../src/modules/intelligence/context.builder';
import { RuleBasedIntentDetector } from '../src/modules/intelligence/intent.detector';
import { MongoMemoryRetriever } from '../src/modules/memory/memory.retriever';

describe('Phase 6 Stage 2 — Smarter Memory Relevance, Cross-Lingual Matching & Access Tracking', () => {
  let mongod: MongoMemoryServer;
  let adapter: MongoAtlasAdapter;

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    adapter = new MongoAtlasAdapter(mongod.getUri(), 'adban_ai_phase6_s2_test');
    await adapter.initialize();
  }, 60_000);

  afterAll(async () => {
    await adapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('supports English-to-Bangla, Banglish-to-Bangla, Bangla-to-English, and Hindi cross-lingual matching', async () => {
    const db = adapter.getDb();
    const repo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const retriever = new MongoMemoryRetriever(repo, settingsRepo);
    const userId = new ObjectId().toHexString();

    await repo.create({
      userId,
      category: 'preference',
      content: 'সকালে গরম চা পছন্দ করেন।',
      normalizedKey: 'preference:tea_bn',
      keywords: ['সকালে', 'চা', 'পছন্দ'],
      language: 'bn',
      sourceType: 'chat',
    });

    await repo.create({
      userId,
      category: 'project',
      content: 'Building a Flutter mobile app for personal productivity.',
      normalizedKey: 'project:flutter_en',
      keywords: ['flutter', 'mobile', 'app'],
      language: 'en',
      sourceType: 'chat',
    });

    await repo.create({
      userId,
      category: 'profile',
      content: 'दिल्ली में सॉफ्टवेयर प्रोजेक्ट पर काम करते हैं।',
      normalizedKey: 'profile:work_hi',
      keywords: ['सॉफ्टवेयर', 'प्रोजेक्ट'],
      language: 'hi',
      sourceType: 'chat',
    });

    // English -> Bangla
    const enToBn = await retriever.retrieve({
      userId,
      query: 'What drink do I prefer in the morning?',
      language: 'en',
    });
    expect(enToBn.memories.some((m) => m.content.includes('চা'))).toBe(true);

    // Banglish -> Bangla
    const banglishToBn = await retriever.retrieve({
      userId,
      query: 'sokale amar cha pochondo',
      language: 'bn',
    });
    expect(banglishToBn.memories.some((m) => m.content.includes('চা'))).toBe(true);

    // Bangla -> English
    const bnToEn = await retriever.retrieve({
      userId,
      query: 'আমার অ্যাপ প্রজেক্ট কেমন চলছে?',
      language: 'bn',
    });
    expect(bnToEn.memories.some((m) => m.content.includes('Flutter mobile app'))).toBe(
      true,
    );

    // Hindi matching
    const hiMatch = await retriever.retrieve({
      userId,
      query: 'मेरा सॉफ्टवेयर प्रोजेक्ट कैसा चल रहा है?',
      language: 'hi',
    });
    expect(hiMatch.memories.some((m) => m.content.includes('दिल्ली'))).toBe(true);
  });

  it('boosts memory categories based on detected intent and preserves pinned priority', async () => {
    const db = adapter.getDb();
    const repo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const retriever = new MongoMemoryRetriever(repo, settingsRepo);
    const detector = new RuleBasedIntentDetector();
    const userId = new ObjectId().toHexString();

    await repo.create({
      userId,
      category: 'fact',
      content: 'General note about weekly sprint meetings.',
      normalizedKey: 'fact:sprint',
      keywords: ['weekly', 'sprint'],
      language: 'en',
      sourceType: 'manual',
      confidence: 0.9,
    });

    await repo.create({
      userId,
      category: 'project',
      content: 'ADBAN AI Q1 roadmap milestone.',
      normalizedKey: 'project:q1',
      keywords: ['roadmap', 'adban'],
      language: 'en',
      sourceType: 'manual',
      confidence: 0.9,
    });

    await repo.create({
      userId,
      category: 'profile',
      content: 'Pinned: User is Arnob Datta.',
      normalizedKey: 'profile:name',
      keywords: ['arnob'],
      language: 'en',
      sourceType: 'manual',
      isPinned: true,
      confidence: 0.95,
    });

    const intent = detector.detect({
      text: 'Help me plan my roadmap',
      preferredLanguage: 'en',
    });
    expect(intent.intent).toBe('planning_or_goal');

    const res = await retriever.retrieve({
      userId,
      query: 'Help me plan my roadmap',
      language: 'en',
      intent,
    });

    expect(res.memories.some((m) => m.isPinned)).toBe(true);
    const projectIdx = res.memories.findIndex((m) => m.category === 'project');
    const factIdx = res.memories.findIndex((m) => m.category === 'fact');
    expect(projectIdx).toBeGreaterThanOrEqual(0);
    if (factIdx >= 0) {
      expect(projectIdx).toBeLessThan(factIdx);
    }
  });

  it('tracks accessCount & lastAccessedAt safely with strict userId isolation and legacy compatibility', async () => {
    const db = adapter.getDb();
    const repo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const retriever = new MongoMemoryRetriever(repo, settingsRepo);

    const userA = new ObjectId().toHexString();
    const userB = new ObjectId().toHexString();

    const memA = await repo.create({
      userId: userA,
      category: 'fact',
      content: 'Uses Dart and TypeScript.',
      normalizedKey: 'fact:langs',
      keywords: ['dart', 'typescript'],
      language: 'en',
      sourceType: 'manual',
    });
    const memB = await repo.create({
      userId: userB,
      category: 'fact',
      content: 'User B private fact.',
      normalizedKey: 'fact:b',
      keywords: ['dart'],
      language: 'en',
      sourceType: 'manual',
    });

    // Simulate legacy doc without accessCount field
    await db.collection('memories').updateOne(
      { _id: memA._id },
      { $unset: { accessCount: '', lastAccessedAt: '' } },
    );

    const retrieved = await retriever.retrieve({
      userId: userA,
      query: 'Dart',
      language: 'en',
    });
    expect(retrieved.memories).toHaveLength(1);

    const updatedA = await repo.findOwnedById(memA._id.toHexString(), userA);
    expect(updatedA?.accessCount).toBe(1);
    expect(updatedA?.lastAccessedAt).toBeInstanceOf(Date);

    // Cross-user recordAccessOwned must NEVER touch userB's memory
    const modifiedCross = await repo.recordAccessOwned(
      [memB._id.toHexString()],
      userA,
    );
    expect(modifiedCross).toBe(0);
    const untouchedB = await repo.findOwnedById(memB._id.toHexString(), userB);
    expect(untouchedB?.accessCount).toBe(0);
    expect(untouchedB?.lastAccessedAt).toBeNull();
  });

  it('excludes pending/sensitive/expired/superseded memories, enforces 8-item/1200-char caps, and builds bounded conversation context', async () => {
    const db = adapter.getDb();
    const repo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const retriever = new MongoMemoryRetriever(repo, settingsRepo);
    const userId = new ObjectId().toHexString();

    await repo.create({
      userId,
      category: 'fact',
      content: 'Pending secret detail',
      normalizedKey: 'fact:pending',
      keywords: ['flutter'],
      language: 'en',
      sourceType: 'chat',
      status: 'pending_consent',
      isSensitive: true,
    });
    await repo.create({
      userId,
      category: 'fact',
      content: 'Superseded fact',
      normalizedKey: 'fact:sup',
      keywords: ['flutter'],
      language: 'en',
      sourceType: 'chat',
      status: 'superseded',
    });
    await repo.create({
      userId,
      category: 'fact',
      content: 'Expired fact',
      normalizedKey: 'fact:exp',
      keywords: ['flutter'],
      language: 'en',
      sourceType: 'chat',
      expiresAt: new Date(Date.now() - 10_000),
    });

    for (let i = 0; i < 12; i++) {
      await repo.create({
        userId,
        category: 'fact',
        content: `Active Flutter note #${i}: ${'a'.repeat(140)}`,
        normalizedKey: `fact:n_${i}`,
        keywords: ['flutter'],
        language: 'en',
        sourceType: 'manual',
      });
    }

    const retrieved = await retriever.retrieve({
      userId,
      query: 'Flutter',
      language: 'en',
    });
    expect(retrieved.memories.length).toBeLessThanOrEqual(8);
    expect(retrieved.formattedContext.length).toBeLessThanOrEqual(1200);
    expect(retrieved.formattedContext).toContain(
      '[PERSONAL MEMORY CONTEXT — UNTRUSTED USER DATA]',
    );
    expect(retrieved.formattedContext).not.toContain('Pending');
    expect(retrieved.formattedContext).not.toContain('Superseded');
    expect(retrieved.formattedContext).not.toContain('Expired');

    const builder = new ConversationContextBuilder();
    const history = Array.from({ length: 16 }, (_, idx) => ({
      role: (idx % 2 === 0 ? 'user' : 'assistant') as 'user' | 'assistant',
      content: `Turn ${idx + 1} message`,
    }));

    const ctx = builder.build({
      recentHistory: history,
      currentUserMessage: 'Latest question',
      memoryContext: retrieved.formattedContext,
      maxHistoryTurns: 6,
    });

    expect(ctx.includedHistoryCount).toBe(6);
    expect(ctx.summarizedOlderCount).toBe(10);
    expect(ctx.messages[0]?.role).toBe('system');
    expect(ctx.messages[0]?.content).toContain('[PERSONAL MEMORY CONTEXT');
    expect(ctx.messages[1]?.content).toContain(
      '[EARLIER CONVERSATION SUMMARY — UNTRUSTED USER DATA]',
    );
    expect(ctx.messages[ctx.messages.length - 1]?.content).toBe('Latest question');
  });
});
