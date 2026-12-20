import fs from 'fs';
import { UserRole } from '@prisma/client';
import {
  normalizeMimeType,
  resolveRecordingFilePath,
  safeUnlinkFile,
  sanitizeOriginalFileName,
} from '../../config/storage';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { CallRecordingMetadata } from '../calls/calls.types';
import { RecordingsRepository } from './recordings.repository';
import {
  ListRecordingsQuery,
  UploadRecordingBodyInput,
} from './recordings.schema';
import {
  DeletedRecordingResult,
  PaginatedRecordingsResult,
  StreamableRecordingInfo,
} from './recordings.types';

export class RecordingsService {
  constructor(
    private readonly repository: RecordingsRepository = new RecordingsRepository()
  ) {}

  async assertCanUploadForCall(
    callLogId: string,
    actor: AuthenticatedUser
  ): Promise<void> {
    return this.repository.assertCanUploadForCall(callLogId, actor);
  }

  async attachRecordingToCall(
    callLogId: string,
    file: Express.Multer.File,
    body: UploadRecordingBodyInput,
    actor: AuthenticatedUser
  ): Promise<CallRecordingMetadata> {
    const filePath = file.path;

    try {
      return await this.repository.createRecording({
        callLogId,
        uploadedById: actor.id,
        fileName: file.filename,
        originalName: sanitizeOriginalFileName(file.originalname),
        mimeType: normalizeMimeType(file.mimetype),
        sizeBytes: file.size,
        durationSeconds: body.durationSeconds,
        actor,
      });
    } catch (error) {
      await safeUnlinkFile(filePath);
      throw error;
    }
  }

  async listRecordings(
    query: ListRecordingsQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedRecordingsResult> {
    let effectiveEmployeeId = query.employeeId;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.employeeId !== undefined &&
        query.employeeId !== actor.id
      ) {
        throw new AppError(
          'Employees can only view recordings for their own calls',
          403,
          'FORBIDDEN'
        );
      }
      effectiveEmployeeId = actor.id;
    }

    return this.repository.findRecordings({
      page: query.page,
      limit: query.limit,
      search: query.search,
      callLogId: query.callLogId,
      leadId: query.leadId,
      employeeId: effectiveEmployeeId,
      mimeType: query.mimeType,
    });
  }

  async prepareStream(
    recordingId: string,
    actor: AuthenticatedUser
  ): Promise<{
    recording: StreamableRecordingInfo;
    filePath: string;
    totalBytes: number;
  }> {
    const recording = await this.repository.findStreamableRecordingById(
      recordingId,
      actor
    );
    const filePath = resolveRecordingFilePath(recording.fileName);

    let stats: fs.Stats;
    try {
      stats = await fs.promises.stat(filePath);
    } catch (error) {
      const err = error as NodeJS.ErrnoException;
      if (err.code === 'ENOENT') {
        throw new AppError(
          'Recording audio file could not be found on server storage',
          404,
          'RECORDING_FILE_NOT_FOUND'
        );
      }
      throw error;
    }

    if (!stats.isFile()) {
      throw new AppError(
        'Recording audio file is invalid',
        404,
        'RECORDING_FILE_NOT_FOUND'
      );
    }

    return {
      recording,
      filePath,
      totalBytes: stats.size,
    };
  }

  async deleteRecording(id: string): Promise<DeletedRecordingResult> {
    return this.repository.deleteRecordingById(id);
  }
}
