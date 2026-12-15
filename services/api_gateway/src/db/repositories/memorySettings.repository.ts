import { ObjectId, type Collection, type Db } from 'mongodb';

export interface MemorySettingsDocument {
  _id: ObjectId;
  userId: ObjectId;
  memoryEnabled: boolean;
  autoExtractEnabled: boolean;
  askBeforeSavingSensitive: boolean;
  retentionDays: number | null;
  updatedAt: Date;
}

export interface PublicMemorySettings {
  memoryEnabled: boolean;
  autoExtractEnabled: boolean;
  askBeforeSavingSensitive: boolean;
  retentionDays: number | null;
  updatedAt: string | null;
}

export interface UpdateMemorySettingsPatch {
  memoryEnabled?: boolean;
  autoExtractEnabled?: boolean;
  askBeforeSavingSensitive?: boolean;
  retentionDays?: number | null;
}

export const DEFAULT_MEMORY_SETTINGS: Readonly<PublicMemorySettings> = {
  memoryEnabled: true,
  autoExtractEnabled: true,
  askBeforeSavingSensitive: true,
  retentionDays: null,
  updatedAt: null,
};

export function toPublicMemorySettings(
  doc: MemorySettingsDocument,
): PublicMemorySettings {
  return {
    memoryEnabled: doc.memoryEnabled,
    autoExtractEnabled: doc.autoExtractEnabled,
    askBeforeSavingSensitive: doc.askBeforeSavingSensitive,
    retentionDays: doc.retentionDays,
    updatedAt: doc.updatedAt.toISOString(),
  };
}

export class MemorySettingsRepository {
  private readonly collection: Collection<MemorySettingsDocument>;

  constructor(db: Db) {
    this.collection = db.collection<MemorySettingsDocument>('memory_settings');
  }

  public async getForUser(userId: string): Promise<PublicMemorySettings> {
    if (!ObjectId.isValid(userId)) {
      throw new Error('Invalid userId.');
    }
    const doc = await this.collection.findOne({
      userId: new ObjectId(userId),
    });
    if (!doc) {
      return { ...DEFAULT_MEMORY_SETTINGS };
    }
    return toPublicMemorySettings(doc);
  }

  public async updateForUser(
    userId: string,
    patch: UpdateMemorySettingsPatch,
  ): Promise<PublicMemorySettings> {
    if (!ObjectId.isValid(userId)) {
      throw new Error('Invalid userId.');
    }

    const userObjectId = new ObjectId(userId);
    const now = new Date();
    const setFields: Partial<MemorySettingsDocument> = {
      updatedAt: now,
    };

    if (patch.memoryEnabled !== undefined) {
      setFields.memoryEnabled = patch.memoryEnabled;
    }
    if (patch.autoExtractEnabled !== undefined) {
      setFields.autoExtractEnabled = patch.autoExtractEnabled;
    }
    if (patch.askBeforeSavingSensitive !== undefined) {
      setFields.askBeforeSavingSensitive = patch.askBeforeSavingSensitive;
    }
    if (patch.retentionDays !== undefined) {
      setFields.retentionDays = patch.retentionDays;
    }

    const defaultsOnInsert: Partial<MemorySettingsDocument> = {
      userId: userObjectId,
    };
    if (patch.memoryEnabled === undefined) {
      defaultsOnInsert.memoryEnabled = DEFAULT_MEMORY_SETTINGS.memoryEnabled;
    }
    if (patch.autoExtractEnabled === undefined) {
      defaultsOnInsert.autoExtractEnabled =
        DEFAULT_MEMORY_SETTINGS.autoExtractEnabled;
    }
    if (patch.askBeforeSavingSensitive === undefined) {
      defaultsOnInsert.askBeforeSavingSensitive =
        DEFAULT_MEMORY_SETTINGS.askBeforeSavingSensitive;
    }
    if (patch.retentionDays === undefined) {
      defaultsOnInsert.retentionDays = DEFAULT_MEMORY_SETTINGS.retentionDays;
    }

    const updated = await this.collection.findOneAndUpdate(
      { userId: userObjectId },
      {
        $set: setFields,
        $setOnInsert: defaultsOnInsert,
      },
      { upsert: true, returnDocument: 'after' },
    );

    if (!updated) {
      return { ...DEFAULT_MEMORY_SETTINGS };
    }
    return toPublicMemorySettings(updated);
  }
}
