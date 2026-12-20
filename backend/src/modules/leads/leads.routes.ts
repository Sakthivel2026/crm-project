import { UserRole } from '@prisma/client';
import { Router } from 'express';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import {
  validateBody,
  validateParams,
  validateQuery,
} from '../../middleware/validate.middleware';
import { asyncHandler } from '../../utils/asyncHandler';
import { uuidParamSchema } from '../../utils/validation';
import { LeadsController } from './leads.controller';
import {
  assignLeadSchema,
  bulkAssignLeadsSchema,
  createLeadSchema,
  listLeadHistoryQuerySchema,
  listLeadsQuerySchema,
  updateLeadSchema,
} from './leads.schema';

export function createLeadsRouter(
  controller: LeadsController = new LeadsController()
): Router {
  const router = Router();

  router.use('/leads', authenticate);

  router.post(
    '/leads',
    authorizeRoles(UserRole.ADMIN),
    validateBody(createLeadSchema),
    asyncHandler(controller.createLead)
  );

  router.post(
    '/leads/bulk-assign',
    authorizeRoles(UserRole.ADMIN),
    validateBody(bulkAssignLeadsSchema),
    asyncHandler(controller.bulkAssignLeads)
  );

  router.get(
    '/leads',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateQuery(listLeadsQuerySchema),
    asyncHandler(controller.listLeads)
  );

  router.get(
    '/leads/:id',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    asyncHandler(controller.getLead)
  );

  router.get(
    '/leads/:id/history',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    validateQuery(listLeadHistoryQuerySchema),
    asyncHandler(controller.getLeadHistory)
  );

  router.patch(
    '/leads/:id',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    validateBody(updateLeadSchema),
    asyncHandler(controller.updateLead)
  );

  router.patch(
    '/leads/:id/assign',
    authorizeRoles(UserRole.ADMIN),
    validateParams(uuidParamSchema),
    validateBody(assignLeadSchema),
    asyncHandler(controller.assignLead)
  );

  return router;
}

export const leadsRouter = createLeadsRouter();
