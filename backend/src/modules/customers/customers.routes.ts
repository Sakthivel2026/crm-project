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
import { CustomersController } from './customers.controller';
import {
  createCustomerSchema,
  listCustomersQuerySchema,
  updateCustomerSchema,
} from './customers.schema';

export function createCustomersRouter(
  controller: CustomersController = new CustomersController()
): Router {
  const router = Router();

  router.use(
    '/customers',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE)
  );

  router.post(
    '/customers',
    validateBody(createCustomerSchema),
    asyncHandler(controller.createCustomer)
  );

  router.get(
    '/customers',
    validateQuery(listCustomersQuerySchema),
    asyncHandler(controller.listCustomers)
  );

  router.get(
    '/customers/:id',
    validateParams(uuidParamSchema),
    asyncHandler(controller.getCustomer)
  );

  router.patch(
    '/customers/:id',
    validateParams(uuidParamSchema),
    validateBody(updateCustomerSchema),
    asyncHandler(controller.updateCustomer)
  );

  router.get(
    '/customers/:id/history',
    validateParams(uuidParamSchema),
    asyncHandler(controller.getCustomerHistory)
  );

  return router;
}

export const customersRouter = createCustomersRouter();
