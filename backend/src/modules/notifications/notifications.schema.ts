import { NotificationType } from '@prisma/client';
import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

const booleanQuerySchema = z
  .enum(['true', 'false'])
  .transform((value) => value === 'true');

export const listNotificationsQuerySchema = paginationQuerySchema.extend({
  isRead: booleanQuerySchema.optional(),
  type: z.enum(NotificationType).optional(),
  search: z.string().trim().min(1).max(120).optional(),
  recipientId: uuidSchema.optional(),
});

export const unreadCountQuerySchema = z.object({
  recipientId: uuidSchema.optional(),
});

export type ListNotificationsQuery = z.infer<
  typeof listNotificationsQuerySchema
>;
export type UnreadCountQuery = z.infer<typeof unreadCountQuerySchema>;
