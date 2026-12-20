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
import { TasksController } from './tasks.controller';
import {
  createTaskSchema,
  listTasksQuerySchema,
  updateTaskSchema,
  updateTaskStatusSchema,
} from './tasks.schema';

export function createTasksRouter(
  controller: TasksController = new TasksController()
): Router {
  const router = Router();

  router.use('/tasks', authenticate);

  router.post(
    '/tasks',
    authorizeRoles(UserRole.ADMIN),
    validateBody(createTaskSchema),
    asyncHandler(controller.createTask)
  );

  router.get(
    '/tasks',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateQuery(listTasksQuerySchema),
    asyncHandler(controller.listTasks)
  );

  router.get(
    '/tasks/:id',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    asyncHandler(controller.getTask)
  );

  router.patch(
    '/tasks/:id',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    validateBody(updateTaskSchema),
    asyncHandler(controller.updateTask)
  );

  router.patch(
    '/tasks/:id/status',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    validateBody(updateTaskStatusSchema),
    asyncHandler(controller.updateTaskStatus)
  );

  router.delete(
    '/tasks/:id',
    authorizeRoles(UserRole.ADMIN),
    validateParams(uuidParamSchema),
    asyncHandler(controller.deleteTask)
  );

  return router;
}

export const tasksRouter = createTasksRouter();
