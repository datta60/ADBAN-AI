import { z } from 'zod';
import { SUPPORTED_LANGUAGES } from '../../core/constants';

export const MemoryObjectIdSchema = z
  .string()
  .regex(/^[0-9a-fA-F]{24}$/, 'Invalid memory ID format.');

export const MemoryCategorySchema = z.enum([
  'profile',
  'preference',
  'routine',
  'project',
  'fact',
]);

export const MemoryStatusQuerySchema = z.enum(['active', 'pending_consent']);

export const ListMemoriesQuerySchema = z.object({
  status: MemoryStatusQuerySchema.optional(),
  category: MemoryCategorySchema.optional(),
  q: z.string().trim().max(100).optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
  cursor: z.coerce.date().optional(),
});

export const CreateMemorySchema = z
  .object({
    category: MemoryCategorySchema.default('fact'),
    content: z.string().trim().min(2).max(500),
    language: z.enum(SUPPORTED_LANGUAGES).optional(),
    isPinned: z.boolean().optional(),
  })
  .strict();

export const UpdateMemorySchema = z
  .object({
    content: z.string().trim().min(2).max(500).optional(),
    category: MemoryCategorySchema.optional(),
    isPinned: z.boolean().optional(),
  })
  .strict()
  .refine(
    (val) =>
      val.content !== undefined ||
      val.category !== undefined ||
      val.isPinned !== undefined,
    { message: 'At least one updatable field is required.' },
  );

export const PinMemorySchema = z
  .object({
    isPinned: z.boolean(),
  })
  .strict();

export const ClearMemoriesQuerySchema = z.object({
  scope: z.enum(['all', 'pending']).default('all'),
});

export const UpdateMemorySettingsSchema = z
  .object({
    memoryEnabled: z.boolean().optional(),
    autoExtractEnabled: z.boolean().optional(),
    askBeforeSavingSensitive: z.boolean().optional(),
    retentionDays: z.number().int().min(1).max(3650).nullable().optional(),
  })
  .strict()
  .refine(
    (val) =>
      val.memoryEnabled !== undefined ||
      val.autoExtractEnabled !== undefined ||
      val.askBeforeSavingSensitive !== undefined ||
      val.retentionDays !== undefined,
    { message: 'At least one memory setting field is required.' },
  );
