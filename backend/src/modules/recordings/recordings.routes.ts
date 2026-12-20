import { UserRole } from '@prisma/client';
import { Router } from 'express';
import { authenticate, authorizeRoles } from '../../middleware/auth.middleware';
import {
  validateParams,
  validateQuery,
} from '../../middleware/validate.middleware';
import { asyncHandler } from '../../utils/asyncHandler';
import { uuidParamSchema } from '../../utils/validation';
import { RecordingsController } from './recordings.controller';
import { listRecordingsQuerySchema } from './recordings.schema';
import { uploadRecordingMiddleware } from './recordings.upload';

export function createRecordingsRouter(
  controller: RecordingsController = new RecordingsController()
): Router {
  const router = Router();

  router.post(
    '/calls/:id/recording',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    asyncHandler(controller.verifyUploadAccess),
    uploadRecordingMiddleware,
    asyncHandler(controller.uploadRecording)
  );

  router.get(
    '/recordings',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateQuery(listRecordingsQuerySchema),
    asyncHandler(controller.listRecordings)
  );

  router.get(
    '/recordings/:id/stream',
    authenticate,
    authorizeRoles(UserRole.ADMIN, UserRole.EMPLOYEE),
    validateParams(uuidParamSchema),
    asyncHandler(controller.streamRecording)
  );

  router.delete(
    '/admin/recordings/:id',
    authenticate,
    authorizeRoles(UserRole.ADMIN),
    validateParams(uuidParamSchema),
    asyncHandler(controller.deleteRecording)
  );

  return router;
}

export const recordingsRouter = createRecordingsRouter();
