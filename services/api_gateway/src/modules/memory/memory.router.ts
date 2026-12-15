import { Router } from 'express';
import type { AppEnv } from '../../config/env';
import { createRateLimiter } from '../../middleware/rateLimit';
import { createRequireAuth } from '../../middleware/requireAuth';
import type { TokenService } from '../auth/token.service';
import {
  ClearMemoriesQuerySchema,
  CreateMemorySchema,
  ListMemoriesQuerySchema,
  MemoryObjectIdSchema,
  PinMemorySchema,
  UpdateMemorySchema,
  UpdateMemorySettingsSchema,
} from './memory.schema';
import type { MemoryService } from './memory.service';

export function createMemoryRouter(
  env: AppEnv,
  memoryService: MemoryService,
  tokenService: TokenService,
  options?: { rateLimitMax?: number },
): Router {
  const router = Router();
  const requireAuth = createRequireAuth(tokenService);
  const memoryRateLimit = createRateLimiter({
    windowMs: 60_000,
    maxRequests: options?.rateLimitMax ?? (env.NODE_ENV === 'test' ? 200 : 60),
    keyBy: 'user',
  });

  router.use(requireAuth);
  router.use(memoryRateLimit);

  // Settings routes must come before /:id so "settings" is never parsed as an ObjectId
  router.get('/settings', async (req, res, next) => {
    try {
      const settings = await memoryService.getSettings(req.user!.id);
      res.status(200).json({ success: true, data: { settings } });
    } catch (error) {
      next(error);
    }
  });

  router.patch('/settings', async (req, res, next) => {
    try {
      const body = UpdateMemorySettingsSchema.parse(req.body);
      const settings = await memoryService.updateSettings(req.user!.id, body);
      res.status(200).json({ success: true, data: { settings } });
    } catch (error) {
      next(error);
    }
  });

  router.get('/', async (req, res, next) => {
    try {
      const query = ListMemoriesQuerySchema.parse(req.query);
      const data = await memoryService.listMemories({
        userId: req.user!.id,
        status: query.status,
        category: query.category,
        query: query.q,
        limit: query.limit,
        cursor: query.cursor,
      });
      res.status(200).json({ success: true, data });
    } catch (error) {
      next(error);
    }
  });

  router.post('/', async (req, res, next) => {
    try {
      const body = CreateMemorySchema.parse(req.body);
      const memory = await memoryService.createManualMemory({
        userId: req.user!.id,
        category: body.category,
        content: body.content,
        language: body.language ?? req.language,
        isPinned: body.isPinned,
      });
      res.status(201).json({ success: true, data: { memory } });
    } catch (error) {
      next(error);
    }
  });

  router.delete('/', async (req, res, next) => {
    try {
      const query = ClearMemoriesQuerySchema.parse(req.query);
      const data = await memoryService.clearMemories({
        userId: req.user!.id,
        scope: query.scope,
      });
      res.status(200).json({ success: true, data });
    } catch (error) {
      next(error);
    }
  });

  router.get('/:id', async (req, res, next) => {
    try {
      const id = MemoryObjectIdSchema.parse(req.params.id);
      const memory = await memoryService.getMemoryById({
        userId: req.user!.id,
        memoryId: id,
      });
      res.status(200).json({ success: true, data: { memory } });
    } catch (error) {
      next(error);
    }
  });

  router.patch('/:id', async (req, res, next) => {
    try {
      const id = MemoryObjectIdSchema.parse(req.params.id);
      const body = UpdateMemorySchema.parse(req.body);
      const memory = await memoryService.updateMemory({
        userId: req.user!.id,
        memoryId: id,
        content: body.content,
        category: body.category,
        isPinned: body.isPinned,
      });
      res.status(200).json({ success: true, data: { memory } });
    } catch (error) {
      next(error);
    }
  });

  router.patch('/:id/pin', async (req, res, next) => {
    try {
      const id = MemoryObjectIdSchema.parse(req.params.id);
      const body = PinMemorySchema.parse(req.body);
      const memory = await memoryService.setPinned({
        userId: req.user!.id,
        memoryId: id,
        isPinned: body.isPinned,
      });
      res.status(200).json({ success: true, data: { memory } });
    } catch (error) {
      next(error);
    }
  });

  router.post('/:id/approve', async (req, res, next) => {
    try {
      const id = MemoryObjectIdSchema.parse(req.params.id);
      const memory = await memoryService.approvePendingMemory({
        userId: req.user!.id,
        memoryId: id,
      });
      res.status(200).json({ success: true, data: { memory } });
    } catch (error) {
      next(error);
    }
  });

  router.post('/:id/dismiss', async (req, res, next) => {
    try {
      const id = MemoryObjectIdSchema.parse(req.params.id);
      await memoryService.dismissPendingMemory({
        userId: req.user!.id,
        memoryId: id,
      });
      res.status(200).json({ success: true, data: { dismissed: true, id } });
    } catch (error) {
      next(error);
    }
  });

  router.delete('/:id', async (req, res, next) => {
    try {
      const id = MemoryObjectIdSchema.parse(req.params.id);
      await memoryService.deleteMemory({
        userId: req.user!.id,
        memoryId: id,
      });
      res.status(200).json({ success: true, data: { deleted: true, id } });
    } catch (error) {
      next(error);
    }
  });

  return router;
}
