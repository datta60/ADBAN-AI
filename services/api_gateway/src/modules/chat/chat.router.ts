import { Router } from 'express';
import type { AppEnv } from '../../config/env';
import { createRateLimiter } from '../../middleware/rateLimit';
import { createRequireAuth } from '../../middleware/requireAuth';
import type { TokenService } from '../auth/token.service';
import { SendMessageSchema } from './chat.schema';
import type { ChatService } from './chat.service';

export function createChatRouter(
  env: AppEnv,
  chatService: ChatService,
  tokenService: TokenService,
): Router {
  const router = Router();
  const requireAuth = createRequireAuth(tokenService);
  const chatRateLimit = createRateLimiter({
    windowMs: 60_000,
    maxRequests: env.NODE_ENV === 'test' ? 200 : 30,
    keyBy: 'user',
  });

  router.use(requireAuth);

  router.post('/messages', chatRateLimit, async (req, res, next) => {
    try {
      const body = SendMessageSchema.parse(req.body);
      const data = await chatService.sendMessage({
        userId: req.user!.id,
        conversationId: body.conversationId,
        content: body.content,
        language: body.language ?? req.language,
        inputMode: body.inputMode,
      });
      res.status(201).json({ success: true, data });
    } catch (error) {
      next(error);
    }
  });

  return router;
}
