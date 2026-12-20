import { LeadPriority, LeadStatus } from '@prisma/client';
import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

const nullableTrimmed = (max: number, min = 1, minMessage?: string) =>
  z.union([z.string().trim().min(min, minMessage).max(max), z.null()]);

const nullableEmailSchema = z.union([
  z
    .string()
    .trim()
    .toLowerCase()
    .pipe(z.email('Please provide a valid email address')),
  z.null(),
]);

const booleanQuerySchema = z
  .enum(['true', 'false'])
  .transform((value) => value === 'true');

export const createLeadSchema = z.object({
  fullName: z
    .string()
    .trim()
    .min(2, 'Full name must be at least 2 characters')
    .max(120),
  phone: z
    .string()
    .trim()
    .min(6, 'Phone number must be at least 6 characters')
    .max(30),
  companyName: nullableTrimmed(150).optional(),
  email: nullableEmailSchema.optional(),
  source: nullableTrimmed(100).optional(),
  notes: nullableTrimmed(2000).optional(),
  status: z.enum(LeadStatus).optional(),
  priority: z.enum(LeadPriority).optional(),
  customerId: z.union([uuidSchema, z.null()]).optional(),
  assignedToId: z.union([uuidSchema, z.null()]).optional(),
});

export const listLeadsQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  status: z.enum(LeadStatus).optional(),
  priority: z.enum(LeadPriority).optional(),
  assignedToId: uuidSchema.optional(),
  customerId: uuidSchema.optional(),
  unassigned: booleanQuerySchema.optional(),
});

export const listLeadHistoryQuerySchema = paginationQuerySchema;

export const updateLeadSchema = z
  .object({
    fullName: z
      .string()
      .trim()
      .min(2, 'Full name must be at least 2 characters')
      .max(120)
      .optional(),
    phone: z
      .string()
      .trim()
      .min(6, 'Phone number must be at least 6 characters')
      .max(30)
      .optional(),
    companyName: nullableTrimmed(150).optional(),
    email: nullableEmailSchema.optional(),
    source: nullableTrimmed(100).optional(),
    notes: nullableTrimmed(2000).optional(),
    status: z.enum(LeadStatus).optional(),
    priority: z.enum(LeadPriority).optional(),
    customerId: z.union([uuidSchema, z.null()]).optional(),
    lastContactedAt: z
      .union([
        z.iso.datetime().transform((value) => new Date(value)),
        z.null(),
      ])
      .optional(),
  })
  .refine(
    (data) =>
      data.fullName !== undefined ||
      data.phone !== undefined ||
      data.companyName !== undefined ||
      data.email !== undefined ||
      data.source !== undefined ||
      data.notes !== undefined ||
      data.status !== undefined ||
      data.priority !== undefined ||
      data.customerId !== undefined ||
      data.lastContactedAt !== undefined,
    {
      message: 'At least one field must be provided for update',
    }
  );

export const assignLeadSchema = z.object({
  employeeId: uuidSchema,
  note: z.string().trim().min(1).max(500).optional(),
});

export const bulkAssignLeadsSchema = z.object({
  leadIds: z
    .array(uuidSchema)
    .min(1, 'At least one lead ID is required')
    .max(100, 'Cannot bulk-assign more than 100 leads at once'),
  employeeId: uuidSchema,
  note: z.string().trim().min(1).max(500).optional(),
});

export type CreateLeadInput = z.infer<typeof createLeadSchema>;
export type ListLeadsQuery = z.infer<typeof listLeadsQuerySchema>;
export type ListLeadHistoryQuery = z.infer<typeof listLeadHistoryQuerySchema>;
export type UpdateLeadInput = z.infer<typeof updateLeadSchema>;
export type AssignLeadInput = z.infer<typeof assignLeadSchema>;
export type BulkAssignLeadsInput = z.infer<typeof bulkAssignLeadsSchema>;
