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
import { ReviewsController } from './reviews.controller';
import {
  createReviewSchema,
  listReviewsQuerySchema,
  updateReviewSchema,
} from './reviews.schema';

export function createReviewsRouter(
  controller: ReviewsController = new ReviewsController()
): Router {
  const router = Router();

  router.use('/reviews', authenticate);

  router.post(
    '/reviews',
    authorizeRoles(UserRole.ADMIN),
    validateBody(createReviewSchema),
    asyncHandler(controller.createReview)
  );

  router.get(
    '/reviews',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateQuery(listReviewsQuerySchema),
    asyncHandler(controller.listReviews)
  );

  router.get(
    '/reviews/:id',
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    asyncHandler(controller.getReview)
  );

  router.patch(
    '/reviews/:id',
    authorizeRoles(UserRole.ADMIN),
    validateParams(uuidParamSchema),
    validateBody(updateReviewSchema),
    asyncHandler(controller.updateReview)
  );

  router.delete(
    '/reviews/:id',
    authorizeRoles(UserRole.ADMIN),
    validateParams(uuidParamSchema),
    asyncHandler(controller.deleteReview)
  );

  return router;
}

export const reviewsRouter = createReviewsRouter();
