import { Prisma, UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { resolveRecordingFilePath, safeUnlinkFile } from '../../config/storage';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  mapRecordingMetadata,
  recordingMetadataSelect,
} from '../calls/calls.repository';
import { CallRecordingMetadata } from '../calls/calls.types';
import {
  DeletedRecordingResult,
  PaginatedRecordingsResult,
  RecordingWithCallRecord,
  StreamableRecordingInfo,
} from './recordings.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

const recordingWithCallSelect = {
  ...recordingMetadataSelect,
  callLog: {
    select: {
      id: true,
      employeeId: true,
      leadId: true,
      customerId: true,
      phoneNumber: true,
      outcome: true,
      durationSeconds: true,
      calledAt: true,
      employee: { select: safeUserSelect },
      lead: {
        select: {
          id: true,
          fullName: true,
          phone: true,
          status: true,
          priority: true,
        },
      },
      customer: {
        select: {
          id: true,
          fullName: true,
          companyName: true,
          phone: true,
        },
      },
    },
  },
} as const;

type SelectedRecordingWithCall = Prisma.CallRecordingGetPayload<{
  select: typeof recordingWithCallSelect;
}>;

function mapRecordingWithCall(
  row: SelectedRecordingWithCall
): RecordingWithCallRecord {
  const { callLog, ...metaRow } = row;
  return {
    ...mapRecordingMetadata(metaRow),
    callLog,
  };
}

export class RecordingsRepository {
  async assertCanUploadForCall(
    callLogId: string,
    actor: AuthenticatedUser
  ): Promise<void> {
    const call = await prisma.callLog.findUnique({
      where: { id: callLogId },
      select: {
        id: true,
        employeeId: true,
        recording: { select: { id: true } },
      },
    });

    if (!call) {
      throw new AppError('Call log not found', 404, 'CALL_NOT_FOUND');
    }

    if (actor.role === UserRole.EMPLOYEE && call.employeeId !== actor.id) {
      throw new AppError(
        'You can only upload recordings for your own calls',
        403,
        'FORBIDDEN'
      );
    }

    if (call.recording) {
      throw new AppError(
        'A recording already exists for this call log',
        409,
        'RECORDING_ALREADY_EXISTS'
      );
    }
  }

  async createRecording(data: {
    callLogId: string;
    uploadedById: string;
    fileName: string;
    originalName: string;
    mimeType: string;
    sizeBytes: number;
    durationSeconds?: number;
    actor: AuthenticatedUser;
  }): Promise<CallRecordingMetadata> {
    const created = await prisma.$transaction(async (tx) => {
      const call = await tx.callLog.findUnique({
        where: { id: data.callLogId },
        select: {
          id: true,
          employeeId: true,
          durationSeconds: true,
          recording: { select: { id: true } },
        },
      });

      if (!call) {
        throw new AppError('Call log not found', 404, 'CALL_NOT_FOUND');
      }

      if (
        data.actor.role === UserRole.EMPLOYEE &&
        call.employeeId !== data.actor.id
      ) {
        throw new AppError(
          'You can only upload recordings for your own calls',
          403,
          'FORBIDDEN'
        );
      }

      if (call.recording) {
        throw new AppError(
          'A recording already exists for this call log',
          409,
          'RECORDING_ALREADY_EXISTS'
        );
      }

      return tx.callRecording.create({
        data: {
          callLogId: data.callLogId,
          uploadedById: data.uploadedById,
          fileName: data.fileName,
          originalName: data.originalName,
          mimeType: data.mimeType,
          sizeBytes: data.sizeBytes,
          storagePath: data.fileName,
          durationSeconds: data.durationSeconds ?? call.durationSeconds ?? null,
        },
        select: recordingMetadataSelect,
      });
    });

    return mapRecordingMetadata(created);
  }

  async findRecordings(params: {
    page: number;
    limit: number;
    search?: string;
    callLogId?: string;
    leadId?: string;
    employeeId?: string;
    mimeType?: string;
  }): Promise<PaginatedRecordingsResult> {
    const andClauses: Prisma.CallRecordingWhereInput[] = [];

    if (params.callLogId) {
      andClauses.push({ callLogId: params.callLogId });
    }
    if (params.mimeType) {
      andClauses.push({
        mimeType: { contains: params.mimeType, mode: 'insensitive' },
      });
    }
    if (params.employeeId) {
      andClauses.push({ callLog: { employeeId: params.employeeId } });
    }
    if (params.leadId) {
      andClauses.push({ callLog: { leadId: params.leadId } });
    }
    if (params.search) {
      andClauses.push({
        OR: [
          { originalName: { contains: params.search, mode: 'insensitive' } },
          {
            callLog: {
              phoneNumber: { contains: params.search, mode: 'insensitive' },
            },
          },
          {
            callLog: {
              lead: {
                fullName: { contains: params.search, mode: 'insensitive' },
              },
            },
          },
          {
            callLog: {
              customer: {
                fullName: { contains: params.search, mode: 'insensitive' },
              },
            },
          },
        ],
      });
    }

    const where: Prisma.CallRecordingWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [rows, total] = await prisma.$transaction([
      prisma.callRecording.findMany({
        where,
        select: recordingWithCallSelect,
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.callRecording.count({ where }),
    ]);

    return {
      recordings: rows.map(mapRecordingWithCall),
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findStreamableRecordingById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<StreamableRecordingInfo> {
    const recording = await prisma.callRecording.findUnique({
      where: { id },
      select: {
        id: true,
        callLogId: true,
        fileName: true,
        originalName: true,
        mimeType: true,
        sizeBytes: true,
        callLog: {
          select: { employeeId: true },
        },
      },
    });

    if (!recording) {
      throw new AppError(
        'Call recording not found',
        404,
        'RECORDING_NOT_FOUND'
      );
    }

    if (
      actor.role === UserRole.EMPLOYEE &&
      recording.callLog.employeeId !== actor.id
    ) {
      throw new AppError(
        'You do not have permission to access this recording',
        403,
        'FORBIDDEN'
      );
    }

    return {
      id: recording.id,
      callLogId: recording.callLogId,
      fileName: recording.fileName,
      originalName: recording.originalName,
      mimeType: recording.mimeType,
      sizeBytes: recording.sizeBytes,
      employeeId: recording.callLog.employeeId,
    };
  }

  async deleteRecordingById(id: string): Promise<DeletedRecordingResult> {
    const deleted = await prisma.$transaction(async (tx) => {
      const existing = await tx.callRecording.findUnique({
        where: { id },
        select: {
          id: true,
          callLogId: true,
          fileName: true,
        },
      });

      if (!existing) {
        throw new AppError(
          'Call recording not found',
          404,
          'RECORDING_NOT_FOUND'
        );
      }

      await tx.callRecording.delete({
        where: { id },
      });

      return existing;
    });

    const diskPath = resolveRecordingFilePath(deleted.fileName);
    await safeUnlinkFile(diskPath);

    return {
      id: deleted.id,
      callLogId: deleted.callLogId,
      fileName: deleted.fileName,
      deleted: true,
    };
  }
}
