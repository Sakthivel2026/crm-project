import { FollowUpStatus, LeadStatus, Prisma, UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  DeletedFollowUpResult,
  FollowUpRecord,
  PaginatedFollowUpsResult,
} from './follow-ups.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

const followUpSelect = {
  id: true,
  leadId: true,
  customerId: true,
  employeeId: true,
  callLogId: true,
  scheduledAt: true,
  status: true,
  notes: true,
  completedAt: true,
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
      assignedToId: true,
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
  callLog: {
    select: {
      id: true,
      outcome: true,
      calledAt: true,
    },
  },
} as const;

function validateFollowUpStatusTransition(
  currentStatus: FollowUpStatus,
  nextStatus: FollowUpStatus
): void {
  if (currentStatus === nextStatus) {
    return;
  }

  const allowed: Record<FollowUpStatus, FollowUpStatus[]> = {
    [FollowUpStatus.PENDING]: [
      FollowUpStatus.COMPLETED,
      FollowUpStatus.MISSED,
      FollowUpStatus.CANCELLED,
    ],
    [FollowUpStatus.MISSED]: [
      FollowUpStatus.COMPLETED,
      FollowUpStatus.CANCELLED,
      FollowUpStatus.PENDING,
    ],
    [FollowUpStatus.COMPLETED]: [],
    [FollowUpStatus.CANCELLED]: [],
  };

  if (!allowed[currentStatus].includes(nextStatus)) {
    throw new AppError(
      `Invalid follow-up status transition from ${currentStatus} to ${nextStatus}`,
      400,
      'INVALID_STATUS_TRANSITION'
    );
  }
}

