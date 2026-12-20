import { CallOutcome, LeadStatus, Prisma, UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  CallLogRecord,
  CallRecordingMetadata,
  PaginatedCallsResult,
} from './calls.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

export const recordingMetadataSelect = {
  id: true,
  callLogId: true,
  uploadedById: true,
  fileName: true,
  originalName: true,
  mimeType: true,
  sizeBytes: true,
  durationSeconds: true,
  createdAt: true,
} as const;

const callLogSelect = {
  id: true,
  employeeId: true,
  leadId: true,
  customerId: true,
  phoneNumber: true,
  outcome: true,
  durationSeconds: true,
  notes: true,
  calledAt: true,
  createdAt: true,
  updatedAt: true,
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
  recording: {
    select: recordingMetadataSelect,
  },
} as const;

type SelectedRecordingRow = Prisma.CallRecordingGetPayload<{
  select: typeof recordingMetadataSelect;
}>;
type SelectedCallRow = Prisma.CallLogGetPayload<{ select: typeof callLogSelect }>;

export function buildRecordingStreamUrl(recordingId: string): string {
  return `/api/v1/recordings/${recordingId}/stream`;
}

export function mapRecordingMetadata(
  row: SelectedRecordingRow
): CallRecordingMetadata {
  return {
    id: row.id,
    callLogId: row.callLogId,
    uploadedById: row.uploadedById,
    fileName: row.fileName,
    originalName: row.originalName,
    mimeType: row.mimeType,
    sizeBytes: row.sizeBytes,
    durationSeconds: row.durationSeconds,
    createdAt: row.createdAt,
    streamUrl: buildRecordingStreamUrl(row.id),
  };
}

function mapCallRow(row: SelectedCallRow): CallLogRecord {
  return {
    ...row,
    recording: row.recording ? mapRecordingMetadata(row.recording) : null,
  };
}

function computeNextLeadStatus(
  currentStatus: LeadStatus,
  outcome: CallOutcome
): LeadStatus {
  if (outcome === CallOutcome.NOT_INTERESTED) {
    return LeadStatus.NOT_INTERESTED;
  }

  if (
    outcome === CallOutcome.CALLBACK_REQUESTED &&
    (currentStatus === LeadStatus.PENDING ||
      currentStatus === LeadStatus.CALLED ||
      currentStatus === LeadStatus.OVERDUE)
  ) {
    return LeadStatus.FOLLOW_UP;
  }

  if (
    currentStatus === LeadStatus.PENDING ||
    currentStatus === LeadStatus.OVERDUE
  ) {
    return LeadStatus.CALLED;
  }

  return currentStatus;
}

