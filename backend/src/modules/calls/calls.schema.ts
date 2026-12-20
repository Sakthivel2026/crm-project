import { CallOutcome } from '@prisma/client';
import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

const booleanQuerySchema = z
  .enum(['true', 'false'])
  .transform((value) => value === 'true');

export const createCallSchema = z
  .object({
    phoneNumber: z
      .string()
      .trim()
      .min(6, 'Phone number must be at least 6 characters')
      .max(30)
      .optional(),
    outcome: z.enum(CallOutcome),
    durationSeconds: z.coerce
      .number()
      .int('Duration must be an integer')
      .min(0, 'Duration cannot be negative')
      .max(86400, 'Duration cannot exceed 86400 seconds')
      .default(0),
    notes: z
      .union([z.string().trim().min(1).max(2000), z.null()])
      .optional(),
    calledAt: z.iso
      .datetime()
      .transform((value) => new Date(value))
      .optional(),
    leadId: uuidSchema.optional(),
    customerId: uuidSchema.optional(),
    employeeId: uuidSchema.optional(),
  })
  .refine(
    (data) =>
      data.phoneNumber !== undefined ||
      data.leadId !== undefined ||
      data.customerId !== undefined,
    {
      message: 'Either phoneNumber, leadId, or customerId must be provided',
    }
  );

export const listCallsQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  outcome: z.enum(CallOutcome).optional(),
  employeeId: uuidSchema.optional(),
  leadId: uuidSchema.optional(),
  customerId: uuidSchema.optional(),
  hasRecording: booleanQuerySchema.optional(),
  dateFrom: z.iso
    .datetime()
    .transform((value) => new Date(value))
    .optional(),
  dateTo: z.iso
    .datetime()
    .transform((value) => new Date(value))
    .optional(),
});

export type CreateCallInput = z.infer<typeof createCallSchema>;
export type ListCallsQuery = z.infer<typeof listCallsQuerySchema>;
