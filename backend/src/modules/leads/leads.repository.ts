import {
  LeadPriority,
  LeadStatus,
  NotificationType,
  Prisma,
  UserRole,
} from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  AssignmentNotificationRecord,
  AssignLeadResult,
  BulkAssignLeadsResult,
  LeadHistoryRecord,
  LeadRecord,
  PaginatedLeadHistoryResult,
  PaginatedLeadsResult,
} from './leads.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

const leadSelect = {
  id: true,
  customerId: true,
  fullName: true,
  companyName: true,
  email: true,
  phone: true,
  source: true,
  notes: true,
  status: true,
  priority: true,
  assignedToId: true,
  assignedById: true,
  createdById: true,
  assignedAt: true,
  lastContactedAt: true,
  createdAt: true,
  updatedAt: true,
  customer: {
    select: {
      id: true,
      fullName: true,
      companyName: true,
      phone: true,
      email: true,
      city: true,
    },
  },
  assignedTo: { select: safeUserSelect },
  assignedBy: { select: safeUserSelect },
  createdBy: { select: safeUserSelect },
  _count: {
    select: {
      callLogs: true,
      followUps: true,
      tasks: true,
      history: true,
    },
  },
} as const;

const notificationSelect = {
  id: true,
  recipientId: true,
  type: true,
  title: true,
  message: true,
  entityType: true,
  entityId: true,
  isRead: true,
  readAt: true,
  createdAt: true,
} as const;

type SelectedLeadRow = Prisma.LeadGetPayload<{ select: typeof leadSelect }>;

function mapLeadRow(row: SelectedLeadRow): LeadRecord {
  const { _count, ...lead } = row;
  return {
    ...lead,
    summary: {
      callLogsCount: _count.callLogs,
      followUpsCount: _count.followUps,
      tasksCount: _count.tasks,
      historyCount: _count.history,
    },
  };
}

async function validateAssignableEmployee(
  tx: Prisma.TransactionClient,
  employeeId: string
): Promise<{ id: string; fullName: string; email: string }> {
  const user = await tx.user.findUnique({
    where: { id: employeeId },
    select: {
      id: true,
      fullName: true,
      email: true,
      role: true,
      isActive: true,
    },
  });

  if (!user) {
    throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
  }

  if (user.role !== UserRole.EMPLOYEE) {
    throw new AppError(
      'Leads can only be assigned to users with EMPLOYEE role',
      400,
      'INVALID_ASSIGNEE_ROLE'
    );
  }

  if (!user.isActive) {
    throw new AppError(
      'Cannot assign lead to an inactive employee',
      400,
      'EMPLOYEE_INACTIVE'
    );
  }

  return {
    id: user.id,
    fullName: user.fullName,
    email: user.email,
  };
}

async function ensureCustomerExists(
  tx: Prisma.TransactionClient,
  customerId: string
): Promise<void> {
  const customer = await tx.customer.findUnique({
    where: { id: customerId },
    select: { id: true },
  });

  if (!customer) {
    throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
  }
}

export class LeadsRepository {
  async createLead(
    data: {
      fullName: string;
      phone: string;
      companyName?: string | null;
      email?: string | null;
      source?: string | null;
      notes?: string | null;
      status?: LeadStatus;
      priority?: LeadPriority;
      customerId?: string | null;
      assignedToId?: string | null;
    },
    adminId: string
  ): Promise<{
    lead: LeadRecord;
    notification: AssignmentNotificationRecord | null;
  }> {
    return prisma.$transaction(async (tx) => {
      if (data.customerId) {
        await ensureCustomerExists(tx, data.customerId);
      }

      let assignee: { id: string; fullName: string; email: string } | null =
        null;
      if (data.assignedToId) {
        assignee = await validateAssignableEmployee(tx, data.assignedToId);
      }

      const now = new Date();
      const created = await tx.lead.create({
        data: {
          fullName: data.fullName,
          phone: data.phone,
          companyName: data.companyName ?? null,
          email: data.email ?? null,
          source: data.source ?? null,
          notes: data.notes ?? null,
          status: data.status ?? LeadStatus.PENDING,
          priority: data.priority ?? LeadPriority.MEDIUM,
          customerId: data.customerId ?? null,
          assignedToId: assignee ? assignee.id : null,
          assignedById: assignee ? adminId : null,
          assignedAt: assignee ? now : null,
          createdById: adminId,
        },
        select: { id: true, status: true, fullName: true, phone: true },
      });

      await tx.leadHistory.create({
        data: {
          leadId: created.id,
          changedById: adminId,
          action: 'CREATED',
          newStatus: created.status,
          note: 'Lead created',
        },
      });

      let notification: AssignmentNotificationRecord | null = null;
      if (assignee) {
        await tx.leadHistory.create({
          data: {
            leadId: created.id,
            changedById: adminId,
            action: 'ASSIGNED',
            newAssigneeId: assignee.id,
            note: `Lead assigned to ${assignee.fullName} on creation`,
          },
        });

        notification = await tx.notification.create({
          data: {
            recipientId: assignee.id,
            type: NotificationType.LEAD_ASSIGNED,
            title: 'New Lead Assigned',
            message: `You have been assigned lead "${created.fullName}" (${created.phone}).`,
            entityType: 'LEAD',
            entityId: created.id,
          },
          select: notificationSelect,
        });
      }

      const leadRow = await tx.lead.findUniqueOrThrow({
        where: { id: created.id },
        select: leadSelect,
      });

      return {
        lead: mapLeadRow(leadRow),
        notification,
      };
    });
  }

