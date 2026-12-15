import { Router } from 'express';
import type { AppEnv } from '../../config/env';
import { createRequireAuth } from '../../middleware/requireAuth';
import type { TokenService } from '../auth/token.service';
import { buildVoiceCapabilities } from './voice.factory';

export function createVoiceRouter(
  env: AppEnv,
  tokenService: TokenService,
): Router {
  const router = Router();
  router.use(createRequireAuth(tokenService));

  router.get('/capabilities', (req, res) => {
    const capabilities = buildVoiceCapabilities(env, req.language);
    res.status(200).json({
      success: true,
      data: capabilities,
    });
  });

  return router;
}
