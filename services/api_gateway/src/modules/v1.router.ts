import { Router } from 'express';
import { NotImplementedPhaseError } from '../core/errors';
import type { MongoAtlasAdapter } from '../db/mongoClient';
import { createHealthRouter } from './health/health.router';
import { createMetaRouter } from './meta/meta.router';

const FUTURE_MODULES: Array<{ path: string; name: string; phase: number }> = [
  { path: '/auth', name: 'auth', phase: 2 },
  { path: '/users', name: 'users', phase: 2 },
  { path: '/chat', name: 'chat', phase: 3 },
  { path: '/voice', name: 'voice', phase: 4 },
  { path: '/memories', name: 'memories', phase: 5 },
  { path: '/files', name: 'files', phase: 7 },
  { path: '/research', name: 'research', phase: 9 },
  { path: '/productivity', name: 'productivity', phase: 10 },
  { path: '/sync', name: 'sync', phase: 11 },
];

export function createV1Router(dbAdapter: MongoAtlasAdapter): Router {
  const router = Router();

  router.use('/health', createHealthRouter(dbAdapter));
  router.use('/meta', createMetaRouter());

  for (const mod of FUTURE_MODULES) {
    router.use(mod.path, (_req, _res, next) => {
      next(new NotImplementedPhaseError(mod.name, mod.phase));
    });
  }

  return router;
}
