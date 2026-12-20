import { LeadPriority, TaskStatus } from '@prisma/client';
import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

const booleanQuerySchema = z
  .enum(['true', 'false'])
  .transform((value) => value === 'true');

export const createTaskSchema = z.object({
  title: z
    .string()
    .trim()
    .min(2, 'Task title must be at least 2 characters')
    .max(200),
  description: z.union([z.string().trim().min(1).max(2000), z.null()]).optional(),
  status: z.enum(TaskStatus).optional(),
  priority: z.enum(LeadPriority).optional(),
  dueDate: z
    .union([
      z.iso
        .datetime({ message: 'dueDate must be a valid ISO-8601 datetime' })
        .transform((value) => new Date(value)),
      z.null(),
    ])
    .optional(),
  assignedToId: uuidSchema,
  leadId: z.union([uuidSchema, z.null()]).optional(),
  customerId: z.union([uuidSchema, z.null()]).optional(),
});

export const listTasksQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  status: z.enum(TaskStatus).optional(),
  priority: z.enum(LeadPriority).optional(),
  assignedToId: uuidSchema.optional(),
  leadId: uuidSchema.optional(),
  customerId: uuidSchema.optional(),
  dueFrom: z.iso
    .datetime()
    .transform((value) => new Date(value))
    .optional(),
  dueTo: z.iso
    .datetime()
    .transform((value) => new Date(value))
    .optional(),
  overdue: booleanQuerySchema.optional(),
});

export const updateTaskSchema = z
  .object({
    title: z
      .string()
      .trim()
      .min(2, 'Task title must be at least 2 characters')
      .max(200)
      .optional(),
    description: z
      .union([z.string().trim().min(1).max(2000), z.null()])
      .optional(),
    status: z.enum(TaskStatus).optional(),
    priority: z.enum(LeadPriority).optional(),
    dueDate: z
      .union([
        z.iso
          .datetime({ message: 'dueDate must be a valid ISO-8601 datetime' })
          .transform((value) => new Date(value)),
        z.null(),
      ])
      .optional(),
    assignedToId: uuidSchema.optional(),
    leadId: z.union([uuidSchema, z.null()]).optional(),
    customerId: z.union([uuidSchema, z.null()]).optional(),
  })
  .refine(
    (data) =>
      data.title !== undefined ||
      data.description !== undefined ||
      data.status !== undefined ||
      data.priority !== undefined ||
      data.dueDate !== undefined ||
      data.assignedToId !== undefined ||
      data.leadId !== undefined ||
      data.customerId !== undefined,
    {
      message: 'At least one field must be provided for update',
    }
  );

export const updateTaskStatusSchema = z.object({
  status: z.enum(TaskStatus),
});

export type CreateTaskInput = z.infer<typeof createTaskSchema>;
export type ListTasksQuery = z.infer<typeof listTasksQuerySchema>;
export type UpdateTaskInput = z.infer<typeof updateTaskSchema>;
export type UpdateTaskStatusInput = z.infer<typeof updateTaskStatusSchema>;
