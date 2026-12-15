import { ObjectId, type Collection, type Db } from 'mongodb';
import type { SupportedLanguage } from '../../core/constants';

export type ThemePreference = 'dark' | 'light' | 'system';
export type ProactivityLevel = 'off' | 'balanced' | 'proactive';
export type BanglishResponseMode = 'bangla_script' | 'match_user';

export interface UserPreferences {
  language: SupportedLanguage;
  theme: ThemePreference;
  proactivityLevel: ProactivityLevel;
  banglishResponseMode: BanglishResponseMode;
}

export interface UserDocument {
  _id: ObjectId;
  email: string;
  passwordHash: string;
  displayName: string;
  role: 'user';
  preferences: UserPreferences;
  createdAt: Date;
  updatedAt: Date;
}

export interface PublicUser {
  id: string;
  email: string;
  displayName: string;
  role: 'user';
  preferences: UserPreferences;
  createdAt: string;
  updatedAt: string;
}

export interface CreateUserInput {
  email: string;
  passwordHash: string;
  displayName: string;
  preferredLanguage: SupportedLanguage;
}

export interface UpdateProfileInput {
  displayName?: string;
  preferences?: Partial<UserPreferences>;
}

export function toPublicUser(doc: UserDocument): PublicUser {
  return {
    id: doc._id.toHexString(),
    email: doc.email,
    displayName: doc.displayName,
    role: doc.role,
    preferences: doc.preferences,
    createdAt: doc.createdAt.toISOString(),
    updatedAt: doc.updatedAt.toISOString(),
  };
}

export class UserRepository {
  private readonly collection: Collection<UserDocument>;

  constructor(db: Db) {
    this.collection = db.collection<UserDocument>('users');
  }

  public async createUser(input: CreateUserInput): Promise<UserDocument> {
    const now = new Date();
    const doc: Omit<UserDocument, '_id'> = {
      email: input.email.trim().toLowerCase(),
      passwordHash: input.passwordHash,
      displayName: input.displayName.trim(),
      role: 'user',
      preferences: {
        language: input.preferredLanguage,
        theme: 'dark',
        proactivityLevel: 'balanced',
        banglishResponseMode: 'bangla_script',
      },
      createdAt: now,
      updatedAt: now,
    };

    const result = await this.collection.insertOne(doc as UserDocument);
    return {
      _id: result.insertedId,
      ...doc,
    };
  }

  public async findByEmail(email: string): Promise<UserDocument | null> {
    return this.collection.findOne({ email: email.trim().toLowerCase() });
  }

  public async findById(userId: string): Promise<UserDocument | null> {
    if (!ObjectId.isValid(userId)) {
      return null;
    }
    return this.collection.findOne({ _id: new ObjectId(userId) });
  }

  public async updateProfile(
    userId: string,
    input: UpdateProfileInput,
  ): Promise<UserDocument | null> {
    if (!ObjectId.isValid(userId)) {
      return null;
    }

    const updateFields: Record<string, unknown> = {
      updatedAt: new Date(),
    };
    if (input.displayName !== undefined) {
      updateFields.displayName = input.displayName.trim();
    }
    if (input.preferences) {
      if (input.preferences.language !== undefined) {
        updateFields['preferences.language'] = input.preferences.language;
      }
      if (input.preferences.theme !== undefined) {
        updateFields['preferences.theme'] = input.preferences.theme;
      }
      if (input.preferences.proactivityLevel !== undefined) {
        updateFields['preferences.proactivityLevel'] =
          input.preferences.proactivityLevel;
      }
      if (input.preferences.banglishResponseMode !== undefined) {
        updateFields['preferences.banglishResponseMode'] =
          input.preferences.banglishResponseMode;
      }
    }

    return this.collection.findOneAndUpdate(
      { _id: new ObjectId(userId) },
      { $set: updateFields },
      { returnDocument: 'after' },
    );
  }

  public async updatePasswordHash(
    userId: string,
    newPasswordHash: string,
  ): Promise<boolean> {
    if (!ObjectId.isValid(userId)) {
      return false;
    }
    const result = await this.collection.updateOne(
      { _id: new ObjectId(userId) },
      { $set: { passwordHash: newPasswordHash, updatedAt: new Date() } },
    );
    return result.matchedCount === 1;
  }
}
