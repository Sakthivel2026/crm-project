import { FollowUpStatus } from '@prisma/client';
import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

const booleanQuerySchema = z
  .enum(['true', 'false'])
  .transform((value) => value === 'true');

export const createFollowUpSchema = z.object({
  leadId: uuidSchema,
  customerId: uuidSchema.optional(),
  callLogId: uuidSchema.optional(),
  employeeId: uuidSchema.optional(),
  scheduledAt: z.iso
    .datetime({ message: 'scheduledAt must be a valid ISO-8601 datetime' })
    .transform((value) => new Date(value)),
  notes: z.union([z.string().trim().min(1).max(2000), z.null()]).optional(),
});

export const listFollowUpsQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  status: z.enum(FollowUpStatus).optional(),
  employeeId: uuidSchema.optional(),
  leadId: uuidSchema.optional(),
  customerId: uuidSchema.optional(),
  dateFrom: z.iso
    .datetime()
    .transform((value) => new Date(value))
    .optional(),
  dateTo: z.iso
    .datetime()
    .transform((value) => new Date(value))
    .optional(),
  overdue: booleanQuerySchema.optional(),
});

export const updateFollowUpSchema = z
  .object({
    scheduledAt: z.iso
      .datetime({ message: 'scheduledAt must be a valid ISO-8601 datetime' })
      .transform((value) => new Date(value))
      .optional(),
    status: z.enum(FollowUpStatus).optional(),
    notes: z.union([z.string().trim().min(1).max(2000), z.null()]).optional(),
  })
  .refine(
    (data) =>
      data.scheduledAt !== undefined ||
      data.status !== undefined ||
      data.notes !== undefined,
    {
      message: 'At least one field must be provided for update',
    }
  );

export const updateFollowUpStatusSchema = z.object({
  status: z.enum(FollowUpStatus),
  notes: z.union([z.string().trim().min(1).max(2000), z.null()]).optional(),
  scheduledAt: z.iso
    .datetime({ message: 'scheduledAt must be a valid ISO-8601 datetime' })
    .transform((value) => new Date(value))
    .optional(),
});

export type CreateFollowUpInput = z.infer<typeof createFollowUpSchema>;
export type ListFollowUpsQuery = z.infer<typeof listFollowUpsQuerySchema>;
export type UpdateFollowUpInput = z.infer<typeof updateFollowUpSchema>;
export type UpdateFollowUpStatusInput = z.infer<
  typeof updateFollowUpStatusSchema
>;
