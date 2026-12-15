import { randomUUID } from 'node:crypto';
import type { MongoAtlasAdapter } from '../../db/mongoClient';
import { SessionRepository } from '../../db/repositories/session.repository';
import {
  toPublicUser,
  UserRepository,
  type PublicUser,
} from '../../db/repositories/user.repository';
import {
  ConflictError,
  ServiceUnavailableError,
  UnauthorizedError,
} from '../../core/errors';
import type { LoginInput, RegisterInput } from './auth.schema';
import { PasswordService } from './password.service';
import { TokenService } from './token.service';

export interface AuthSessionResult {
  user: PublicUser;
  accessToken: string;
  refreshToken: string;
}

export class AuthService {
  constructor(
    private readonly dbAdapter: MongoAtlasAdapter,
    private readonly passwordService: PasswordService,
    private readonly tokenService: TokenService,
  ) {}

  private getRepositories(): {
    users: UserRepository;
    sessions: SessionRepository;
  } {
    if (!this.dbAdapter.isConnected()) {
      throw new ServiceUnavailableError();
    }
    const db = this.dbAdapter.getDb();
    return {
      users: new UserRepository(db),
      sessions: new SessionRepository(db),
    };
  }

  public async register(input: RegisterInput): Promise<AuthSessionResult> {
    const { users, sessions } = this.getRepositories();
    const existing = await users.findByEmail(input.email);
    if (existing) {
      throw new ConflictError(
        'EMAIL_ALREADY_EXISTS',
        'An account with this email address already exists.',
      );
    }

    const passwordHash = await this.passwordService.hash(input.password);
    let created;
    try {
      created = await users.createUser({
        email: input.email,
        passwordHash,
        displayName: input.displayName,
        preferredLanguage: input.preferredLanguage,
      });
    } catch (error) {
      if (
        error instanceof Error &&
        error.message.toLowerCase().includes('duplicate key')
      ) {
        throw new ConflictError(
          'EMAIL_ALREADY_EXISTS',
          'An account with this email address already exists.',
        );
      }
      throw error;
    }

    const userId = created._id.toHexString();
    const familyId = randomUUID();
    const refresh = this.tokenService.signRefreshToken(userId, familyId);
    await sessions.createSession({
      userId,
      tokenHash: refresh.tokenHash,
      familyId,
      expiresAt: refresh.expiresAt,
      devicePlatform: input.deviceInfo?.platform,
      deviceName: input.deviceInfo?.deviceName,
    });

    const accessToken = this.tokenService.signAccessToken({
      id: userId,
      email: created.email,
      role: created.role,
    });

    return {
      user: toPublicUser(created),
      accessToken,
      refreshToken: refresh.token,
    };
  }

  public async login(input: LoginInput): Promise<AuthSessionResult> {
    const { users, sessions } = this.getRepositories();
    const user = await users.findByEmail(input.email);
    if (!user) {
      throw new UnauthorizedError(
        'INVALID_CREDENTIALS',
        'Invalid email or password.',
      );
    }

    const valid = await this.passwordService.verify(
      input.password,
      user.passwordHash,
    );
    if (!valid) {
      throw new UnauthorizedError(
        'INVALID_CREDENTIALS',
        'Invalid email or password.',
      );
    }

    const userId = user._id.toHexString();
    const familyId = randomUUID();
    const refresh = this.tokenService.signRefreshToken(userId, familyId);
    await sessions.createSession({
      userId,
      tokenHash: refresh.tokenHash,
      familyId,
      expiresAt: refresh.expiresAt,
      devicePlatform: input.deviceInfo?.platform,
      deviceName: input.deviceInfo?.deviceName,
    });

    const accessToken = this.tokenService.signAccessToken({
      id: userId,
      email: user.email,
      role: user.role,
    });

    return {
      user: toPublicUser(user),
      accessToken,
      refreshToken: refresh.token,
    };
  }

  public async refresh(rawRefreshToken: string): Promise<AuthSessionResult> {
    const { users, sessions } = this.getRepositories();
    const payload = this.tokenService.verifyRefreshToken(rawRefreshToken);
    const currentHash = this.tokenService.hashToken(rawRefreshToken);
    const session = await sessions.findByTokenHash(currentHash);

    if (!session) {
      throw new UnauthorizedError(
        'AUTH_INVALID_REFRESH_TOKEN',
        'Refresh session not found.',
      );
    }

    if (session.userId.toHexString() !== payload.sub) {
      await sessions.revokeFamily(session.familyId);
      throw new UnauthorizedError(
        'AUTH_INVALID_REFRESH_TOKEN',
        'Refresh session subject mismatch.',
      );
    }

    if (session.revokedAt !== null) {
      // Reuse detected: revoke the entire token family immediately
      await sessions.revokeFamily(session.familyId);
      throw new UnauthorizedError(
        'AUTH_TOKEN_REUSE_DETECTED',
        'Refresh token reuse detected. Session family revoked.',
      );
    }

    if (session.expiresAt.getTime() <= Date.now()) {
      throw new UnauthorizedError(
        'REFRESH_TOKEN_EXPIRED',
        'Refresh token has expired.',
      );
    }

    const user = await users.findById(payload.sub);
    if (!user) {
      await sessions.revokeFamily(session.familyId);
      throw new UnauthorizedError('AUTH_UNAUTHORIZED', 'Account not found.');
    }

    const userId = user._id.toHexString();
    const nextRefresh = this.tokenService.signRefreshToken(
      userId,
      session.familyId,
    );
    const rotated = await sessions.rotateSession(
      currentHash,
      nextRefresh.tokenHash,
      nextRefresh.expiresAt,
    );

    if (!rotated) {
      await sessions.revokeFamily(session.familyId);
      throw new UnauthorizedError(
        'AUTH_TOKEN_REUSE_DETECTED',
        'Refresh token reuse detected. Session family revoked.',
      );
    }

    const accessToken = this.tokenService.signAccessToken({
      id: userId,
      email: user.email,
      role: user.role,
    });

    return {
      user: toPublicUser(user),
      accessToken,
      refreshToken: nextRefresh.token,
    };
  }

  public async logout(rawRefreshToken?: string): Promise<void> {
    if (!rawRefreshToken) {
      return;
    }
    const { sessions } = this.getRepositories();
    const tokenHash = this.tokenService.hashToken(rawRefreshToken);
    await sessions.revokeByTokenHash(tokenHash);
  }

  public async logoutAll(userId: string): Promise<number> {
    const { sessions } = this.getRepositories();
    return sessions.revokeAllForUser(userId);
  }

  public async listSessions(userId: string) {
    const { sessions } = this.getRepositories();
    const active = await sessions.listActiveForUser(userId);
    return active.map((s) => ({
      id: s._id.toHexString(),
      familyId: s.familyId,
      devicePlatform: s.devicePlatform ?? 'unknown',
      deviceName: s.deviceName ?? 'Unknown Device',
      createdAt: s.createdAt.toISOString(),
      expiresAt: s.expiresAt.toISOString(),
    }));
  }
}
