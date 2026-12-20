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
import { EmployeesController } from './employees.controller';
import {
  listEmployeesQuerySchema,
  updateEmployeeSchema,
  updateEmployeeStatusSchema,
} from './employees.schema';

export function createEmployeesRouter(
  controller: EmployeesController = new EmployeesController()
): Router {
  const router = Router();

  router.use(
    '/admin/employees',
    authenticate,
    authorizeRoles(UserRole.ADMIN)
  );

  router.get(
    '/admin/employees',
    validateQuery(listEmployeesQuerySchema),
    asyncHandler(controller.listEmployees)
  );

  router.get(
    '/admin/employees/:id',
    validateParams(uuidParamSchema),
    asyncHandler(controller.getEmployee)
  );

  router.patch(
    '/admin/employees/:id',
    validateParams(uuidParamSchema),
    validateBody(updateEmployeeSchema),
    asyncHandler(controller.updateEmployee)
  );

  router.patch(
    '/admin/employees/:id/status',
    validateParams(uuidParamSchema),
    validateBody(updateEmployeeStatusSchema),
    asyncHandler(controller.updateEmployeeStatus)
  );

  return router;
}

export const employeesRouter = createEmployeesRouter();
