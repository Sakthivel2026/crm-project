import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

const ratingBodySchema = z
  .number()
  .int('Rating must be an integer between 1 and 5')
  .min(1, 'Rating must be at least 1')
  .max(5, 'Rating must not exceed 5');

const ratingQuerySchema = z.coerce
  .number()
  .int('Rating must be an integer')
  .min(1, 'Rating must be at least 1')
  .max(5, 'Rating must not exceed 5');

export const createReviewSchema = z.object({
  employeeId: uuidSchema,
  customerId: z.union([uuidSchema, z.null()]).optional(),
  leadId: z.union([uuidSchema, z.null()]).optional(),
  callLogId: z.union([uuidSchema, z.null()]).optional(),
  rating: ratingBodySchema,
  comment: z.union([z.string().trim().min(1).max(2000), z.null()]).optional(),
});

export const listReviewsQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  employeeId: uuidSchema.optional(),
  customerId: uuidSchema.optional(),
  leadId: uuidSchema.optional(),
  callLogId: uuidSchema.optional(),
  rating: ratingQuerySchema.optional(),
  minRating: ratingQuerySchema.optional(),
  maxRating: ratingQuerySchema.optional(),
});

export const updateReviewSchema = z
  .object({
    rating: ratingBodySchema.optional(),
    comment: z.union([z.string().trim().min(1).max(2000), z.null()]).optional(),
  })
  .refine(
    (data) => data.rating !== undefined || data.comment !== undefined,
    {
      message: 'At least one field (rating or comment) must be provided',
    }
  );

export type CreateReviewInput = z.infer<typeof createReviewSchema>;
export type ListReviewsQuery = z.infer<typeof listReviewsQuerySchema>;
export type UpdateReviewInput = z.infer<typeof updateReviewSchema>;
