import { ObjectId, type Collection, type Db } from 'mongodb';

export interface RefreshSessionDocument {
  _id: ObjectId;
  userId: ObjectId;
  tokenHash: string;
  familyId: string;
  devicePlatform?: string;
  deviceName?: string;
  revokedAt: Date | null;
  replacedByTokenHash: string | null;
  expiresAt: Date;
  createdAt: Date;
}

export interface CreateSessionInput {
  userId: string;
  tokenHash: string;
  familyId: string;
  expiresAt: Date;
  devicePlatform?: string;
  deviceName?: string;
}

export class SessionRepository {
  private readonly collection: Collection<RefreshSessionDocument>;

  constructor(db: Db) {
    this.collection = db.collection<RefreshSessionDocument>('refresh_sessions');
  }

  public async createSession(
    input: CreateSessionInput,
  ): Promise<RefreshSessionDocument> {
    const doc: Omit<RefreshSessionDocument, '_id'> = {
      userId: new ObjectId(input.userId),
      tokenHash: input.tokenHash,
      familyId: input.familyId,
      ...(input.devicePlatform ? { devicePlatform: input.devicePlatform } : {}),
      ...(input.deviceName ? { deviceName: input.deviceName } : {}),
      revokedAt: null,
      replacedByTokenHash: null,
      expiresAt: input.expiresAt,
      createdAt: new Date(),
    };
    const result = await this.collection.insertOne(doc as RefreshSessionDocument);
    return {
      _id: result.insertedId,
      ...doc,
    };
  }

  public async findByTokenHash(
    tokenHash: string,
  ): Promise<RefreshSessionDocument | null> {
    return this.collection.findOne({ tokenHash });
  }

  public async rotateSession(
    currentTokenHash: string,
    nextTokenHash: string,
    nextExpiresAt: Date,
  ): Promise<RefreshSessionDocument | null> {
    const existing = await this.findByTokenHash(currentTokenHash);
    if (!existing) {
      return null;
    }

    const now = new Date();
    const updated = await this.collection.findOneAndUpdate(
      {
        _id: existing._id,
        revokedAt: null,
      },
      {
        $set: {
          revokedAt: now,
          replacedByTokenHash: nextTokenHash,
        },
      },
      { returnDocument: 'after' },
    );

    if (!updated) {
      return null;
    }

    return this.createSession({
      userId: existing.userId.toHexString(),
      tokenHash: nextTokenHash,
      familyId: existing.familyId,
      expiresAt: nextExpiresAt,
      devicePlatform: existing.devicePlatform,
      deviceName: existing.deviceName,
    });
  }

  public async revokeByTokenHash(tokenHash: string): Promise<boolean> {
    const result = await this.collection.updateOne(
      { tokenHash, revokedAt: null },
      { $set: { revokedAt: new Date() } },
    );
    return result.modifiedCount === 1;
  }

  public async revokeFamily(familyId: string): Promise<number> {
    const result = await this.collection.updateMany(
      { familyId, revokedAt: null },
      { $set: { revokedAt: new Date() } },
    );
    return result.modifiedCount;
  }

  public async revokeAllForUser(userId: string): Promise<number> {
    if (!ObjectId.isValid(userId)) {
      return 0;
    }
    const result = await this.collection.updateMany(
      { userId: new ObjectId(userId), revokedAt: null },
      { $set: { revokedAt: new Date() } },
    );
    return result.modifiedCount;
  }

  public async listActiveForUser(
    userId: string,
  ): Promise<RefreshSessionDocument[]> {
    if (!ObjectId.isValid(userId)) {
      return [];
    }
    return this.collection
      .find({
        userId: new ObjectId(userId),
        revokedAt: null,
        expiresAt: { $gt: new Date() },
      })
      .sort({ createdAt: -1 })
      .toArray();
  }
}
