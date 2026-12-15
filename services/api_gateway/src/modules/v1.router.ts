import { Router } from 'express';
import type { AppEnv } from '../config/env';
import { NotImplementedPhaseError } from '../core/errors';
import type { MongoAtlasAdapter } from '../db/mongoClient';
import { createAuthRouter } from './auth/auth.router';
import { AuthService } from './auth/auth.service';
import { PasswordService } from './auth/password.service';
import { TokenService } from './auth/token.service';
import { createHealthRouter } from './health/health.router';
import { createMetaRouter } from './meta/meta.router';
import { createUsersRouter } from './users/users.router';

const FUTURE_MODULES: Array<{ path: string; name: string; phase: number }> = [
  { path: '/chat', name: 'chat', phase: 3 },
  { path: '/voice', name: 'voice', phase: 4 },
  { path: '/memories', name: 'memories', phase: 5 },
  { path: '/files', name: 'files', phase: 7 },
  { path: '/research', name: 'research', phase: 9 },
  { path: '/productivity', name: 'productivity', phase: 10 },
  { path: '/sync', name: 'sync', phase: 11 },
];

export function createV1Router(env: AppEnv, dbAdapter: MongoAtlasAdapter): Router {
  const router = Router();
  const passwordService = new PasswordService();
  const tokenService = new TokenService(env);
  const authService = new AuthService(dbAdapter, passwordService, tokenService);

  router.use('/health', createHealthRouter(dbAdapter));
  router.use('/meta', createMetaRouter());
  router.use('/auth', createAuthRouter(env, authService, tokenService));
  router.use('/users', createUsersRouter(dbAdapter, tokenService, passwordService));

  for (const mod of FUTURE_MODULES) {
    router.use(mod.path, (_req, _res, next) => {
      next(new NotImplementedPhaseError(mod.name, mod.phase));
    });
  }

  return router;
}
