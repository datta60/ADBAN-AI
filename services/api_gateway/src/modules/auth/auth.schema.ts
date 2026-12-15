import { z } from 'zod';
import { SUPPORTED_LANGUAGES } from '../../core/constants';

const passwordSchema = z
  .string()
  .min(8, 'Password must be at least 8 characters long.')
  .max(128, 'Password must not exceed 128 characters.')
  .regex(/[A-Za-z]/, 'Password must contain at least one letter.')
  .regex(/[0-9]/, 'Password must contain at least one number.');

const deviceInfoSchema = z
  .object({
    platform: z.enum(['windows', 'macos', 'android', 'ios', 'web']).optional(),
    deviceName: z.string().trim().max(80).optional(),
  })
  .optional();

export const RegisterSchema = z.object({
  email: z.string().trim().email('Valid email is required.').max(254),
  password: passwordSchema,
  displayName: z.string().trim().min(2).max(60),
  preferredLanguage: z.enum(SUPPORTED_LANGUAGES).default('en'),
  deviceInfo: deviceInfoSchema,
});

export const LoginSchema = z.object({
  email: z.string().trim().email('Valid email is required.'),
  password: z.string().min(1, 'Password is required.').max(128),
  deviceInfo: deviceInfoSchema,
});

export const RefreshSchema = z.object({
  refreshToken: z.string().min(1).optional(),
});

export const LogoutSchema = z.object({
  refreshToken: z.string().min(1).optional(),
});

export type RegisterInput = z.infer<typeof RegisterSchema>;
export type LoginInput = z.infer<typeof LoginSchema>;
