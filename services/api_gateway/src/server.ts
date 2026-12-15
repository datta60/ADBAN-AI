import 'dotenv/config';
import { createApp } from './app';
import { parseEnv } from './config/env';
import { createLogger } from './config/logger';

async function bootstrap(): Promise<void> {
  const env = parseEnv(process.env);
  const logger = createLogger(env.LOG_LEVEL);
  const { app, dbAdapter } = createApp(env, logger);

  await dbAdapter.initialize();

  const server = app.listen(env.PORT, env.HOST, () => {
    logger.info('ADBAN AI API Gateway listening', {
      host: env.HOST,
      port: env.PORT,
      env: env.NODE_ENV,
      apiVersion: env.API_VERSION,
    });
  });

  const shutdown = (signal: string) => {
    logger.info('Shutting down API Gateway', { signal });
    server.close(async () => {
      await dbAdapter.close();
      process.exit(0);
    });
  };

  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}

void bootstrap();
