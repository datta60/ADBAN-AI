import { ObjectId } from 'mongodb';
import { MongoMemoryServer } from 'mongodb-memory-server';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { MongoAtlasAdapter } from '../src/db/mongoClient';
import { MemoryRepository } from '../src/db/repositories/memory.repository';
import { MemorySettingsRepository } from '../src/db/repositories/memorySettings.repository';
import {
  MemoryIngestionService,
  RuleBasedMemoryExtractor,
} from '../src/modules/memory/memory.extractor';
import {
  containsSecretOrCredential,
  isSensitivePersonalInfo,
} from '../src/modules/memory/memory.privacy';
import { MongoMemoryRetriever } from '../src/modules/memory/memory.retriever';

describe('Phase 5 Stage 2 — Memory Extraction, Secret Redaction & Retrieval Engine', () => {
  let mongod: MongoMemoryServer;
  let adapter: MongoAtlasAdapter;

  beforeAll(async () => {
    mongod = await MongoMemoryServer.create();
    adapter = new MongoAtlasAdapter(mongod.getUri(), 'adban_ai_phase5_s2_test');
    await adapter.initialize();
  }, 60_000);

  afterAll(async () => {
    await adapter.close();
    if (mongod) {
      await mongod.stop();
    }
  });

  it('extracts long-term memories in English, Bangla, Banglish, and Hindi while ignoring questions', () => {
    const extractor = new RuleBasedMemoryExtractor();

    const en = extractor.extractCandidates({
      text: 'My name is Arnob Datta. I live in Dhaka. I am building ADBAN AI.',
      language: 'en',
    });
    expect(en.map((c) => c.category)).toEqual(
      expect.arrayContaining(['profile', 'project']),
    );
    expect(en.some((c) => c.content.includes('Arnob Datta'))).toBe(true);
    expect(en.some((c) => c.content.includes('ADBAN AI'))).toBe(true);

    const bn = extractor.extractCandidates({
      text: 'আমার নাম অর্ণব। আমি চা পছন্দ করি।',
      language: 'bn',
    });
    expect(bn.length).toBeGreaterThanOrEqual(2);
    expect(bn.some((c) => c.category === 'profile')).toBe(true);
    expect(bn.some((c) => c.category === 'preference')).toBe(true);

    const banglish = extractor.extractCandidates({
      text: 'amar naam Arnob. ami dark mode pochondo kori.',
      language: 'bn',
    });
    expect(banglish.some((c) => c.content.includes('Arnob'))).toBe(true);
    expect(banglish.some((c) => c.content.includes('dark mode'))).toBe(true);

    const hi = extractor.extractCandidates({
      text: 'मेरा नाम अर्णब है। मुझे कॉफी पसंद है।',
      language: 'hi',
    });
    expect(hi.some((c) => c.category === 'profile')).toBe(true);
    expect(hi.some((c) => c.category === 'preference')).toBe(true);

    // Questions and temporary chatter must be ignored
    expect(
      extractor.extractCandidates({
        text: 'What is my name?',
        language: 'en',
      }),
    ).toEqual([]);
    expect(
      extractor.extractCandidates({
        text: 'Maybe I am working on something today.',
        language: 'en',
      }),
    ).toEqual([]);
  });

  it('detects and blocks passwords, API keys, JWTs, OTPs, and private keys', async () => {
    const db = adapter.getDb();
    const memoryRepo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const ingestion = new MemoryIngestionService(memoryRepo, settingsRepo);
    const userId = new ObjectId().toHexString();

    const secretInputs = [
      'Remember that my password is SuperSecretPassword123!',
      'My OpenAI api key is sk-proj-abcdefghijklmnopqrstuvwxyz1234',
      'My access token is eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.signature123',
      'Remember my OTP is 482910',
      '-----BEGIN PRIVATE KEY----- MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSk',
    ];

    for (const secret of secretInputs) {
      expect(containsSecretOrCredential(secret)).toBe(true);
      const outcome = await ingestion.ingestFromTurn({
        userId,
        text: secret,
        language: 'en',
        sourceType: 'chat',
      });
      expect(outcome.skippedReason).toBe('secret_blocked');
      expect(outcome.saved).toHaveLength(0);
      expect(outcome.pendingConsent).toHaveLength(0);
    }

    const stored = await memoryRepo.listForUser({ userId });
    expect(stored.items).toHaveLength(0);
  });

  it('routes sensitive personal info to pending_consent and excludes it from AI retrieval', async () => {
    const db = adapter.getDb();
    const memoryRepo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const ingestion = new MemoryIngestionService(memoryRepo, settingsRepo);
    const retriever = new MongoMemoryRetriever(memoryRepo, settingsRepo);
    const userId = new ObjectId().toHexString();

    const piiText = 'Remember that my passport number is AB1234567';
    expect(isSensitivePersonalInfo(piiText)).toBe(true);

    const outcome = await ingestion.ingestFromTurn({
      userId,
      text: piiText,
      language: 'en',
      sourceType: 'chat',
    });

    expect(outcome.saved).toHaveLength(0);
    expect(outcome.pendingConsent).toHaveLength(1);
    expect(outcome.pendingConsent[0]?.isSensitive).toBe(true);
    expect(outcome.pendingConsent[0]?.status).toBe('pending_consent');

    // Sensitive / pending_consent memory must NEVER be retrieved for AI context
    const retrieved = await retriever.retrieve({
      userId,
      query: 'passport number',
      language: 'en',
    });
    expect(retrieved.memories).toHaveLength(0);
    expect(retrieved.formattedContext).toBe('');
  });

  it('prevents duplicates, supersedes unpinned conflicts, and protects pinned memories', async () => {
    const db = adapter.getDb();
    const memoryRepo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const ingestion = new MemoryIngestionService(memoryRepo, settingsRepo);
    const userId = new ObjectId().toHexString();

    // Create initial city memory
    const first = await ingestion.ingestFromTurn({
      userId,
      text: 'I live in Dhaka.',
      language: 'en',
      sourceType: 'chat',
    });
    expect(first.saved).toHaveLength(1);

    // Duplicate must NOT create a second document
    const dup = await ingestion.ingestFromTurn({
      userId,
      text: 'I live in Dhaka.',
      language: 'en',
      sourceType: 'chat',
    });
    expect(dup.saved).toHaveLength(0);
    expect((await memoryRepo.listForUser({ userId, status: 'active' })).items).toHaveLength(1);

    // Unpinned conflict supersedes old memory
    const moved = await ingestion.ingestFromTurn({
      userId,
      text: 'I live in Chattogram.',
      language: 'en',
      sourceType: 'chat',
    });
    expect(moved.saved).toHaveLength(1);
    expect(moved.supersededIds).toHaveLength(1);
    const activeAfterMove = await memoryRepo.listForUser({ userId, status: 'active' });
    expect(activeAfterMove.items).toHaveLength(1);
    expect(activeAfterMove.items[0]?.content).toContain('Chattogram');

    // Pin it, then introduce a conflicting value -> pinned memory stays untouched, new goes to pending_consent
    await memoryRepo.setPinnedOwned(
      activeAfterMove.items[0]!._id.toHexString(),
      userId,
      true,
    );
    const pinnedConflict = await ingestion.ingestFromTurn({
      userId,
      text: 'I live in Sylhet.',
      language: 'en',
      sourceType: 'chat',
    });
    expect(pinnedConflict.saved).toHaveLength(0);
    expect(pinnedConflict.pendingConsent).toHaveLength(1);

    const stillPinned = await memoryRepo.listForUser({ userId, status: 'active' });
    expect(stillPinned.items).toHaveLength(1);
    expect(stillPinned.items[0]?.content).toContain('Chattogram');
    expect(stillPinned.items[0]?.isPinned).toBe(true);
  });

  it('excludes expired memories and enforces 8-item and 1,200-char retrieval limits with relevance ranking', async () => {
    const db = adapter.getDb();
    const memoryRepo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const retriever = new MongoMemoryRetriever(memoryRepo, settingsRepo);
    const userId = new ObjectId().toHexString();

    // Expired memory must be excluded
    await memoryRepo.create({
      userId,
      category: 'fact',
      content: 'Expired Flutter fact that should never appear',
      normalizedKey: 'fact:expired',
      keywords: ['flutter'],
      language: 'en',
      sourceType: 'manual',
      expiresAt: new Date(Date.now() - 60_000),
    });

    // High-relevance active memory
    await memoryRepo.create({
      userId,
      category: 'project',
      content: 'Building ADBAN AI with Flutter and Node.js',
      normalizedKey: 'project:adban_flutter',
      keywords: ['adban', 'flutter', 'nodejs'],
      language: 'en',
      sourceType: 'chat',
      confidence: 0.98,
    });

    // Insert 12 long active memories with matching keyword to test 8-item & 1200-char caps
    for (let i = 0; i < 12; i++) {
      await memoryRepo.create({
        userId,
        category: 'fact',
        content: `Flutter architecture detail #${i}: ${'x'.repeat(160)}`,
        normalizedKey: `fact:cap_${i}`,
        keywords: ['flutter'],
        language: 'en',
        sourceType: 'manual',
        confidence: 0.7,
      });
    }

    const result = await retriever.retrieve({
      userId,
      query: 'How is my Flutter project ADBAN AI going?',
      language: 'en',
    });

    expect(result.memories.length).toBeLessThanOrEqual(8);
    expect(result.formattedContext.length).toBeLessThanOrEqual(1200);
    expect(result.memories.some((m) => m.content.includes('Expired'))).toBe(false);
    expect(result.memories[0]?.content).toContain('Building ADBAN AI');
  });

  it('respects disabled memory and autoExtractEnabled settings and isolates users', async () => {
    const db = adapter.getDb();
    const memoryRepo = new MemoryRepository(db);
    const settingsRepo = new MemorySettingsRepository(db);
    const ingestion = new MemoryIngestionService(memoryRepo, settingsRepo);
    const retriever = new MongoMemoryRetriever(memoryRepo, settingsRepo);

    const userA = new ObjectId().toHexString();
    const userB = new ObjectId().toHexString();

    await memoryRepo.create({
      userId: userA,
      category: 'profile',
      content: 'User A lives in Rajshahi.',
      normalizedKey: 'profile:location',
      keywords: ['rajshahi'],
      language: 'en',
      sourceType: 'manual',
      isPinned: true,
    });

    // Cross-user isolation: userB cannot retrieve userA's memories
    const userBRetrieval = await retriever.retrieve({
      userId: userB,
      query: 'Rajshahi',
      language: 'en',
    });
    expect(userBRetrieval.memories).toHaveLength(0);

    // Disable autoExtractEnabled for userA -> no new auto-save
    await settingsRepo.updateForUser(userA, { autoExtractEnabled: false });
    const noAuto = await ingestion.ingestFromTurn({
      userId: userA,
      text: 'I prefer espresso.',
      language: 'en',
      sourceType: 'chat',
    });
    expect(noAuto.skippedReason).toBe('auto_extract_disabled');
    expect(noAuto.saved).toHaveLength(0);

    // Disable memoryEnabled completely -> neither retrieval nor extraction runs
    await settingsRepo.updateForUser(userA, { memoryEnabled: false });
    const disabledIngest = await ingestion.ingestFromTurn({
      userId: userA,
      text: 'I prefer tea.',
      language: 'en',
      sourceType: 'chat',
    });
    expect(disabledIngest.skippedReason).toBe('memory_disabled');

    const disabledRetrieve = await retriever.retrieve({
      userId: userA,
      query: 'Rajshahi',
      language: 'en',
    });
    expect(disabledRetrieve.memories).toHaveLength(0);
    expect(disabledRetrieve.formattedContext).toBe('');
  });
});
