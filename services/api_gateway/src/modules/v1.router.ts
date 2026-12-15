import { Router } from 'express';
import type { AppEnv } from '../config/env';
import { NotImplementedPhaseError } from '../core/errors';
import type { MongoAtlasAdapter } from '../db/mongoClient';
import { createAIProvider } from './ai/ai.factory';
import { createAuthRouter } from './auth/auth.router';
import { AuthService } from './auth/auth.service';
import { PasswordService } from './auth/password.service';
import { TokenService } from './auth/token.service';
import { createChatRouter } from './chat/chat.router';
import { ChatService } from './chat/chat.service';
import { createConversationsRouter } from './chat/conversations.router';
import { createHealthRouter } from './health/health.router';
import { createMemoryRouter } from './memory/memory.router';
import { MemoryService } from './memory/memory.service';
import { createMetaRouter } from './meta/meta.router';
import { createUsersRouter } from './users/users.router';
import { createVoiceRouter } from './voice/voice.router';

const FUTURE_MODULES: Array<{ path: string; name: string; phase: number }> = [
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
  const aiProvider = createAIProvider(env);
  const chatService = new ChatService(dbAdapter, aiProvider);
  const memoryService = new MemoryService(dbAdapter);

  router.use('/health', createHealthRouter(dbAdapter));
  router.use('/meta', createMetaRouter());
  router.use('/auth', createAuthRouter(env, authService, tokenService));
  router.use('/users', createUsersRouter(dbAdapter, tokenService, passwordService));
  router.use('/conversations', createConversationsRouter(chatService, tokenService));
  router.use('/chat', createChatRouter(env, chatService, tokenService));
  router.use('/voice', createVoiceRouter(env, tokenService));
  router.use('/memories', createMemoryRouter(env, memoryService, tokenService));

  for (const mod of FUTURE_MODULES) {
    router.use(mod.path, (_req, _res, next) => {
      next(new NotImplementedPhaseError(mod.name, mod.phase));
    });
  }

  return router;
}
