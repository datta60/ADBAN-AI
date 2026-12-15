import { MongoClient, type Db } from 'mongodb';

export type DatabaseConnectionState =
  | 'not_configured'
  | 'connecting'
  | 'connected'
  | 'disconnected';

export interface DatabaseStatus {
  provider: 'mongodb_atlas';
  state: DatabaseConnectionState;
  dbName?: string;
  phaseNote: string;
}

export class MongoAtlasAdapter {
  private state: DatabaseConnectionState = 'not_configured';
  private client: MongoClient | null = null;
  private db: Db | null = null;

  constructor(
    private readonly mongoUri?: string,
    private readonly dbName = 'adban_ai',
  ) {
    this.state = mongoUri ? 'disconnected' : 'not_configured';
  }

  public async initialize(): Promise<void> {
    if (!this.mongoUri) {
      this.state = 'not_configured';
      return;
    }

    if (this.state === 'connected' && this.client && this.db) {
      return;
    }

    this.state = 'connecting';
    try {
      this.client = new MongoClient(this.mongoUri, {
        serverSelectionTimeoutMS: 5000,
      });
      await this.client.connect();
      this.db = this.client.db(this.dbName);
      await this.ensureIndexes(this.db);
      this.state = 'connected';
    } catch (error) {
      this.state = 'disconnected';
      await this.close();
      throw error;
    }
  }

  public async ensureIndexes(db: Db): Promise<void> {
    const users = db.collection('users');
    await users.createIndex({ email: 1 }, { unique: true, name: 'idx_users_email_unique' });

    const sessions = db.collection('refresh_sessions');
    await sessions.createIndex({ userId: 1 }, { name: 'idx_sessions_userId' });
    await sessions.createIndex(
      { tokenHash: 1 },
      { unique: true, name: 'idx_sessions_tokenHash_unique' },
    );
    await sessions.createIndex(
      { familyId: 1 },
      { name: 'idx_sessions_familyId' },
    );
    await sessions.createIndex(
      { expiresAt: 1 },
      { expireAfterSeconds: 0, name: 'idx_sessions_expiresAt_ttl' },
    );

    const conversations = db.collection('conversations');
    await conversations.createIndex(
      { userId: 1, isDeleted: 1, lastMessageAt: -1 },
      { name: 'idx_conversations_user_recent' },
    );
    await conversations.createIndex(
      { userId: 1, isPinned: 1, lastMessageAt: -1 },
      { name: 'idx_conversations_user_pinned' },
    );

    const messages = db.collection('messages');
    await messages.createIndex(
      { conversationId: 1, sequence: 1 },
      { unique: true, name: 'idx_messages_conv_seq_unique' },
    );
    await messages.createIndex(
      { userId: 1, createdAt: -1 },
      { name: 'idx_messages_user_created' },
    );

    const memories = db.collection('memories');
    await memories.createIndex(
      { userId: 1, status: 1, isPinned: -1, updatedAt: -1 },
      { name: 'idx_memories_user_status' },
    );
    await memories.createIndex(
      { userId: 1, normalizedKey: 1, status: 1 },
      { name: 'idx_memories_user_normkey' },
    );
    await memories.createIndex(
      { userId: 1, category: 1, status: 1 },
      { name: 'idx_memories_user_category' },
    );
    await memories.createIndex(
      { expiresAt: 1 },
      {
        expireAfterSeconds: 0,
        partialFilterExpression: { expiresAt: { $type: 'date' } },
        name: 'idx_memories_expiresAt_ttl',
      },
    );

    const memorySettings = db.collection('memory_settings');
    await memorySettings.createIndex(
      { userId: 1 },
      { unique: true, name: 'idx_memory_settings_user_unique' },
    );
  }

  public getDb(): Db {
    if (!this.db || this.state !== 'connected') {
      throw new Error('MongoDB database is not connected.');
    }
    return this.db;
  }

  public isConnected(): boolean {
    return this.state === 'connected' && this.db !== null;
  }

  public async close(): Promise<void> {
    if (this.client) {
      await this.client.close();
      this.client = null;
    }
    this.db = null;
    this.state = this.mongoUri ? 'disconnected' : 'not_configured';
  }

  public getStatus(): DatabaseStatus {
    return {
      provider: 'mongodb_atlas',
      state: this.state,
      ...(this.isConnected() ? { dbName: this.dbName } : {}),
      phaseNote:
        this.state === 'connected'
          ? 'Connected to MongoDB with verified auth & session indexes.'
          : 'Database connection inactive (set MONGODB_URI to connect local or Atlas M0 MongoDB).',
    };
  }
}
