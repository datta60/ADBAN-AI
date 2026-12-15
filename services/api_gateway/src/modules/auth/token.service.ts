import { createHash, randomUUID } from 'node:crypto';
import jwt, { type SignOptions } from 'jsonwebtoken';
import type { AppEnv } from '../../config/env';
import { UnauthorizedError } from '../../core/errors';

export interface AccessTokenPayload {
  sub: string;
  email: string;
  role: 'user';
  type: 'access';
}

export interface RefreshTokenPayload {
  sub: string;
  familyId: string;
  jti: string;
  type: 'refresh';
}

const DURATION_MULTIPLIERS_MS: Record<string, number> = {
  s: 1000,
  m: 60 * 1000,
  h: 60 * 60 * 1000,
  d: 24 * 60 * 60 * 1000,
};

export function parseDurationMs(ttl: string): number {
  const match = /^(\d+)([smhd])$/.exec(ttl.trim());
  if (!match) {
    return 7 * 24 * 60 * 60 * 1000;
  }
  const amount = Number(match[1]);
  const unit = match[2] ?? 'd';
  return amount * (DURATION_MULTIPLIERS_MS[unit] ?? 86_400_000);
}

export class TokenService {
  constructor(private readonly env: AppEnv) {}

  public signAccessToken(user: { id: string; email: string; role: 'user' }): string {
    const payload: AccessTokenPayload = {
      sub: user.id,
      email: user.email,
      role: user.role,
      type: 'access',
    };
    const options: SignOptions = {
      expiresIn: this.env.JWT_ACCESS_TTL as SignOptions['expiresIn'],
      issuer: 'adban-ai',
      audience: 'adban-ai-client',
    };
    return jwt.sign(payload, this.env.JWT_ACCESS_SECRET, options);
  }

  public signRefreshToken(userId: string, familyId: string): {
    token: string;
    tokenHash: string;
    expiresAt: Date;
  } {
    const payload: RefreshTokenPayload = {
      sub: userId,
      familyId,
      jti: randomUUID(),
      type: 'refresh',
    };
    const options: SignOptions = {
      expiresIn: this.env.JWT_REFRESH_TTL as SignOptions['expiresIn'],
      issuer: 'adban-ai',
      audience: 'adban-ai-client',
    };
    const token = jwt.sign(payload, this.env.JWT_REFRESH_SECRET, options);
    const expiresAt = new Date(Date.now() + parseDurationMs(this.env.JWT_REFRESH_TTL));
    return {
      token,
      tokenHash: this.hashToken(token),
      expiresAt,
    };
  }

  public verifyAccessToken(token: string): AccessTokenPayload {
    try {
      const decoded = jwt.verify(token, this.env.JWT_ACCESS_SECRET, {
        algorithms: ['HS256'],
        issuer: 'adban-ai',
        audience: 'adban-ai-client',
      }) as jwt.JwtPayload;

      if (
        decoded.type !== 'access' ||
        typeof decoded.sub !== 'string' ||
        typeof decoded.email !== 'string'
      ) {
        throw new UnauthorizedError('AUTH_INVALID_TOKEN', 'Invalid access token.');
      }

      return {
        sub: decoded.sub,
        email: decoded.email,
        role: 'user',
        type: 'access',
      };
    } catch (error) {
      if (error instanceof jwt.TokenExpiredError) {
        throw new UnauthorizedError('TOKEN_EXPIRED', 'Access token has expired.');
      }
      if (error instanceof UnauthorizedError) {
        throw error;
      }
      throw new UnauthorizedError('AUTH_INVALID_TOKEN', 'Invalid access token.');
    }
  }

  public verifyRefreshToken(token: string): RefreshTokenPayload {
    try {
      const decoded = jwt.verify(token, this.env.JWT_REFRESH_SECRET, {
        algorithms: ['HS256'],
        issuer: 'adban-ai',
        audience: 'adban-ai-client',
      }) as jwt.JwtPayload;

      if (
        decoded.type !== 'refresh' ||
        typeof decoded.sub !== 'string' ||
        typeof decoded.familyId !== 'string' ||
        typeof decoded.jti !== 'string'
      ) {
        throw new UnauthorizedError('AUTH_INVALID_REFRESH_TOKEN', 'Invalid refresh token.');
      }

      return {
        sub: decoded.sub,
        familyId: decoded.familyId,
        jti: decoded.jti,
        type: 'refresh',
      };
    } catch (error) {
      if (error instanceof jwt.TokenExpiredError) {
        throw new UnauthorizedError('REFRESH_TOKEN_EXPIRED', 'Refresh token has expired.');
      }
      if (error instanceof UnauthorizedError) {
        throw error;
      }
      throw new UnauthorizedError('AUTH_INVALID_REFRESH_TOKEN', 'Invalid refresh token.');
    }
  }

  public hashToken(token: string): string {
    return createHash('sha256').update(token).digest('hex');
  }
}
