import { Router } from 'express';
import { createRequireAuth } from '../../middleware/requireAuth';
import type { TokenService } from '../auth/token.service';
import {
  CreateConversationSchema,
  GetConversationMessagesQuerySchema,
  ListConversationsQuerySchema,
  ObjectIdSchema,
  UpdateConversationSchema,
} from './chat.schema';
import type { ChatService } from './chat.service';

export function createConversationsRouter(
  chatService: ChatService,
  tokenService: TokenService,
): Router {
  const router = Router();
  router.use(createRequireAuth(tokenService));

  router.get('/', async (req, res, next) => {
    try {
      const query = ListConversationsQuerySchema.parse(req.query);
      const data = await chatService.listConversations({
        userId: req.user!.id,
        limit: query.limit,
        cursor: query.cursor,
        pinnedOnly: query.pinned,
        query: query.q,
      });
      res.status(200).json({ success: true, data });
    } catch (error) {
      next(error);
    }
  });

  router.post('/', async (req, res, next) => {
    try {
      const body = CreateConversationSchema.parse(req.body ?? {});
      const conversation = await chatService.createConversation({
        userId: req.user!.id,
        title: body.title,
        language: body.language ?? req.language,
      });
      res.status(201).json({ success: true, data: { conversation } });
    } catch (error) {
      next(error);
    }
  });

  router.get('/:id', async (req, res, next) => {
    try {
      const id = ObjectIdSchema.parse(req.params.id);
      const query = GetConversationMessagesQuerySchema.parse(req.query);
      const data = await chatService.getConversationWithMessages({
        conversationId: id,
        userId: req.user!.id,
        limit: query.limit,
      });
      res.status(200).json({ success: true, data });
    } catch (error) {
      next(error);
    }
  });

  router.patch('/:id', async (req, res, next) => {
    try {
      const id = ObjectIdSchema.parse(req.params.id);
      const body = UpdateConversationSchema.parse(req.body);
      const conversation = await chatService.updateConversation({
        conversationId: id,
        userId: req.user!.id,
        title: body.title,
        isPinned: body.isPinned,
      });
      res.status(200).json({ success: true, data: { conversation } });
    } catch (error) {
      next(error);
    }
  });

  router.delete('/:id', async (req, res, next) => {
    try {
      const id = ObjectIdSchema.parse(req.params.id);
      await chatService.deleteConversation({
        conversationId: id,
        userId: req.user!.id,
      });
      res.status(200).json({ success: true, data: { deleted: true, id } });
    } catch (error) {
      next(error);
    }
  });

  return router;
}
