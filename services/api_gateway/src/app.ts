import cookieParser from 'cookie-parser';
import cors from 'cors';
import express, { type Express } from 'express';
import helmet from 'helmet';
import type { AppEnv } from './config/env';
import type { Logger } from './config/logger';
import { createErrorHandler, notFoundHandler } from './core/errors';
import { MongoAtlasAdapter } from './db/mongoClient';
import { createLanguageGuard } from './middleware/languageGuard';
import { createRequestContextMiddleware } from './middleware/requestContext';
import { createV1Router } from './modules/v1.router';

export interface AppContext {
  app: Express;
  dbAdapter: MongoAtlasAdapter;
}

export function createApp(env: AppEnv, logger: Logger): AppContext {
  const app = express();
  const dbAdapter = new MongoAtlasAdapter(env.MONGODB_URI, env.MONGODB_DB_NAME);

  app.disable('x-powered-by');
  app.use(helmet());
  app.use(
    cors({
      origin: env.CORS_ORIGIN,
      credentials: true,
      methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: [
        'Content-Type',
        'Authorization',
        'X-Request-Id',
        'X-ADBAN-Lang',
        'X-Client-Platform',
        'X-CSRF-Token',
      ],
    }),
  );
  app.use(cookieParser());
  app.use(express.json({ limit: '1mb' }));

  app.use(createLanguageGuard(env.DEFAULT_LANGUAGE));
  app.use(createRequestContextMiddleware(logger));

  app.get('/', (_req, res) => {
    res.status(200).json({
      success: true,
      data: {
        service: 'ADBAN AI API Gateway',
        version: env.API_VERSION,
        health: `/api/${env.API_VERSION}/health`,
      },
    });
  });

  app.use(`/api/${env.API_VERSION}`, createV1Router(env, dbAdapter));

  app.use(notFoundHandler);
  app.use(createErrorHandler(logger));

  return { app, dbAdapter };
}
