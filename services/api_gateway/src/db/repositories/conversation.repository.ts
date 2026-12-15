import { ObjectId, type Collection, type Db, type Filter } from 'mongodb';
import type { SupportedLanguage } from '../../core/constants';

export interface ConversationDocument {
  _id: ObjectId;
  userId: ObjectId;
  title: string;
  language: SupportedLanguage;
  lastMessagePreview: string;
  messageCount: number;
  isPinned: boolean;
  isDeleted: boolean;
  deletedAt: Date | null;
  lastMessageAt: Date;
  createdAt: Date;
  updatedAt: Date;
}

export interface PublicConversation {
  id: string;
  title: string;
  language: SupportedLanguage;
  lastMessagePreview: string;
  messageCount: number;
  isPinned: boolean;
  lastMessageAt: string;
  createdAt: string;
  updatedAt: string;
}

export function toPublicConversation(doc: ConversationDocument): PublicConversation {
  return {
    id: doc._id.toHexString(),
    title: doc.title,
    language: doc.language,
    lastMessagePreview: doc.lastMessagePreview,
    messageCount: doc.messageCount,
    isPinned: doc.isPinned,
    lastMessageAt: doc.lastMessageAt.toISOString(),
    createdAt: doc.createdAt.toISOString(),
    updatedAt: doc.updatedAt.toISOString(),
  };
}

function escapeRegExp(raw: string): string {
  return raw.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

export class ConversationRepository {
  private readonly collection: Collection<ConversationDocument>;

  constructor(db: Db) {
    this.collection = db.collection<ConversationDocument>('conversations');
  }

  public async create(input: {
    userId: string;
    title: string;
    language: SupportedLanguage;
  }): Promise<ConversationDocument> {
    const now = new Date();
    const doc: Omit<ConversationDocument, '_id'> = {
      userId: new ObjectId(input.userId),
      title: input.title.trim(),
      language: input.language,
      lastMessagePreview: '',
      messageCount: 0,
      isPinned: false,
      isDeleted: false,
      deletedAt: null,
      lastMessageAt: now,
      createdAt: now,
      updatedAt: now,
    };

    const result = await this.collection.insertOne(doc as ConversationDocument);
    return {
      _id: result.insertedId,
      ...doc,
    };
  }

  public async findOwnedById(
    conversationId: string,
    userId: string,
  ): Promise<ConversationDocument | null> {
    if (!ObjectId.isValid(conversationId) || !ObjectId.isValid(userId)) {
      return null;
    }
    return this.collection.findOne({
      _id: new ObjectId(conversationId),
      userId: new ObjectId(userId),
      isDeleted: false,
    });
  }

  public async listForUser(input: {
    userId: string;
    limit: number;
    cursor?: Date;
    pinnedOnly?: boolean;
    query?: string;
  }): Promise<{ items: ConversationDocument[]; nextCursor: string | null }> {
    if (!ObjectId.isValid(input.userId)) {
      return { items: [], nextCursor: null };
    }

    const filter: Filter<ConversationDocument> = {
      userId: new ObjectId(input.userId),
      isDeleted: false,
    };
    if (input.pinnedOnly) {
      filter.isPinned = true;
    }
    if (input.cursor) {
      filter.lastMessageAt = { $lt: input.cursor };
    }
    if (input.query && input.query.trim().length > 0) {
      const regex = new RegExp(escapeRegExp(input.query.trim()), 'i');
      filter.$or = [{ title: regex }, { lastMessagePreview: regex }];
    }

    const rows = await this.collection
      .find(filter)
      .sort({ isPinned: -1, lastMessageAt: -1, _id: -1 })
      .limit(input.limit + 1)
      .toArray();

    const hasMore = rows.length > input.limit;
    const items = hasMore ? rows.slice(0, input.limit) : rows;
    const last = items[items.length - 1];

    return {
      items,
      nextCursor: hasMore && last ? last.lastMessageAt.toISOString() : null,
    };
  }

  public async updateOwned(
    conversationId: string,
    userId: string,
    updates: { title?: string; isPinned?: boolean },
  ): Promise<ConversationDocument | null> {
    if (!ObjectId.isValid(conversationId) || !ObjectId.isValid(userId)) {
      return null;
    }

    const setFields: Record<string, unknown> = {
      updatedAt: new Date(),
    };
    if (updates.title !== undefined) {
      setFields.title = updates.title.trim();
    }
    if (updates.isPinned !== undefined) {
      setFields.isPinned = updates.isPinned;
    }

    return this.collection.findOneAndUpdate(
      {
        _id: new ObjectId(conversationId),
        userId: new ObjectId(userId),
        isDeleted: false,
      },
      { $set: setFields },
      { returnDocument: 'after' },
    );
  }

  public async recordExchange(
    conversationId: string,
    userId: string,
    previewText: string,
    addedMessages: number,
  ): Promise<ConversationDocument | null> {
    if (!ObjectId.isValid(conversationId) || !ObjectId.isValid(userId)) {
      return null;
    }
    const now = new Date();
    const trimmed = previewText.trim();
    const preview =
      trimmed.length > 160 ? `${trimmed.slice(0, 157)}...` : trimmed;

    return this.collection.findOneAndUpdate(
      {
        _id: new ObjectId(conversationId),
        userId: new ObjectId(userId),
        isDeleted: false,
      },
      {
        $set: {
          lastMessagePreview: preview,
          lastMessageAt: now,
          updatedAt: now,
        },
        $inc: { messageCount: addedMessages },
      },
      { returnDocument: 'after' },
    );
  }

  public async softDeleteOwned(
    conversationId: string,
    userId: string,
  ): Promise<boolean> {
    if (!ObjectId.isValid(conversationId) || !ObjectId.isValid(userId)) {
      return false;
    }
    const now = new Date();
    const result = await this.collection.updateOne(
      {
        _id: new ObjectId(conversationId),
        userId: new ObjectId(userId),
        isDeleted: false,
      },
      {
        $set: {
          isDeleted: true,
          deletedAt: now,
          updatedAt: now,
        },
      },
    );
    return result.modifiedCount === 1;
  }
}
