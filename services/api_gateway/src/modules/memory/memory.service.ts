import type { SupportedLanguage } from '../../core/constants';
import {
  BadRequestError,
  NotFoundError,
  ServiceUnavailableError,
} from '../../core/errors';
import type { MongoAtlasAdapter } from '../../db/mongoClient';
import {
  MemoryRepository,
  toPublicMemory,
  type MemoryCategory,
  type MemoryStatus,
  type PublicMemory,
} from '../../db/repositories/memory.repository';
import {
  MemorySettingsRepository,
  type PublicMemorySettings,
  type UpdateMemorySettingsPatch,
} from '../../db/repositories/memorySettings.repository';
import {
  containsSecretOrCredential,
  isSensitivePersonalInfo,
  tokenizeMultilingual,
} from './memory.privacy';

function buildManualNormalizedKey(
  category: MemoryCategory,
  content: string,
): string {
  const tokens = tokenizeMultilingual(content).slice(0, 3);
  return tokens.length > 0 ? `${category}:${tokens.join('_')}` : `${category}:manual`;
}

export class MemoryService {
  constructor(private readonly dbAdapter: MongoAtlasAdapter) {}

  private getRepos() {
    if (!this.dbAdapter.isConnected()) {
      throw new ServiceUnavailableError();
    }
    const db = this.dbAdapter.getDb();
    return {
      memories: new MemoryRepository(db),
      settings: new MemorySettingsRepository(db),
    };
  }

  public async listMemories(input: {
    userId: string;
    status?: Extract<MemoryStatus, 'active' | 'pending_consent'>;
    category?: MemoryCategory;
    query?: string;
    limit: number;
    cursor?: Date;
  }): Promise<{
    memories: PublicMemory[];
    counts: { active: number; pending: number };
    nextCursor: string | null;
  }> {
    const { memories } = this.getRepos();
    const targetStatus = input.status ?? 'active';

    const [listed, activeAll, pendingAll] = await Promise.all([
      memories.listForUser({
        userId: input.userId,
        status: targetStatus,
        category: input.category,
        query: input.query,
        limit: input.limit,
        cursor: input.cursor,
      }),
      memories.listForUser({
        userId: input.userId,
        status: 'active',
        limit: 100,
      }),
      memories.listForUser({
        userId: input.userId,
        status: 'pending_consent',
        limit: 100,
      }),
    ]);

    return {
      memories: listed.items.map(toPublicMemory),
      counts: {
        active: activeAll.items.length,
        pending: pendingAll.items.length,
      },
      nextCursor: listed.nextCursor,
    };
  }

  public async getMemoryById(input: {
    userId: string;
    memoryId: string;
  }): Promise<PublicMemory> {
    const { memories } = this.getRepos();
    const doc = await memories.findOwnedById(input.memoryId, input.userId);
    if (!doc) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
    return toPublicMemory(doc);
  }

  public async createManualMemory(input: {
    userId: string;
    category: MemoryCategory;
    content: string;
    language: SupportedLanguage;
    isPinned?: boolean;
  }): Promise<PublicMemory> {
    const trimmed = input.content.trim();
    if (containsSecretOrCredential(trimmed)) {
      throw new BadRequestError(
        'MEMORY_SECRET_BLOCKED',
        'Passwords, API keys, tokens, and authentication secrets cannot be stored in memory.',
      );
    }

    const { memories, settings } = this.getRepos();
    const userSettings = await settings.getForUser(input.userId);
    const sensitive = isSensitivePersonalInfo(trimmed);

    const expiresAt =
      userSettings.retentionDays !== null && userSettings.retentionDays > 0
        ? new Date(Date.now() + userSettings.retentionDays * 86_400_000)
        : null;

    const created = await memories.create({
      userId: input.userId,
      category: input.category,
      content: trimmed,
      normalizedKey: buildManualNormalizedKey(input.category, trimmed),
      keywords: tokenizeMultilingual(trimmed, input.language),
      language: input.language,
      sourceType: 'manual',
      confidence: 1.0,
      // Sensitive info must ALWAYS enter pending_consent until explicitly approved.
      status: sensitive ? 'pending_consent' : 'active',
      isPinned: sensitive ? false : (input.isPinned ?? false),
      isSensitive: sensitive,
      expiresAt,
    });

    return toPublicMemory(created);
  }

