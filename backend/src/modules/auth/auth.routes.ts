import { UserRole } from '@prisma/client';
import { Router } from 'express';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import {
  authRateLimiter,
  passwordResetRateLimiter,
} from '../../middleware/rateLimit.middleware';
import { validateBody } from '../../middleware/validate.middleware';
import { asyncHandler } from '../../utils/asyncHandler';
import { AuthController } from './auth.controller';
import {
  changePasswordSchema,
  createEmployeeSchema,
  forgotPasswordSchema,
  loginSchema,
  logoutSchema,
  refreshSchema,
  resetPasswordSchema,
  updateProfileSchema,
} from './auth.schema';

export interface AuthRouterOptions {
  controller?: AuthController;
  disableRateLimit?: boolean;
}

export function createAuthRouter(options: AuthRouterOptions = {}): Router {
  const router = Router();
  const controller = options.controller ?? new AuthController();
  const passThrough = (
    _req: Parameters<typeof authRateLimiter>[0],
    _res: Parameters<typeof authRateLimiter>[1],
    next: Parameters<typeof authRateLimiter>[2]
  ) => next();

  const authLimiter = options.disableRateLimit ? passThrough : authRateLimiter;
  const resetLimiter = options.disableRateLimit
    ? passThrough
    : passwordResetRateLimiter;

  router.post(
    '/auth/login',
    authLimiter,
    validateBody(loginSchema),
    asyncHandler(controller.login)
  );

  router.post(
    '/auth/refresh',
    authLimiter,
    validateBody(refreshSchema),
    asyncHandler(controller.refresh)
  );

  router.post(
    '/auth/logout',
    validateBody(logoutSchema),
    asyncHandler(controller.logout)
  );

  router.post(
    '/auth/logout-all',
    authenticate,
    asyncHandler(controller.logoutAll)
  );

  router.get('/auth/me', authenticate, asyncHandler(controller.me));

  router.patch(
    '/auth/me',
    authenticate,
    validateBody(updateProfileSchema),
    asyncHandler(controller.updateMe)
  );

  router.post(
    '/auth/forgot-password',
    resetLimiter,
    validateBody(forgotPasswordSchema),
    asyncHandler(controller.forgotPassword)
  );

  router.post(
    '/auth/reset-password',
    resetLimiter,
    validateBody(resetPasswordSchema),
    asyncHandler(controller.resetPassword)
  );

  router.post(
    '/auth/change-password',
    authenticate,
    validateBody(changePasswordSchema),
    asyncHandler(controller.changePassword)
  );

  router.post(
    '/admin/employees',
    authenticate,
    authorizeRoles(UserRole.ADMIN),
    validateBody(createEmployeeSchema),
    asyncHandler(controller.createEmployee)
  );

  return router;
}

export const authRouter = createAuthRouter();
