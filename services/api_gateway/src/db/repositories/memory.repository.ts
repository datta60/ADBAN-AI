import { ObjectId, type Collection, type Db, type Filter } from 'mongodb';
import type { SupportedLanguage } from '../../core/constants';

export type MemoryCategory =
  | 'profile'
  | 'preference'
  | 'routine'
  | 'project'
  | 'fact';

export type MemoryStatus = 'active' | 'pending_consent' | 'superseded';

export type MemorySourceType = 'chat' | 'voice' | 'manual';

export interface MemoryDocument {
  _id: ObjectId;
  userId: ObjectId;
  category: MemoryCategory;
  content: string;
  normalizedKey: string;
  keywords: string[];
  language: SupportedLanguage;
  sourceType: MemorySourceType;
  sourceConversationId?: ObjectId;
  sourceMessageId?: ObjectId;
  confidence: number;
  status: MemoryStatus;
  isPinned: boolean;
  isSensitive: boolean;
  supersededById?: ObjectId;
  lastAccessedAt: Date | null;
  accessCount: number;
  expiresAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface PublicMemory {
  id: string;
  category: MemoryCategory;
  content: string;
  normalizedKey: string;
  keywords: string[];
  language: SupportedLanguage;
  sourceType: MemorySourceType;
  sourceConversationId?: string;
  sourceMessageId?: string;
  confidence: number;
  status: MemoryStatus;
  isPinned: boolean;
  isSensitive: boolean;
  supersededById?: string;
  lastAccessedAt: string | null;
  accessCount: number;
  expiresAt: string | null;
  createdAt: string;
  updatedAt: string;
}

export function toPublicMemory(doc: MemoryDocument): PublicMemory {
  return {
    id: doc._id.toHexString(),
    category: doc.category,
    content: doc.content,
    normalizedKey: doc.normalizedKey,
    keywords: doc.keywords,
    language: doc.language,
    sourceType: doc.sourceType,
    sourceConversationId: doc.sourceConversationId?.toHexString(),
    sourceMessageId: doc.sourceMessageId?.toHexString(),
    confidence: doc.confidence,
    status: doc.status,
    isPinned: doc.isPinned,
    isSensitive: doc.isSensitive,
    supersededById: doc.supersededById?.toHexString(),
    lastAccessedAt: doc.lastAccessedAt ? doc.lastAccessedAt.toISOString() : null,
    accessCount: doc.accessCount ?? 0,
    expiresAt: doc.expiresAt ? doc.expiresAt.toISOString() : null,
    createdAt: doc.createdAt.toISOString(),
    updatedAt: doc.updatedAt.toISOString(),
  };
}

function escapeRegExp(raw: string): string {
  return raw.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function assertValidObjectId(value: string, label: string): ObjectId {
  if (!ObjectId.isValid(value)) {
    throw new Error(`Invalid ${label}.`);
  }
  return new ObjectId(value);
}

export interface CreateMemoryInput {
  userId: string;
  category: MemoryCategory;
  content: string;
  normalizedKey: string;
  keywords?: string[];
  language: SupportedLanguage;
  sourceType: MemorySourceType;
  sourceConversationId?: string;
  sourceMessageId?: string;
  confidence?: number;
  status?: MemoryStatus;
  isPinned?: boolean;
  isSensitive?: boolean;
  expiresAt?: Date | null;
}

export interface UpdateMemoryPatch {
  content?: string;
  category?: MemoryCategory;
  normalizedKey?: string;
  keywords?: string[];
  status?: MemoryStatus;
  isPinned?: boolean;
  isSensitive?: boolean;
  confidence?: number;
  supersededById?: string;
  expiresAt?: Date | null;
}

export class MemoryRepository {
  private readonly collection: Collection<MemoryDocument>;

  constructor(db: Db) {
    this.collection = db.collection<MemoryDocument>('memories');
  }

  public async create(input: CreateMemoryInput): Promise<MemoryDocument> {
    const userObjectId = assertValidObjectId(input.userId, 'userId');
    const now = new Date();

    const doc: Omit<MemoryDocument, '_id'> = {
      userId: userObjectId,
      category: input.category,
      content: input.content.trim(),
      normalizedKey: input.normalizedKey.trim().toLowerCase(),
      keywords: (input.keywords ?? []).map((k) => k.trim().toLowerCase()).filter(Boolean),
      language: input.language,
      sourceType: input.sourceType,
      ...(input.sourceConversationId && ObjectId.isValid(input.sourceConversationId)
        ? { sourceConversationId: new ObjectId(input.sourceConversationId) }
        : {}),
      ...(input.sourceMessageId && ObjectId.isValid(input.sourceMessageId)
        ? { sourceMessageId: new ObjectId(input.sourceMessageId) }
        : {}),
      confidence: Math.min(1, Math.max(0, input.confidence ?? 0.9)),
      status: input.status ?? 'active',
      isPinned: input.isPinned ?? false,
      isSensitive: input.isSensitive ?? false,
      lastAccessedAt: null,
      accessCount: 0,
      expiresAt: input.expiresAt ?? null,
      createdAt: now,
      updatedAt: now,
    };

    const result = await this.collection.insertOne(doc as MemoryDocument);
    return {
      _id: result.insertedId,
      ...doc,
    };
  }

  public async findOwnedById(
    memoryId: string,
    userId: string,
  ): Promise<MemoryDocument | null> {
    if (!ObjectId.isValid(memoryId) || !ObjectId.isValid(userId)) {
      return null;
    }
    return this.collection.findOne({
      _id: new ObjectId(memoryId),
      userId: new ObjectId(userId),
    });
  }

  public async listForUser(input: {
    userId: string;
    status?: MemoryStatus;
    category?: MemoryCategory;
    query?: string;
    limit?: number;
    cursor?: Date;
    includeExpired?: boolean;
  }): Promise<{ items: MemoryDocument[]; nextCursor: string | null }> {
    if (!ObjectId.isValid(input.userId)) {
      return { items: [], nextCursor: null };
    }

    const limit = Math.min(Math.max(input.limit ?? 30, 1), 100);
    const filter: Filter<MemoryDocument> = {
      userId: new ObjectId(input.userId),
    };

    if (input.status) {
      filter.status = input.status;
    }
    if (input.category) {
      filter.category = input.category;
    }
    if (!input.includeExpired) {
      const now = new Date();
      filter.$or = [{ expiresAt: null }, { expiresAt: { $gt: now } }];
    }
    if (input.cursor) {
      filter.updatedAt = { $lt: input.cursor };
    }
    if (input.query && input.query.trim().length > 0) {
      const safeRegex = new RegExp(escapeRegExp(input.query.trim()), 'i');
      filter.$and = [
        {
          $or: [{ content: safeRegex }, { keywords: safeRegex }],
        },
      ];
    }

    const rows = await this.collection
      .find(filter)
      .sort({ isPinned: -1, updatedAt: -1 })
      .limit(limit + 1)
      .toArray();

    const hasMore = rows.length > limit;
    const items = hasMore ? rows.slice(0, limit) : rows;
    const lastItem = items[items.length - 1];
    const nextCursor =
      hasMore && lastItem ? lastItem.updatedAt.toISOString() : null;

    return { items, nextCursor };
  }

  public async findByNormalizedKey(input: {
    userId: string;
    normalizedKey: string;
    statuses?: MemoryStatus[];
  }): Promise<MemoryDocument[]> {
    if (!ObjectId.isValid(input.userId)) {
      return [];
    }

    const filter: Filter<MemoryDocument> = {
      userId: new ObjectId(input.userId),
      normalizedKey: input.normalizedKey.trim().toLowerCase(),
    };
    if (input.statuses && input.statuses.length > 0) {
      filter.status = { $in: input.statuses };
    }

    return this.collection.find(filter).sort({ updatedAt: -1 }).toArray();
  }

  public async updateOwned(
    memoryId: string,
    userId: string,
    patch: UpdateMemoryPatch,
  ): Promise<MemoryDocument | null> {
    if (!ObjectId.isValid(memoryId) || !ObjectId.isValid(userId)) {
      return null;
    }

    const updates: Partial<MemoryDocument> = {
      updatedAt: new Date(),
    };

    if (patch.content !== undefined) {
      updates.content = patch.content.trim();
    }
    if (patch.category !== undefined) {
      updates.category = patch.category;
    }
    if (patch.normalizedKey !== undefined) {
      updates.normalizedKey = patch.normalizedKey.trim().toLowerCase();
    }
    if (patch.keywords !== undefined) {
      updates.keywords = patch.keywords
        .map((k) => k.trim().toLowerCase())
        .filter(Boolean);
    }
    if (patch.status !== undefined) {
      updates.status = patch.status;
    }
    if (patch.isPinned !== undefined) {
      updates.isPinned = patch.isPinned;
    }
    if (patch.isSensitive !== undefined) {
      updates.isSensitive = patch.isSensitive;
    }
    if (patch.confidence !== undefined) {
      updates.confidence = Math.min(1, Math.max(0, patch.confidence));
    }
    if (patch.supersededById !== undefined && ObjectId.isValid(patch.supersededById)) {
      updates.supersededById = new ObjectId(patch.supersededById);
    }
    if (patch.expiresAt !== undefined) {
      updates.expiresAt = patch.expiresAt;
    }

    return this.collection.findOneAndUpdate(
      { _id: new ObjectId(memoryId), userId: new ObjectId(userId) },
      { $set: updates },
      { returnDocument: 'after' },
    );
  }

  public async setPinnedOwned(
    memoryId: string,
    userId: string,
    isPinned: boolean,
  ): Promise<MemoryDocument | null> {
    return this.updateOwned(memoryId, userId, { isPinned });
  }

  public async hardDeleteOwned(
    memoryId: string,
    userId: string,
  ): Promise<boolean> {
    if (!ObjectId.isValid(memoryId) || !ObjectId.isValid(userId)) {
      return false;
    }
    const result = await this.collection.deleteOne({
      _id: new ObjectId(memoryId),
      userId: new ObjectId(userId),
    });
    return result.deletedCount === 1;
  }

  public async hardDeleteAllForUser(
    userId: string,
    options?: { status?: MemoryStatus },
  ): Promise<number> {
    if (!ObjectId.isValid(userId)) {
      return 0;
    }
    const filter: Filter<MemoryDocument> = {
      userId: new ObjectId(userId),
    };
    if (options?.status) {
      filter.status = options.status;
    }
    const result = await this.collection.deleteMany(filter);
    return result.deletedCount;
  }

  /**
   * Records retrieval access for owned memories. Never modifies another user's
   * records and safely initializes missing accessCount on legacy documents.
   */
  public async recordAccessOwned(
    memoryIds: string[],
    userId: string,
  ): Promise<number> {
    if (!ObjectId.isValid(userId) || memoryIds.length === 0) {
      return 0;
    }

    const validIds = memoryIds
      .filter((id) => ObjectId.isValid(id))
      .map((id) => new ObjectId(id));
    if (validIds.length === 0) {
      return 0;
    }

    const result = await this.collection.updateMany(
      {
        _id: { $in: validIds },
        userId: new ObjectId(userId),
      },
      {
        $inc: { accessCount: 1 },
        $set: { lastAccessedAt: new Date() },
      },
    );
    return result.modifiedCount;
  }
}
