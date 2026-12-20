import { z } from 'zod';
import { paginationQuerySchema } from '../../utils/validation';

const booleanQuerySchema = z
  .enum(['true', 'false'])
  .transform((value) => value === 'true');

export const listEmployeesQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  isActive: booleanQuerySchema.optional(),
});

export const updateEmployeeSchema = z
  .object({
    fullName: z
      .string()
      .trim()
      .min(2, 'Full name must be at least 2 characters')
      .max(120)
      .optional(),
    email: z
      .string()
      .trim()
      .toLowerCase()
      .pipe(z.email('Please provide a valid email address'))
      .optional(),
    phone: z
      .union([
        z.string().trim().min(6, 'Phone must be at least 6 characters').max(30),
        z.null(),
      ])
      .optional(),
    isActive: z.boolean().optional(),
  })
  .refine(
    (data) =>
      data.fullName !== undefined ||
      data.email !== undefined ||
      data.phone !== undefined ||
      data.isActive !== undefined,
    {
      message: 'At least one field must be provided for update',
    }
  );

export const updateEmployeeStatusSchema = z.object({
  isActive: z.boolean(),
});

export type ListEmployeesQuery = z.infer<typeof listEmployeesQuerySchema>;
export type UpdateEmployeeInput = z.infer<typeof updateEmployeeSchema>;
export type UpdateEmployeeStatusInput = z.infer<typeof updateEmployeeStatusSchema>;
