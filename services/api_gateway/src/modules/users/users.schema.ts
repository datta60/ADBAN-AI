import { z } from 'zod';
import { SUPPORTED_LANGUAGES } from '../../core/constants';

export const UpdateProfileSchema = z
  .object({
    displayName: z.string().trim().min(2).max(60).optional(),
    preferences: z
      .object({
        language: z.enum(SUPPORTED_LANGUAGES).optional(),
        theme: z.enum(['dark', 'light', 'system']).optional(),
        proactivityLevel: z.enum(['off', 'balanced', 'proactive']).optional(),
        banglishResponseMode: z.enum(['bangla_script', 'match_user']).optional(),
      })
      .optional(),
  })
  .refine(
    (data) => data.displayName !== undefined || data.preferences !== undefined,
    { message: 'At least one profile field or preference must be provided.' },
  );

export const ChangePasswordSchema = z.object({
  currentPassword: z.string().min(1).max(128),
  newPassword: z
    .string()
    .min(8, 'Password must be at least 8 characters long.')
    .max(128, 'Password must not exceed 128 characters.')
    .regex(/[A-Za-z]/, 'Password must contain at least one letter.')
    .regex(/[0-9]/, 'Password must contain at least one number.'),
});
