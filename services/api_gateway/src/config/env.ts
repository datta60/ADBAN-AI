import { z } from 'zod';
import { API_VERSION, SUPPORTED_LANGUAGES } from '../core/constants';

const DEV_ACCESS_SECRET = 'adban-dev-only-access-secret-change-in-prod-32chars';
const DEV_REFRESH_SECRET = 'adban-dev-only-refresh-secret-change-in-prod-32chars';

export const EnvSchema = z
  .object({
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
    MONGODB_DB_NAME: z.string().trim().min(1).default('adban_ai'),
    JWT_ACCESS_SECRET: z.string().trim().optional(),
    JWT_REFRESH_SECRET: z.string().trim().optional(),
    JWT_ACCESS_TTL: z.string().trim().min(2).default('15m'),
    JWT_REFRESH_TTL: z.string().trim().min(2).default('7d'),
    COOKIE_SECURE: z
      .enum(['true', 'false'])
      .optional()
      .transform((val) => (val === undefined ? undefined : val === 'true')),
    CSRF_COOKIE_NAME: z.string().trim().min(1).default('adban_csrf_token'),
    AI_PROVIDER: z.enum(['mock']).default('mock'),
    VOICE_PROVIDER: z.enum(['device_local', 'mock']).default('device_local'),
  })
  .superRefine((data, ctx) => {
    if (data.NODE_ENV === 'production') {
      if (!data.MONGODB_URI) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['MONGODB_URI'],
          message: 'MONGODB_URI is required in production.',
        });
      }
      if (!data.JWT_ACCESS_SECRET || data.JWT_ACCESS_SECRET.length < 32) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['JWT_ACCESS_SECRET'],
          message: 'JWT_ACCESS_SECRET must be at least 32 characters in production.',
        });
      }
      if (!data.JWT_REFRESH_SECRET || data.JWT_REFRESH_SECRET.length < 32) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['JWT_REFRESH_SECRET'],
          message: 'JWT_REFRESH_SECRET must be at least 32 characters in production.',
        });
      }
    }

    const access = data.JWT_ACCESS_SECRET ?? DEV_ACCESS_SECRET;
    const refresh = data.JWT_REFRESH_SECRET ?? DEV_REFRESH_SECRET;
    if (access.length < 32) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['JWT_ACCESS_SECRET'],
        message: 'JWT_ACCESS_SECRET must be at least 32 characters.',
      });
    }
    if (refresh.length < 32) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['JWT_REFRESH_SECRET'],
        message: 'JWT_REFRESH_SECRET must be at least 32 characters.',
      });
    }
    if (access === refresh) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['JWT_REFRESH_SECRET'],
        message: 'JWT_REFRESH_SECRET must be distinct from JWT_ACCESS_SECRET.',
      });
    }
  })
  .transform((data) => ({
    ...data,
    JWT_ACCESS_SECRET: data.JWT_ACCESS_SECRET ?? DEV_ACCESS_SECRET,
    JWT_REFRESH_SECRET: data.JWT_REFRESH_SECRET ?? DEV_REFRESH_SECRET,
    COOKIE_SECURE: data.COOKIE_SECURE ?? data.NODE_ENV === 'production',
  }));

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
