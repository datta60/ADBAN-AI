import { ObjectId, type Collection, type Db } from 'mongodb';
import type { SupportedLanguage } from '../../core/constants';

export type MessageInputMode = 'text' | 'voice';

export interface MessageAIMeta {
  provider: string;
  model: string;
  inputTokens: number;
  outputTokens: number;
}

export interface MessageDocument {
  _id: ObjectId;
  conversationId: ObjectId;
  userId: ObjectId;
  sequence: number;
  role: 'user' | 'assistant';
  content: string;
  language: SupportedLanguage;
  inputMode?: MessageInputMode;
  aiMeta: MessageAIMeta | null;
  isDeleted: boolean;
  createdAt: Date;
}

export interface PublicMessage {
  id: string;
  conversationId: string;
  sequence: number;
  role: 'user' | 'assistant';
  content: string;
  language: SupportedLanguage;
  inputMode: MessageInputMode;
  aiMeta: MessageAIMeta | null;
  createdAt: string;
}

export function toPublicMessage(doc: MessageDocument): PublicMessage {
  return {
    id: doc._id.toHexString(),
    conversationId: doc.conversationId.toHexString(),
    sequence: doc.sequence,
    role: doc.role,
    content: doc.content,
    language: doc.language,
    inputMode: doc.inputMode ?? 'text',
    aiMeta: doc.aiMeta,
    createdAt: doc.createdAt.toISOString(),
  };
}

export class MessageRepository {
  private readonly collection: Collection<MessageDocument>;

  constructor(db: Db) {
    this.collection = db.collection<MessageDocument>('messages');
  }

  public async getNextSequence(conversationId: string): Promise<number> {
    if (!ObjectId.isValid(conversationId)) {
      return 1;
    }
    const latest = await this.collection
      .find({ conversationId: new ObjectId(conversationId) })
      .sort({ sequence: -1 })
      .limit(1)
      .toArray();
    const top = latest[0];
    return top ? top.sequence + 1 : 1;
  }

  public async appendMessage(input: {
    conversationId: string;
    userId: string;
    role: 'user' | 'assistant';
    content: string;
    language: SupportedLanguage;
    inputMode?: MessageInputMode;
    aiMeta?: MessageAIMeta | null;
  }): Promise<MessageDocument> {
    const convOid = new ObjectId(input.conversationId);
    const userOid = new ObjectId(input.userId);

    for (let attempt = 0; attempt < 12; attempt++) {
      const seq = await this.getNextSequence(input.conversationId);
      const doc: Omit<MessageDocument, '_id'> = {
        conversationId: convOid,
        userId: userOid,
        sequence: seq,
        role: input.role,
        content: input.content,
        language: input.language,
        inputMode: input.inputMode ?? 'text',
        aiMeta: input.aiMeta ?? null,
        isDeleted: false,
        createdAt: new Date(),
      };

      try {
        const result = await this.collection.insertOne(doc as MessageDocument);
        return {
          _id: result.insertedId,
          ...doc,
        };
      } catch (error) {
        if (
          attempt < 11 &&
          error instanceof Error &&
          error.message.toLowerCase().includes('duplicate key')
        ) {
          continue;
        }
        throw error;
      }
    }

    throw new Error('Failed to append message due to sequence contention.');
  }

  public async listByConversation(input: {
    conversationId: string;
    userId: string;
    limit: number;
  }): Promise<MessageDocument[]> {
    if (!ObjectId.isValid(input.conversationId) || !ObjectId.isValid(input.userId)) {
      return [];
    }

    return this.collection
      .find({
        conversationId: new ObjectId(input.conversationId),
        userId: new ObjectId(input.userId),
        isDeleted: false,
      })
      .sort({ sequence: 1 })
      .limit(input.limit)
      .toArray();
  }

  public async listRecentContext(
    conversationId: string,
    userId: string,
    limit = 16,
  ): Promise<MessageDocument[]> {
    if (!ObjectId.isValid(conversationId) || !ObjectId.isValid(userId)) {
      return [];
    }

    const recentDesc = await this.collection
      .find({
        conversationId: new ObjectId(conversationId),
        userId: new ObjectId(userId),
        isDeleted: false,
      })
      .sort({ sequence: -1 })
      .limit(limit)
      .toArray();

    return recentDesc.reverse();
  }

  public async softDeleteByConversation(
    conversationId: string,
    userId: string,
  ): Promise<number> {
    if (!ObjectId.isValid(conversationId) || !ObjectId.isValid(userId)) {
      return 0;
    }
    const result = await this.collection.updateMany(
      {
        conversationId: new ObjectId(conversationId),
        userId: new ObjectId(userId),
        isDeleted: false,
      },
      { $set: { isDeleted: true } },
    );
    return result.modifiedCount;
  }
}
