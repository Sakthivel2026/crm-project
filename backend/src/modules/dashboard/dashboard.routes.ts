import { UserRole } from '@prisma/client';
import { Router } from 'express';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import { validateQuery } from '../../middleware/validate.middleware';
import { asyncHandler } from '../../utils/asyncHandler';
import { DashboardController } from './dashboard.controller';
import { dashboardQuerySchema } from './dashboard.schema';

export function createDashboardRouter(
  controller: DashboardController = new DashboardController()
): Router {
  const router = Router();

  router.get(
    '/dashboard',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateQuery(dashboardQuerySchema),
    asyncHandler(controller.getDashboard)
  );

  return router;
}

export const dashboardRouter = createDashboardRouter();
