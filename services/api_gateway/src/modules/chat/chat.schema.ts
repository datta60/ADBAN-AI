import { ObjectId } from 'mongodb';
import { z } from 'zod';
import { SUPPORTED_LANGUAGES } from '../../core/constants';

export const ObjectIdSchema = z
  .string()
  .trim()
  .refine((val) => ObjectId.isValid(val), 'Invalid resource identifier.');

export const CreateConversationSchema = z.object({
  title: z.string().trim().min(1).max(120).optional(),
  language: z.enum(SUPPORTED_LANGUAGES).optional(),
});

export const ListConversationsQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(50).default(20),
  cursor: z
    .string()
    .datetime()
    .optional()
    .transform((val) => (val ? new Date(val) : undefined)),
  pinned: z
    .enum(['true', 'false'])
    .optional()
    .transform((val) => (val === undefined ? undefined : val === 'true')),
  q: z.string().trim().max(100).optional(),
});

export const GetConversationMessagesQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

export const UpdateConversationSchema = z
  .object({
    title: z.string().trim().min(1).max(120).optional(),
    isPinned: z.boolean().optional(),
  })
  .refine(
    (data) => data.title !== undefined || data.isPinned !== undefined,
    { message: 'Provide title or isPinned to update.' },
  );

export const SendMessageSchema = z.object({
  conversationId: ObjectIdSchema.optional(),
  content: z
    .string()
    .trim()
    .min(1, 'Message content cannot be empty.')
    .max(4000, 'Message content must not exceed 4000 characters.'),
  language: z.enum(SUPPORTED_LANGUAGES).optional(),
  inputMode: z.enum(['text', 'voice']).default('text'),
});