export class FollowUpsRepository {
  async createFollowUp(
    data: {
      leadId: string;
      customerId?: string;
      callLogId?: string;
      employeeId?: string;
      scheduledAt: Date;
      notes?: string | null;
    },
    actor: AuthenticatedUser
  ): Promise<FollowUpRecord> {
    return prisma.$transaction(async (tx) => {
      const lead = await tx.lead.findUnique({
        where: { id: data.leadId },
        select: {
          id: true,
          assignedToId: true,
          customerId: true,
          status: true,
        },
      });

      if (!lead) {
        throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
      }

      if (actor.role === UserRole.EMPLOYEE && lead.assignedToId !== actor.id) {
        throw new AppError(
          'You can only schedule follow-ups for your assigned leads',
          403,
          'FORBIDDEN'
        );
      }

      const targetEmployeeId =
        actor.role === UserRole.EMPLOYEE
          ? actor.id
          : data.employeeId ?? lead.assignedToId ?? actor.id;

      if (actor.role === UserRole.ADMIN && data.employeeId) {
        const assignee = await tx.user.findUnique({
          where: { id: data.employeeId },
          select: { id: true, role: true, isActive: true },
        });
        if (!assignee) {
          throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
        }
        if (assignee.role !== UserRole.EMPLOYEE) {
          throw new AppError(
            'Follow-ups can only be assigned to employees',
            400,
            'INVALID_ASSIGNEE_ROLE'
          );
        }
        if (!assignee.isActive) {
          throw new AppError(
            'Cannot schedule follow-up for an inactive employee',
            400,
            'EMPLOYEE_INACTIVE'
          );
        }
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

      const resolvedCustomerId = data.customerId ?? lead.customerId ?? null;
      if (resolvedCustomerId) {
        const customer = await tx.customer.findUnique({
          where: { id: resolvedCustomerId },
          select: { id: true },
        });
        if (!customer) {
          throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
        }
      }

      if (data.callLogId) {
        const callLog = await tx.callLog.findUnique({
          where: { id: data.callLogId },
          select: { id: true, leadId: true, employeeId: true },
        });
        if (!callLog) {
          throw new AppError('Call log not found', 404, 'CALL_NOT_FOUND');
        }
        if (callLog.leadId && callLog.leadId !== lead.id) {
          throw new AppError(
            'Call log belongs to a different lead',
            400,
            'CALL_LEAD_MISMATCH'
          );
        }
        if (
          actor.role === UserRole.EMPLOYEE &&
          callLog.employeeId !== actor.id
        ) {
          throw new AppError(
            'You can only link follow-ups to your own calls',
            403,
            'FORBIDDEN'
          );
        }
      }

      const created = await tx.followUp.create({
        data: {
          leadId: lead.id,
          customerId: resolvedCustomerId,
          employeeId: targetEmployeeId,
          callLogId: data.callLogId ?? null,
          scheduledAt: data.scheduledAt,
          status: FollowUpStatus.PENDING,
          notes: data.notes ?? null,
        },
        select: { id: true },
      });

      const shouldUpdateLeadToFollowUp =
        lead.status === LeadStatus.PENDING ||
        lead.status === LeadStatus.CALLED ||
        lead.status === LeadStatus.OVERDUE;

      if (shouldUpdateLeadToFollowUp) {
        await tx.lead.update({
          where: { id: lead.id },
          data: { status: LeadStatus.FOLLOW_UP },
        });
      }

      await tx.leadHistory.create({
        data: {
          leadId: lead.id,
          changedById: actor.id,
          action: 'FOLLOW_UP_SCHEDULED',
          ...(shouldUpdateLeadToFollowUp
            ? { previousStatus: lead.status, newStatus: LeadStatus.FOLLOW_UP }
            : {}),
          note: data.notes
            ? `Follow-up scheduled for ${data.scheduledAt.toISOString()}: ${data.notes}`
            : `Follow-up scheduled for ${data.scheduledAt.toISOString()}`,
        },
      });

      return tx.followUp.findUniqueOrThrow({
        where: { id: created.id },
        select: followUpSelect,
      });
    });
  }

  async findFollowUps(params: {
    page: number;
    limit: number;
    search?: string;
    status?: FollowUpStatus;
    employeeId?: string;
    assignedToId?: string;
    leadId?: string;
    customerId?: string;
    dateFrom?: Date;
    dateTo?: Date;
    overdue?: boolean;
  }): Promise<PaginatedFollowUpsResult> {
    const andClauses: Prisma.FollowUpWhereInput[] = [];

    if (params.employeeId) {
      andClauses.push({ employeeId: params.employeeId });
    }
    if (params.assignedToId) {
      andClauses.push({ lead: { assignedToId: params.assignedToId } });
    }
    if (params.status) {
      andClauses.push({ status: params.status });
    }
    if (params.leadId) {
      andClauses.push({ leadId: params.leadId });
    }
    if (params.customerId) {
      andClauses.push({ customerId: params.customerId });
    }
    if (params.dateFrom || params.dateTo) {
      andClauses.push({
        scheduledAt: {
          ...(params.dateFrom ? { gte: params.dateFrom } : {}),
          ...(params.dateTo ? { lte: params.dateTo } : {}),
        },
      });
    }
    if (params.overdue !== undefined) {
      const now = new Date();
      if (params.overdue) {
        andClauses.push({
          status: FollowUpStatus.PENDING,
          scheduledAt: { lt: now },
        });
      } else {
        andClauses.push({
          NOT: {
            status: FollowUpStatus.PENDING,
            scheduledAt: { lt: now },
          },
        });
      }
    }
    if (params.search) {
      andClauses.push({
        OR: [
          { notes: { contains: params.search, mode: 'insensitive' } },
          {
            lead: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
          {
            lead: { phone: { contains: params.search, mode: 'insensitive' } },
          },
          {
            customer: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
        ],
      });
    }

    const where: Prisma.FollowUpWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [followUps, total] = await prisma.$transaction([
      prisma.followUp.findMany({
        where,
        select: followUpSelect,
        orderBy: { scheduledAt: 'asc' },
        skip,
        take: params.limit,
      }),
      prisma.followUp.count({ where }),
    ]);

    return {
      followUps,
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findFollowUpById(id: string): Promise<FollowUpRecord | null> {
    return prisma.followUp.findUnique({
      where: { id },
      select: followUpSelect,
    });
  }

  async updateFollowUp(
    id: string,
    data: {
      scheduledAt?: Date;
      status?: FollowUpStatus;
      notes?: string | null;
    },
    actor: AuthenticatedUser
  ): Promise<FollowUpRecord> {
    return prisma.$transaction(async (tx) => {
      const existing = await tx.followUp.findUnique({
        where: { id },
        select: {
          id: true,
          leadId: true,
          employeeId: true,
          status: true,
          scheduledAt: true,
          completedAt: true,
          lead: {
            select: { id: true, status: true, assignedToId: true },
          },
        },
      });

      if (!existing) {
        throw new AppError('Follow-up not found', 404, 'FOLLOW_UP_NOT_FOUND');
      }

      if (
        actor.role === UserRole.EMPLOYEE &&
        existing.lead.assignedToId !== actor.id
      ) {
        throw new AppError(
          'You can only modify follow-ups for leads currently assigned to you',
          403,
          'FORBIDDEN'
        );
      }

      const nextStatus = data.status ?? existing.status;
      validateFollowUpStatusTransition(existing.status, nextStatus);

      const effectiveScheduledAt = data.scheduledAt ?? existing.scheduledAt;
      if (
        existing.status === FollowUpStatus.MISSED &&
        nextStatus === FollowUpStatus.PENDING &&
        effectiveScheduledAt.getTime() <= Date.now()
      ) {
        throw new AppError(
          'Rescheduling a missed follow-up requires a future scheduledAt date',
          400,
          'INVALID_SCHEDULE_DATE'
        );
      }

      const now = new Date();
      const statusChanged = nextStatus !== existing.status;

      let nextCompletedAt: Date | null | undefined;
      if (nextStatus === FollowUpStatus.COMPLETED && statusChanged) {
        nextCompletedAt = now;
      } else if (nextStatus === FollowUpStatus.PENDING && statusChanged) {
        nextCompletedAt = null;
      }

      const updated = await tx.followUp.update({
        where: { id },
        data: {
          ...(data.scheduledAt !== undefined
            ? { scheduledAt: data.scheduledAt }
            : {}),
          ...(data.status !== undefined ? { status: data.status } : {}),
          ...(data.notes !== undefined ? { notes: data.notes } : {}),
          ...(nextCompletedAt !== undefined
            ? { completedAt: nextCompletedAt }
            : {}),
        },
        select: followUpSelect,
      });

      if (statusChanged) {
        let nextLeadStatus: LeadStatus | undefined;

        if (nextStatus === FollowUpStatus.COMPLETED) {
          await tx.lead.update({
            where: { id: existing.leadId },
            data: { lastContactedAt: now },
          });
        } else if (
          nextStatus === FollowUpStatus.MISSED &&
          existing.lead.status === LeadStatus.FOLLOW_UP
        ) {
          nextLeadStatus = LeadStatus.OVERDUE;
          await tx.lead.update({
            where: { id: existing.leadId },
            data: { status: LeadStatus.OVERDUE },
          });
        } else if (
          nextStatus === FollowUpStatus.PENDING &&
          existing.lead.status === LeadStatus.OVERDUE
        ) {
          nextLeadStatus = LeadStatus.FOLLOW_UP;
          await tx.lead.update({
            where: { id: existing.leadId },
            data: { status: LeadStatus.FOLLOW_UP },
          });
        }

        const actionMap: Record<FollowUpStatus, string> = {
          [FollowUpStatus.COMPLETED]: 'FOLLOW_UP_COMPLETED',
          [FollowUpStatus.MISSED]: 'FOLLOW_UP_MISSED',
          [FollowUpStatus.CANCELLED]: 'FOLLOW_UP_CANCELLED',
          [FollowUpStatus.PENDING]: 'FOLLOW_UP_RESCHEDULED',
        };

        await tx.leadHistory.create({
          data: {
            leadId: existing.leadId,
            changedById: actor.id,
            action: actionMap[nextStatus],
            ...(nextLeadStatus
              ? {
                  previousStatus: existing.lead.status,
                  newStatus: nextLeadStatus,
                }
              : {}),
            note:
              data.notes ??
              `Follow-up status changed from ${existing.status} to ${nextStatus}`,
          },
        });
      } else {
        await tx.leadHistory.create({
          data: {
            leadId: existing.leadId,
            changedById: actor.id,
            action: 'FOLLOW_UP_UPDATED',
            note:
              data.scheduledAt !== undefined
                ? `Follow-up rescheduled to ${data.scheduledAt.toISOString()}`
                : data.notes ?? 'Follow-up updated',
          },
        });
      }

      return updated;
    });
  }

  async deleteFollowUp(
    id: string,
    actor: AuthenticatedUser
  ): Promise<DeletedFollowUpResult> {
    return prisma.$transaction(async (tx) => {
      const existing = await tx.followUp.findUnique({
        where: { id },
        select: {
          id: true,
          leadId: true,
          employeeId: true,
          lead: {
            select: { assignedToId: true },
          },
        },
      });

      if (!existing) {
        throw new AppError('Follow-up not found', 404, 'FOLLOW_UP_NOT_FOUND');
      }

      if (
        actor.role === UserRole.EMPLOYEE &&
        existing.lead.assignedToId !== actor.id
      ) {
        throw new AppError(
          'You can only delete follow-ups for leads currently assigned to you',
          403,
          'FORBIDDEN'
        );
      }

      await tx.followUp.delete({ where: { id } });

      await tx.leadHistory.create({
        data: {
          leadId: existing.leadId,
          changedById: actor.id,
          action: 'FOLLOW_UP_DELETED',
          note: 'Follow-up deleted',
        },
      });

      return {
        id: existing.id,
        leadId: existing.leadId,
        employeeId: existing.employeeId,
        leadAssignedToId: existing.lead.assignedToId,
        deleted: true,
      };
    });
  }
}