export class CallsRepository {
  async createCall(
    data: {
      phoneNumber?: string;
      outcome: CallOutcome;
      durationSeconds: number;
      notes?: string | null;
      calledAt?: Date;
      leadId?: string;
      customerId?: string;
      employeeId?: string;
    },
    actor: AuthenticatedUser
  ): Promise<CallLogRecord> {
    return prisma.$transaction(async (tx) => {
      if (
        actor.role === UserRole.EMPLOYEE &&
        data.employeeId !== undefined &&
        data.employeeId !== actor.id
      ) {
        throw new AppError(
          'Employees can only log calls for themselves',
          403,
          'FORBIDDEN'
        );
      }

      const targetEmployeeId = data.employeeId ?? actor.id;
      if (data.employeeId && data.employeeId !== actor.id) {
        const employee = await tx.user.findUnique({
          where: { id: data.employeeId },
          select: { id: true, isActive: true },
        });
        if (!employee) {
          throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
        }
        if (!employee.isActive) {
          throw new AppError(
            'Cannot log call for an inactive user',
            400,
            'EMPLOYEE_INACTIVE'
          );
        }
      }

      let lead: {
        id: string;
        assignedToId: string | null;
        customerId: string | null;
        phone: string;
        status: LeadStatus;
        lastContactedAt: Date | null;
      } | null = null;

      if (data.leadId) {
        lead = await tx.lead.findUnique({
          where: { id: data.leadId },
          select: {
            id: true,
            assignedToId: true,
            customerId: true,
            phone: true,
            status: true,
            lastContactedAt: true,
          },
        });

        if (!lead) {
          throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
        }

        if (
          actor.role === UserRole.EMPLOYEE &&
          lead.assignedToId !== actor.id
        ) {
          throw new AppError(
            'You can only log calls against your assigned leads',
            403,
            'FORBIDDEN'
          );
        }

        if (
          data.customerId &&
          lead.customerId &&
          lead.customerId !== data.customerId
        ) {
          throw new AppError(
            'Provided customerId does not match the customer linked to this lead',
            400,
            'LEAD_CUSTOMER_MISMATCH'
          );
        }
      }

      const resolvedCustomerId = data.customerId ?? lead?.customerId ?? null;
      let customerPhone: string | null = null;

      if (resolvedCustomerId) {
        const customer = await tx.customer.findUnique({
          where: { id: resolvedCustomerId },
          select: { id: true, phone: true },
        });

        if (!customer) {
          throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
        }
        customerPhone = customer.phone;

        if (actor.role === UserRole.EMPLOYEE && !data.leadId) {
          const accessible = await tx.customer.findFirst({
            where: {
              id: resolvedCustomerId,
              OR: [
                { createdById: actor.id },
                { leads: { some: { assignedToId: actor.id } } },
                { callLogs: { some: { employeeId: actor.id } } },
                { followUps: { some: { employeeId: actor.id } } },
                { tasks: { some: { assignedToId: actor.id } } },
              ],
            },
            select: { id: true },
          });

          if (!accessible) {
            throw new AppError(
              'You do not have permission to log calls for this customer',
              403,
              'FORBIDDEN'
            );
          }
        }
      }

      const effectivePhone =
        data.phoneNumber ?? lead?.phone ?? customerPhone ?? null;
      if (!effectivePhone) {
        throw new AppError(
          'A valid phone number is required',
          400,
          'VALIDATION_ERROR'
        );
      }

      const calledAt = data.calledAt ?? new Date();

      const createdCall = await tx.callLog.create({
        data: {
          employeeId: targetEmployeeId,
          leadId: lead?.id ?? null,
          customerId: resolvedCustomerId,
          phoneNumber: effectivePhone,
          outcome: data.outcome,
          durationSeconds: data.durationSeconds,
          notes: data.notes ?? null,
          calledAt,
        },
        select: { id: true },
      });

      if (lead) {
        const nextStatus = computeNextLeadStatus(lead.status, data.outcome);
        const shouldUpdateLastContacted =
          !lead.lastContactedAt || calledAt > lead.lastContactedAt;

        if (nextStatus !== lead.status || shouldUpdateLastContacted) {
          await tx.lead.update({
            where: { id: lead.id },
            data: {
              ...(nextStatus !== lead.status ? { status: nextStatus } : {}),
              ...(shouldUpdateLastContacted
                ? { lastContactedAt: calledAt }
                : {}),
            },
          });
        }

        const historyNoteBase = `Call logged (${data.outcome}, ${data.durationSeconds}s)`;
        await tx.leadHistory.create({
          data: {
            leadId: lead.id,
            changedById: actor.id,
            action: 'CALL_LOGGED',
            ...(nextStatus !== lead.status
              ? {
                  previousStatus: lead.status,
                  newStatus: nextStatus,
                }
              : {}),
            note: data.notes
              ? `${historyNoteBase}: ${data.notes}`
              : historyNoteBase,
          },
        });
      }

      const fullRow = await tx.callLog.findUniqueOrThrow({
        where: { id: createdCall.id },
        select: callLogSelect,
      });

      return mapCallRow(fullRow);
    });
  }

  async findCalls(params: {
    page: number;
    limit: number;
    search?: string;
    outcome?: CallOutcome;
    employeeId?: string;
    leadId?: string;
    customerId?: string;
    hasRecording?: boolean;
    dateFrom?: Date;
    dateTo?: Date;
  }): Promise<PaginatedCallsResult> {
    const andClauses: Prisma.CallLogWhereInput[] = [];

    if (params.employeeId) {
      andClauses.push({ employeeId: params.employeeId });
    }
    if (params.outcome) {
      andClauses.push({ outcome: params.outcome });
    }
    if (params.leadId) {
      andClauses.push({ leadId: params.leadId });
    }
    if (params.customerId) {
      andClauses.push({ customerId: params.customerId });
    }
    if (params.hasRecording === true) {
      andClauses.push({ recording: { isNot: null } });
    } else if (params.hasRecording === false) {
      andClauses.push({ recording: { is: null } });
    }
    if (params.dateFrom || params.dateTo) {
      andClauses.push({
        calledAt: {
          ...(params.dateFrom ? { gte: params.dateFrom } : {}),
          ...(params.dateTo ? { lte: params.dateTo } : {}),
        },
      });
    }
    if (params.search) {
      andClauses.push({
        OR: [
          { phoneNumber: { contains: params.search, mode: 'insensitive' } },
          { notes: { contains: params.search, mode: 'insensitive' } },
          {
            lead: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
          {
            customer: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
        ],
      });
    }

    const where: Prisma.CallLogWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [rows, total] = await prisma.$transaction([
      prisma.callLog.findMany({
        where,
        select: callLogSelect,
        orderBy: { calledAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.callLog.count({ where }),
    ]);

    return {
      calls: rows.map(mapCallRow),
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findCallById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<CallLogRecord> {
    const row = await prisma.callLog.findUnique({
      where: { id },
      select: callLogSelect,
    });

    if (!row) {
      throw new AppError('Call log not found', 404, 'CALL_NOT_FOUND');
    }

    if (actor.role === UserRole.EMPLOYEE && row.employeeId !== actor.id) {
      throw new AppError(
        'You do not have permission to access this call log',
        403,
        'FORBIDDEN'
      );
    }

    return mapCallRow(row);
  }
}
