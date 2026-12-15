import { Router } from 'express';
import { ServiceUnavailableError, UnauthorizedError } from '../../core/errors';
import type { MongoAtlasAdapter } from '../../db/mongoClient';
import { SessionRepository } from '../../db/repositories/session.repository';
import { toPublicUser, UserRepository } from '../../db/repositories/user.repository';
import { createRateLimiter } from '../../middleware/rateLimit';
import { createRequireAuth } from '../../middleware/requireAuth';
import type { PasswordService } from '../auth/password.service';
import type { TokenService } from '../auth/token.service';
import { ChangePasswordSchema, UpdateProfileSchema } from './users.schema';

export function createUsersRouter(
  dbAdapter: MongoAtlasAdapter,
  tokenService: TokenService,
  passwordService: PasswordService,
): Router {
  const router = Router();
  const requireAuth = createRequireAuth(tokenService);
  const passwordRateLimit = createRateLimiter({
    windowMs: 60_000,
    maxRequests: process.env.NODE_ENV === 'test' ? 100 : 10,
  });

  router.use(requireAuth);

  router.get('/me', async (req, res, next) => {
    try {
      if (!dbAdapter.isConnected()) {
        throw new ServiceUnavailableError();
      }
      const users = new UserRepository(dbAdapter.getDb());
      const user = await users.findById(req.user!.id);
      if (!user) {
        throw new UnauthorizedError('AUTH_UNAUTHORIZED', 'User account not found.');
      }
      res.status(200).json({
        success: true,
        data: { user: toPublicUser(user) },
      });
    } catch (error) {
      next(error);
    }
  });

  router.patch('/me', async (req, res, next) => {
    try {
      if (!dbAdapter.isConnected()) {
        throw new ServiceUnavailableError();
      }
      const input = UpdateProfileSchema.parse(req.body);
      const users = new UserRepository(dbAdapter.getDb());
      const updated = await users.updateProfile(req.user!.id, input);
      if (!updated) {
        throw new UnauthorizedError('AUTH_UNAUTHORIZED', 'User account not found.');
      }
      res.status(200).json({
        success: true,
        data: { user: toPublicUser(updated) },
      });
    } catch (error) {
      next(error);
    }
  });

  router.patch('/me/password', passwordRateLimit, async (req, res, next) => {
    try {
      if (!dbAdapter.isConnected()) {
        throw new ServiceUnavailableError();
      }
      const input = ChangePasswordSchema.parse(req.body);
      const db = dbAdapter.getDb();
      const users = new UserRepository(db);
      const sessions = new SessionRepository(db);

      const user = await users.findById(req.user!.id);
      if (!user) {
        throw new UnauthorizedError('AUTH_UNAUTHORIZED', 'User account not found.');
      }

      const validCurrent = await passwordService.verify(
        input.currentPassword,
        user.passwordHash,
      );
      if (!validCurrent) {
        throw new UnauthorizedError(
          'INVALID_CREDENTIALS',
          'Current password is incorrect.',
        );
      }

      const newHash = await passwordService.hash(input.newPassword);
      await users.updatePasswordHash(req.user!.id, newHash);
      const revokedSessions = await sessions.revokeAllForUser(req.user!.id);

      res.status(200).json({
        success: true,
        data: { passwordUpdated: true, revokedSessions },
      });
    } catch (error) {
      next(error);
    }
  });

  return router;
}
