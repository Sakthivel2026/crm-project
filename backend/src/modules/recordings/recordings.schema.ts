import { z } from 'zod';
import { paginationQuerySchema, uuidSchema } from '../../utils/validation';

export const uploadRecordingBodySchema = z.object({
  durationSeconds: z.coerce
    .number()
    .int('Duration must be an integer')
    .min(0, 'Duration cannot be negative')
    .max(86400, 'Duration cannot exceed 86400 seconds')
    .optional(),
});

export const listRecordingsQuerySchema = paginationQuerySchema.extend({
  search: z.string().trim().min(1).max(120).optional(),
  callLogId: uuidSchema.optional(),
  leadId: uuidSchema.optional(),
  employeeId: uuidSchema.optional(),
  mimeType: z.string().trim().min(1).max(100).optional(),
});

export type UploadRecordingBodyInput = z.infer<typeof uploadRecordingBodySchema>;
export type ListRecordingsQuery = z.infer<typeof listRecordingsQuerySchema>;