  public async updateMemory(input: {
    userId: string;
    memoryId: string;
    content?: string;
    category?: MemoryCategory;
    isPinned?: boolean;
  }): Promise<PublicMemory> {
    const { memories } = this.getRepos();
    const existing = await memories.findOwnedById(input.memoryId, input.userId);
    if (!existing) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }

    if (input.content !== undefined && containsSecretOrCredential(input.content)) {
      throw new BadRequestError(
        'MEMORY_SECRET_BLOCKED',
        'Passwords, API keys, tokens, and authentication secrets cannot be stored in memory.',
      );
    }

    const nextContent = input.content?.trim();
    const nextCategory = input.category ?? existing.category;
    const newlySensitive =
      nextContent !== undefined ? isSensitivePersonalInfo(nextContent) : existing.isSensitive;

    const updated = await memories.updateOwned(input.memoryId, input.userId, {
      ...(nextContent !== undefined
        ? {
            content: nextContent,
            normalizedKey: buildManualNormalizedKey(nextCategory, nextContent),
            keywords: tokenizeMultilingual(nextContent, existing.language),
            isSensitive: existing.isSensitive || newlySensitive,
          }
        : {}),
      ...(input.category !== undefined ? { category: input.category } : {}),
      ...(input.isPinned !== undefined ? { isPinned: input.isPinned } : {}),
    });

    if (!updated) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
    return toPublicMemory(updated);
  }

  public async setPinned(input: {
    userId: string;
    memoryId: string;
    isPinned: boolean;
  }): Promise<PublicMemory> {
    const { memories } = this.getRepos();
    const updated = await memories.setPinnedOwned(
      input.memoryId,
      input.userId,
      input.isPinned,
    );
    if (!updated) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
    return toPublicMemory(updated);
  }

  public async approvePendingMemory(input: {
    userId: string;
    memoryId: string;
  }): Promise<PublicMemory> {
    const { memories } = this.getRepos();
    const existing = await memories.findOwnedById(input.memoryId, input.userId);
    if (!existing) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
    if (existing.status !== 'pending_consent') {
      throw new BadRequestError(
        'MEMORY_NOT_PENDING',
        'Only pending-consent memories can be approved.',
      );
    }

    const updated = await memories.updateOwned(input.memoryId, input.userId, {
      status: 'active',
    });
    if (!updated) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
    return toPublicMemory(updated);
  }

  public async dismissPendingMemory(input: {
    userId: string;
    memoryId: string;
  }): Promise<void> {
    const { memories } = this.getRepos();
    const existing = await memories.findOwnedById(input.memoryId, input.userId);
    if (!existing) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
    if (existing.status !== 'pending_consent') {
      throw new BadRequestError(
        'MEMORY_NOT_PENDING',
        'Only pending-consent memories can be dismissed.',
      );
    }
    const deleted = await memories.hardDeleteOwned(input.memoryId, input.userId);
    if (!deleted) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
  }

  public async deleteMemory(input: {
    userId: string;
    memoryId: string;
  }): Promise<void> {
    const { memories } = this.getRepos();
    const deleted = await memories.hardDeleteOwned(input.memoryId, input.userId);
    if (!deleted) {
      throw new NotFoundError('MEMORY_NOT_FOUND', 'Memory not found.');
    }
  }

  public async clearMemories(input: {
    userId: string;
    scope: 'all' | 'pending';
  }): Promise<{ deletedCount: number }> {
    const { memories } = this.getRepos();
    const deletedCount = await memories.hardDeleteAllForUser(
      input.userId,
      input.scope === 'pending' ? { status: 'pending_consent' } : undefined,
    );
    return { deletedCount };
  }

  public async getSettings(userId: string): Promise<PublicMemorySettings> {
    const { settings } = this.getRepos();
    return settings.getForUser(userId);
  }

  public async updateSettings(
    userId: string,
    patch: UpdateMemorySettingsPatch,
  ): Promise<PublicMemorySettings> {
    const { settings } = this.getRepos();
    return settings.updateForUser(userId, patch);
  }
}
