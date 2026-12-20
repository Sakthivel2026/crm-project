import { z } from 'zod';

export const uuidSchema = z.uuid('Invalid UUID identifier');

export const uuidParamSchema = z.object({
  id: uuidSchema,
});

export function createIdParamSchema<K extends string>(paramName: K) {
  return z.object({
    [paramName]: uuidSchema,
  } as Record<K, typeof uuidSchema>);
}

export const paginationQuerySchema = z.object({
  page: z.coerce
    .number()
    .int('Page must be an integer')
    .min(1, 'Page must be at least 1')
    .default(1),
  limit: z.coerce
    .number()
    .int('Limit must be an integer')
    .min(1, 'Limit must be at least 1')
    .max(100, 'Limit must not exceed 100')
    .default(20),
});

export type UuidParam = z.infer<typeof uuidParamSchema>;
export type PaginationQuery = z.infer<typeof paginationQuerySchema>;
