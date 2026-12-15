import argon2 from 'argon2';
import bcrypt from 'bcryptjs';

const BCRYPT_ROUNDS = 12;

export interface PasswordHasherOptions {
  preferBcryptFallback?: boolean;
}

/**
 * Password hashing service prioritizing Argon2id with bcryptjs compatibility fallback.
 */
export class PasswordService {
  private readonly preferBcryptFallback: boolean;

  constructor(options: PasswordHasherOptions = {}) {
    this.preferBcryptFallback = options.preferBcryptFallback ?? false;
  }

  public async hash(plainPassword: string): Promise<string> {
    if (!this.preferBcryptFallback) {
      try {
        return await argon2.hash(plainPassword, {
          type: argon2.argon2id,
          memoryCost: 65536,
          timeCost: 3,
          parallelism: 1,
        });
      } catch {
        // Fall through to bcryptjs if native argon2 fails in an incompatible runtime
      }
    }
    return bcrypt.hash(plainPassword, BCRYPT_ROUNDS);
  }

  public async verify(plainPassword: string, storedHash: string): Promise<boolean> {
    if (!storedHash) {
      return false;
    }

    if (storedHash.startsWith('$argon2')) {
      try {
        return await argon2.verify(storedHash, plainPassword);
      } catch {
        return false;
      }
    }

    if (storedHash.startsWith('$2a$') || storedHash.startsWith('$2b$') || storedHash.startsWith('$2y$')) {
      return bcrypt.compare(plainPassword, storedHash);
    }

    return false;
  }
}
