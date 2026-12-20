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
import { FollowUpsController } from './follow-ups.controller';
import {
  createFollowUpSchema,
  listFollowUpsQuerySchema,
  updateFollowUpSchema,
  updateFollowUpStatusSchema,
} from './follow-ups.schema';

export function createFollowUpsRouter(
  controller: FollowUpsController = new FollowUpsController()
): Router {
  const router = Router();

  router.use(
    '/follow-ups',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE)
  );

  router.post(
    '/follow-ups',
    validateBody(createFollowUpSchema),
    asyncHandler(controller.createFollowUp)
  );

  router.get(
    '/follow-ups',
    validateQuery(listFollowUpsQuerySchema),
    asyncHandler(controller.listFollowUps)
  );

  router.get(
    '/follow-ups/:id',
    validateParams(uuidParamSchema),
    asyncHandler(controller.getFollowUp)
  );

  router.patch(
    '/follow-ups/:id',
    validateParams(uuidParamSchema),
    validateBody(updateFollowUpSchema),
    asyncHandler(controller.updateFollowUp)
  );

  router.patch(
    '/follow-ups/:id/status',
    validateParams(uuidParamSchema),
    validateBody(updateFollowUpStatusSchema),
    asyncHandler(controller.updateFollowUpStatus)
  );

  router.delete(
    '/follow-ups/:id',
    validateParams(uuidParamSchema),
    asyncHandler(controller.deleteFollowUp)
  );

  return router;
}

export const followUpsRouter = createFollowUpsRouter();
