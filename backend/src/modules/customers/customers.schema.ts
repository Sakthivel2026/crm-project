import { z } from 'zod';
import { paginationQuerySchema } from '../../utils/validation';

const nullableTrimmed = (max: number, min = 1, minMessage?: string) =>
  z.union([
    z
      .string()
      .trim()
      .min(min, minMessage)
      .max(max),
    z.null(),
  ]);

const nullableEmailSchema = z.union([
  z
    .string()
    .trim()
    .toLowerCase()
    .pipe(z.email('Please provide a valid email address')),
  z.null(),
]);

export const createCustomerSchema = z.object({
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
  alternatePhone: nullableTrimmed(
    30,
    6,
    'Alternate phone must be at least 6 characters'
  ).optional(),
  address: nullableTrimmed(300).optional(),
  city: nullableTrimmed(100).optional(),
  notes: nullableTrimmed(2000).optional(),
});

export const listCustomersQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  city: z.string().trim().min(1).max(100).optional(),
});

export const updateCustomerSchema = z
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
    alternatePhone: nullableTrimmed(
      30,
      6,
      'Alternate phone must be at least 6 characters'
    ).optional(),
    address: nullableTrimmed(300).optional(),
    city: nullableTrimmed(100).optional(),
    notes: nullableTrimmed(2000).optional(),
  })
  .refine(
    (data) =>
      data.fullName !== undefined ||
      data.phone !== undefined ||
      data.companyName !== undefined ||
      data.email !== undefined ||
      data.alternatePhone !== undefined ||
      data.address !== undefined ||
      data.city !== undefined ||
      data.notes !== undefined,
    {
      message: 'At least one field must be provided for update',
    }
  );

export type CreateCustomerInput = z.infer<typeof createCustomerSchema>;
export type ListCustomersQuery = z.infer<typeof listCustomersQuerySchema>;
export type UpdateCustomerInput = z.infer<typeof updateCustomerSchema>;
