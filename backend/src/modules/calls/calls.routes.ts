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
import { CallsController } from './calls.controller';
import { createCallSchema, listCallsQuerySchema } from './calls.schema';

export function createCallsRouter(
  controller: CallsController = new CallsController()
): Router {
  const router = Router();

  router.use(
    '/calls',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE)
  );

  router.post(
    '/calls',
    validateBody(createCallSchema),
    asyncHandler(controller.createCall)
  );

  router.get(
    '/calls',
    validateQuery(listCallsQuerySchema),
    asyncHandler(controller.listCalls)
  );

  router.get(
    '/calls/:id',
    validateParams(uuidParamSchema),
    asyncHandler(controller.getCall)
  );

  return router;
}

export const callsRouter = createCallsRouter();
