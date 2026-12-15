import { z } from 'zod';
import { API_VERSION, SUPPORTED_LANGUAGES } from '../core/constants';

export const EnvSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().min(1).max(65535).default(4000),
  HOST: z.string().trim().min(1).default('127.0.0.1'),
  LOG_LEVEL: z.enum(['debug', 'info', 'warn', 'error']).default('info'),
  CORS_ORIGIN: z
    .string()
    .default('http://localhost:3000,http://localhost:8080')
    .transform((val) =>
      val
        .split(',')
        .map((origin) => origin.trim())
        .filter(Boolean),
    ),
  DEFAULT_LANGUAGE: z.enum(SUPPORTED_LANGUAGES).default('en'),
  API_VERSION: z.literal(API_VERSION).default(API_VERSION),
  MONGODB_URI: z
    .string()
    .trim()
    .optional()
    .transform((val) => (val && val.length > 0 ? val : undefined)),
});

export type AppEnv = z.infer<typeof EnvSchema>;

/**
 * Validates process environment variables at startup using Zod.
 * Throws a descriptive error if required configuration is invalid.
 */
export function parseEnv(rawEnv: Record<string, string | undefined>): AppEnv {
  const result = EnvSchema.safeParse(rawEnv);
  if (!result.success) {
    const formatted = result.error.issues
      .map((issue) => `${issue.path.join('.') || 'env'}: ${issue.message}`)
      .join('; ');
    throw new Error(`Invalid environment configuration: ${formatted}`);
  }
  return result.data;
}
