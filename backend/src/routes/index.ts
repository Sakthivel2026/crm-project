import { Router } from 'express';
import { AuthController } from '../modules/auth/auth.controller';
import { authRouter, createAuthRouter } from '../modules/auth/auth.routes';
import { AuthService } from '../modules/auth/auth.service';
import { callsRouter } from '../modules/calls/calls.routes';
import { customersRouter } from '../modules/customers/customers.routes';
import { dashboardRouter } from '../modules/dashboard/dashboard.routes';
import { employeesRouter } from '../modules/employees/employees.routes';
import { followUpsRouter } from '../modules/follow-ups/follow-ups.routes';
import { leadsRouter } from '../modules/leads/leads.routes';
import { notificationsRouter } from '../modules/notifications/notifications.routes';
import { recordingsRouter } from '../modules/recordings/recordings.routes';
import { reviewsRouter } from '../modules/reviews/reviews.routes';
import { tasksRouter } from '../modules/tasks/tasks.routes';
import { healthRouter } from './health.route';

export interface ApiRouterOptions {
  authService?: AuthService;
  disableRateLimit?: boolean;
}

export function createApiV1Router(options: ApiRouterOptions = {}): Router {
  const router = Router();
  router.use(healthRouter);

  if (options.authService || options.disableRateLimit) {
    router.use(
      createAuthRouter({
        controller: options.authService
          ? new AuthController(options.authService)
          : undefined,
        disableRateLimit: options.disableRateLimit,
      })
    );
  } else {
    router.use(authRouter);
  }

  router.use(employeesRouter);
  router.use(customersRouter);
  router.use(leadsRouter);
  router.use(callsRouter);
  router.use(recordingsRouter);
  router.use(followUpsRouter);
  router.use(tasksRouter);
  router.use(reviewsRouter);
  router.use(notificationsRouter);
  router.use(dashboardRouter);

  return router;
}

export const apiV1Router = createApiV1Router();
