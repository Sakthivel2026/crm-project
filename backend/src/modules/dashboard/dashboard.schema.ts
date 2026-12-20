import { z } from 'zod';
import { uuidSchema } from '../../utils/validation';

export const dashboardQuerySchema = z.object({
  employeeId: uuidSchema.optional(),
});

export type DashboardQuery = z.infer<typeof dashboardQuerySchema>;
