import { Router } from 'express';
import { API_VERSION, BRAND, CURRENT_PHASE, SUPPORTED_LANGUAGES } from '../../core/constants';
import type { MongoAtlasAdapter } from '../../db/mongoClient';

export function createHealthRouter(dbAdapter: MongoAtlasAdapter): Router {
  const router = Router();

  router.get('/', (req, res) => {
    res.status(200).json({
      success: true,
      data: {
        status: 'ok',
        service: BRAND.name,
        tagline: BRAND.tagline,
        phase: CURRENT_PHASE,
        apiVersion: API_VERSION,
        requestLanguage: req.language,
        supportedLanguages: SUPPORTED_LANGUAGES,
        uptimeSeconds: Math.floor(process.uptime()),
        timestamp: new Date().toISOString(),
        database: dbAdapter.getStatus(),
      },
    });
  });

  router.get('/ready', (_req, res) => {
    res.status(200).json({
      success: true,
      data: {
        ready: true,
        phase: CURRENT_PHASE,
        database: dbAdapter.getStatus(),
      },
    });
  });

  return router;
}
