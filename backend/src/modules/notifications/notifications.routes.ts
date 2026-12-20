import { UserRole } from '@prisma/client';
import { Router } from 'express';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import {
  validateParams,
  validateQuery,
} from '../../middleware/validate.middleware';
import { asyncHandler } from '../../utils/asyncHandler';
import { uuidParamSchema } from '../../utils/validation';
import { NotificationsController } from './notifications.controller';
import {
  listNotificationsQuerySchema,
  unreadCountQuerySchema,
} from './notifications.schema';

export function createNotificationsRouter(
  controller: NotificationsController = new NotificationsController()
): Router {
  const router = Router();

  router.use(
    '/notifications',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE)
  );

  router.get(
    '/notifications',
    validateQuery(listNotificationsQuerySchema),
    asyncHandler(controller.listNotifications)
  );

  router.get(
    '/notifications/unread-count',
    validateQuery(unreadCountQuerySchema),
    asyncHandler(controller.getUnreadCount)
  );

  router.patch(
    '/notifications/read-all',
    asyncHandler(controller.markAllAsRead)
  );

  router.patch(
    '/notifications/:id/read',
    validateParams(uuidParamSchema),
    asyncHandler(controller.markAsRead)
  );

  return router;
}

export const notificationsRouter = createNotificationsRouter();