  async findLeads(params: {
    page: number;
    limit: number;
    search?: string;
    status?: LeadStatus;
    priority?: LeadPriority;
    assignedToId?: string;
    customerId?: string;
    unassigned?: boolean;
  }): Promise<PaginatedLeadsResult> {
    const andClauses: Prisma.LeadWhereInput[] = [];

    if (params.status) {
      andClauses.push({ status: params.status });
    }
    if (params.priority) {
      andClauses.push({ priority: params.priority });
    }
    if (params.customerId) {
      andClauses.push({ customerId: params.customerId });
    }
    if (params.unassigned === true) {
      andClauses.push({ assignedToId: null });
    } else if (params.assignedToId) {
      andClauses.push({ assignedToId: params.assignedToId });
    } else if (params.unassigned === false) {
      andClauses.push({ assignedToId: { not: null } });
    }

    if (params.search) {
      andClauses.push({
        OR: [
          { fullName: { contains: params.search, mode: 'insensitive' } },
          { companyName: { contains: params.search, mode: 'insensitive' } },
          { email: { contains: params.search, mode: 'insensitive' } },
          { phone: { contains: params.search, mode: 'insensitive' } },
          { source: { contains: params.search, mode: 'insensitive' } },
        ],
      });
    }

    const where: Prisma.LeadWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [rows, total] = await prisma.$transaction([
      prisma.lead.findMany({
        where,
        select: leadSelect,
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.lead.count({ where }),
    ]);

    return {
      leads: rows.map(mapLeadRow),
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findLeadById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<LeadRecord> {
    const row = await prisma.lead.findUnique({
      where: { id },
      select: leadSelect,
    });

    if (!row) {
      throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
    }

    if (
      actor.role === UserRole.EMPLOYEE &&
      row.assignedToId !== actor.id
    ) {
      throw new AppError(
        'You do not have permission to access this lead',
        403,
        'FORBIDDEN'
      );
    }

    return mapLeadRow(row);
  }

  async findLeadHistory(
    leadId: string,
    params: { page: number; limit: number },
    actor: AuthenticatedUser
  ): Promise<PaginatedLeadHistoryResult> {
    const lead = await prisma.lead.findUnique({
      where: { id: leadId },
      select: {
        id: true,
        fullName: true,
        phone: true,
        status: true,
        priority: true,
        assignedToId: true,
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
        'You do not have permission to access this lead',
        403,
        'FORBIDDEN'
      );
    }

    const skip = getPaginationOffset(params.page, params.limit);

    const [history, total] = await prisma.$transaction([
      prisma.leadHistory.findMany({
        where: { leadId },
        select: {
          id: true,
          leadId: true,
          changedById: true,
          action: true,
          previousStatus: true,
          newStatus: true,
          previousAssigneeId: true,
          newAssigneeId: true,
          note: true,
          changedBy: { select: safeUserSelect },
          createdAt: true,
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.leadHistory.count({ where: { leadId } }),
    ]);

    return {
      lead,
      history: history as LeadHistoryRecord[],
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async updateLead(
    id: string,
    data: {
      fullName?: string;
      phone?: string;
      companyName?: string | null;
      email?: string | null;
      source?: string | null;
      notes?: string | null;
      status?: LeadStatus;
      priority?: LeadPriority;
      customerId?: string | null;
      lastContactedAt?: Date | null;
    },
    actor: AuthenticatedUser
  ): Promise<LeadRecord> {
    return prisma.$transaction(async (tx) => {
      const existing = await tx.lead.findUnique({
        where: { id },
        select: {
          id: true,
          assignedToId: true,
          status: true,
          priority: true,
          notes: true,
          customerId: true,
          fullName: true,
          phone: true,
          companyName: true,
          email: true,
          source: true,
        },
      });

      if (!existing) {
        throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
      }

      if (actor.role === UserRole.EMPLOYEE) {
        if (existing.assignedToId !== actor.id) {
          throw new AppError(
            'You do not have permission to access this lead',
            403,
            'FORBIDDEN'
          );
        }

        const attemptedRestrictedUpdate =
          data.fullName !== undefined ||
          data.phone !== undefined ||
          data.companyName !== undefined ||
          data.email !== undefined ||
          data.source !== undefined ||
          data.customerId !== undefined ||
          data.lastContactedAt !== undefined;

        if (attemptedRestrictedUpdate) {
          throw new AppError(
            'Employees can only update lead status, priority, and notes',
            403,
            'FORBIDDEN'
          );
        }
      }

      if (data.customerId !== undefined && data.customerId !== null) {
        await ensureCustomerExists(tx, data.customerId);
      }

      const nextLastContactedAt =
        data.lastContactedAt !== undefined
          ? data.lastContactedAt
          : data.status === LeadStatus.CALLED &&
              existing.status !== LeadStatus.CALLED
            ? new Date()
            : undefined;

      await tx.lead.update({
        where: { id },
        data: {
          ...(data.fullName !== undefined ? { fullName: data.fullName } : {}),
          ...(data.phone !== undefined ? { phone: data.phone } : {}),
          ...(data.companyName !== undefined
            ? { companyName: data.companyName }
            : {}),
          ...(data.email !== undefined ? { email: data.email } : {}),
          ...(data.source !== undefined ? { source: data.source } : {}),
          ...(data.notes !== undefined ? { notes: data.notes } : {}),
          ...(data.status !== undefined ? { status: data.status } : {}),
          ...(data.priority !== undefined ? { priority: data.priority } : {}),
          ...(data.customerId !== undefined
            ? { customerId: data.customerId }
            : {}),
          ...(nextLastContactedAt !== undefined
            ? { lastContactedAt: nextLastContactedAt }
            : {}),
        },
        select: { id: true },
      });

      const statusChanged =
        data.status !== undefined && data.status !== existing.status;
      const priorityChanged =
        data.priority !== undefined && data.priority !== existing.priority;
      const notesChanged =
        data.notes !== undefined && data.notes !== existing.notes;
      const detailFieldsChanged =
        (data.fullName !== undefined && data.fullName !== existing.fullName) ||
        (data.phone !== undefined && data.phone !== existing.phone) ||
        (data.companyName !== undefined &&
          data.companyName !== existing.companyName) ||
        (data.email !== undefined && data.email !== existing.email) ||
        (data.source !== undefined && data.source !== existing.source) ||
        (data.customerId !== undefined &&
          data.customerId !== existing.customerId);

      if (statusChanged && data.status) {
        await tx.leadHistory.create({
          data: {
            leadId: id,
            changedById: actor.id,
            action: 'STATUS_CHANGED',
            previousStatus: existing.status,
            newStatus: data.status,
            note:
              notesChanged && data.notes
                ? data.notes
                : `Status changed from ${existing.status} to ${data.status}`,
          },
        });
      }

      if (priorityChanged && data.priority) {
        await tx.leadHistory.create({
          data: {
            leadId: id,
            changedById: actor.id,
            action: 'PRIORITY_CHANGED',
            note: `Priority changed from ${existing.priority} to ${data.priority}`,
          },
        });
      }

      if (
        detailFieldsChanged ||
        (notesChanged && !statusChanged && !priorityChanged)
      ) {
        await tx.leadHistory.create({
          data: {
            leadId: id,
            changedById: actor.id,
            action: 'LEAD_UPDATED',
            note:
              notesChanged && !detailFieldsChanged
                ? data.notes ?? 'Lead notes updated'
                : 'Lead details updated',
          },
        });
      }

      const updatedRow = await tx.lead.findUniqueOrThrow({
        where: { id },
        select: leadSelect,
      });

      return mapLeadRow(updatedRow);
    });
  }

  async assignLead(
    leadId: string,
    employeeId: string,
    adminId: string,
    note?: string
  ): Promise<AssignLeadResult> {
    return prisma.$transaction(async (tx) => {
      const existing = await tx.lead.findUnique({
        where: { id: leadId },
        select: {
          id: true,
          fullName: true,
          phone: true,
          assignedToId: true,
        },
      });

      if (!existing) {
        throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
      }

      const employee = await validateAssignableEmployee(tx, employeeId);

      if (existing.assignedToId === employee.id) {
        throw new AppError(
          'Lead is already assigned to this employee',
          400,
          'LEAD_ALREADY_ASSIGNED'
        );
      }

      const isReassignment = existing.assignedToId !== null;
      const now = new Date();

      const updatedLead = await tx.lead.update({
        where: { id: leadId },
        data: {
          assignedToId: employee.id,
          assignedById: adminId,
          assignedAt: now,
        },
        select: leadSelect,
      });

      await tx.leadHistory.create({
        data: {
          leadId,
          changedById: adminId,
          action: isReassignment ? 'REASSIGNED' : 'ASSIGNED',
          previousAssigneeId: existing.assignedToId,
          newAssigneeId: employee.id,
          note:
            note ??
            (isReassignment
              ? `Lead reassigned to ${employee.fullName}`
              : `Lead assigned to ${employee.fullName}`),
        },
      });

      const notification = await tx.notification.create({
        data: {
          recipientId: employee.id,
          type: NotificationType.LEAD_ASSIGNED,
          title: isReassignment ? 'Lead Reassigned to You' : 'New Lead Assigned',
          message: `You have been assigned lead "${existing.fullName}" (${existing.phone}).`,
          entityType: 'LEAD',
          entityId: leadId,
        },
        select: notificationSelect,
      });

      return {
        lead: mapLeadRow(updatedLead),
        notification,
        previousAssigneeId: existing.assignedToId,
        isReassignment,
      };
    });
  }

  async bulkAssignLeads(
    leadIds: string[],
    employeeId: string,
    adminId: string,
    note?: string
  ): Promise<BulkAssignLeadsResult> {
    const uniqueLeadIds = Array.from(new Set(leadIds));

    return prisma.$transaction(async (tx) => {
      const employee = await validateAssignableEmployee(tx, employeeId);

      const existingLeads = await tx.lead.findMany({
        where: { id: { in: uniqueLeadIds } },
        select: {
          id: true,
          fullName: true,
          phone: true,
          assignedToId: true,
        },
      });

      if (existingLeads.length !== uniqueLeadIds.length) {
        throw new AppError(
          'One or more leads were not found',
          404,
          'LEAD_NOT_FOUND'
        );
      }

      const leadsToAssign = existingLeads.filter(
        (lead) => lead.assignedToId !== employee.id
      );
      const skippedCount = existingLeads.length - leadsToAssign.length;

      if (leadsToAssign.length === 0) {
        return {
          assignedCount: 0,
          skippedCount,
          employeeId: employee.id,
          leads: [],
          notifications: [],
        };
      }

      const assignIds = leadsToAssign.map((lead) => lead.id);
      const now = new Date();

      await tx.lead.updateMany({
        where: { id: { in: assignIds } },
        data: {
          assignedToId: employee.id,
          assignedById: adminId,
          assignedAt: now,
        },
      });

      await tx.leadHistory.createMany({
        data: leadsToAssign.map((lead) => {
          const isReassignment = lead.assignedToId !== null;
          return {
            leadId: lead.id,
            changedById: adminId,
            action: isReassignment ? 'REASSIGNED' : 'ASSIGNED',
            previousAssigneeId: lead.assignedToId,
            newAssigneeId: employee.id,
            note:
              note ??
              (isReassignment
                ? `Bulk reassigned to ${employee.fullName}`
                : `Bulk assigned to ${employee.fullName}`),
          };
        }),
      });

      const notifications = await tx.notification.createManyAndReturn({
        data: leadsToAssign.map((lead) => ({
          recipientId: employee.id,
          type: NotificationType.LEAD_ASSIGNED,
          title:
            lead.assignedToId !== null
              ? 'Lead Reassigned to You'
              : 'New Lead Assigned',
          message: `You have been assigned lead "${lead.fullName}" (${lead.phone}).`,
          entityType: 'LEAD',
          entityId: lead.id,
        })),
        select: notificationSelect,
      });

      const updatedRows = await tx.lead.findMany({
        where: { id: { in: assignIds } },
        select: leadSelect,
        orderBy: { createdAt: 'desc' },
      });

      return {
        assignedCount: updatedRows.length,
        skippedCount,
        employeeId: employee.id,
        leads: updatedRows.map(mapLeadRow),
        notifications,
      };
    });
  }
}
