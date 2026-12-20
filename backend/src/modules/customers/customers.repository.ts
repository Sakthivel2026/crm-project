import { Prisma, UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AuthenticatedUser } from '../../types/express';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  CustomerDetailResult,
  CustomerHistoryResult,
  CustomerRecord,
  CustomerSummaryCounts,
  CustomerTimelineItem,
  PaginatedCustomersResult,
} from './customers.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

const customerDetailSelect = {
  id: true,
  fullName: true,
  companyName: true,
  email: true,
  phone: true,
  alternatePhone: true,
  address: true,
  city: true,
  notes: true,
  createdById: true,
  createdBy: {
    select: safeUserSelect,
  },
  createdAt: true,
  updatedAt: true,
} as const;

export type AccessResult<T> =
  | { status: 'OK'; data: T }
  | { status: 'NOT_FOUND' }
  | { status: 'FORBIDDEN' };

function buildEmployeeCustomerAccessWhere(
  employeeId: string
): Prisma.CustomerWhereInput {
  return {
    OR: [
      { createdById: employeeId },
      { leads: { some: { assignedToId: employeeId } } },
      { callLogs: { some: { employeeId } } },
      { followUps: { some: { employeeId } } },
      { tasks: { some: { assignedToId: employeeId } } },
    ],
  };
}

export class CustomersRepository {
  private async checkCustomerAccess(
    tx: Prisma.TransactionClient,
    customerId: string,
    actor: AuthenticatedUser
  ): Promise<'OK' | 'NOT_FOUND' | 'FORBIDDEN'> {
    const existing = await tx.customer.findUnique({
      where: { id: customerId },
      select: { id: true },
    });

    if (!existing) {
      return 'NOT_FOUND';
    }

    if (actor.role === UserRole.ADMIN) {
      return 'OK';
    }

    const accessible = await tx.customer.findFirst({
      where: {
        id: customerId,
        ...buildEmployeeCustomerAccessWhere(actor.id),
      },
      select: { id: true },
    });

    return accessible ? 'OK' : 'FORBIDDEN';
  }

  private async getCustomerSummaryCounts(
    tx: Prisma.TransactionClient,
    customerId: string,
    actor: AuthenticatedUser
  ): Promise<CustomerSummaryCounts> {
    const isAdmin = actor.role === UserRole.ADMIN;

    const [leadsCount, callLogsCount, followUpsCount, tasksCount] =
      await Promise.all([
        tx.lead.count({
          where: {
            customerId,
            ...(isAdmin ? {} : { assignedToId: actor.id }),
          },
        }),
        tx.callLog.count({
          where: {
            customerId,
            ...(isAdmin ? {} : { employeeId: actor.id }),
          },
        }),
        tx.followUp.count({
          where: {
            customerId,
            ...(isAdmin ? {} : { employeeId: actor.id }),
          },
        }),
        tx.task.count({
          where: {
            customerId,
            ...(isAdmin ? {} : { assignedToId: actor.id }),
          },
        }),
      ]);

    return {
      leadsCount,
      callLogsCount,
      followUpsCount,
      tasksCount,
    };
  }

  async createCustomer(
    data: {
      fullName: string;
      phone: string;
      companyName?: string | null;
      email?: string | null;
      alternatePhone?: string | null;
      address?: string | null;
      city?: string | null;
      notes?: string | null;
    },
    createdById: string
  ): Promise<CustomerDetailResult> {
    const customer: CustomerRecord = await prisma.customer.create({
      data: {
        fullName: data.fullName,
        phone: data.phone,
        companyName: data.companyName ?? null,
        email: data.email ?? null,
        alternatePhone: data.alternatePhone ?? null,
        address: data.address ?? null,
        city: data.city ?? null,
        notes: data.notes ?? null,
        createdById,
      },
      select: customerDetailSelect,
    });

    return {
      customer,
      summary: {
        leadsCount: 0,
        callLogsCount: 0,
        followUpsCount: 0,
        tasksCount: 0,
      },
    };
  }

  async findCustomers(
    params: {
      page: number;
      limit: number;
      search?: string;
      city?: string;
    },
    actor: AuthenticatedUser
  ): Promise<PaginatedCustomersResult> {
    const andClauses: Prisma.CustomerWhereInput[] = [];

    if (actor.role === UserRole.EMPLOYEE) {
      andClauses.push(buildEmployeeCustomerAccessWhere(actor.id));
    }

    if (params.city) {
      andClauses.push({
        city: { contains: params.city, mode: 'insensitive' },
      });
    }

    if (params.search) {
      andClauses.push({
        OR: [
          { fullName: { contains: params.search, mode: 'insensitive' } },
          { companyName: { contains: params.search, mode: 'insensitive' } },
          { email: { contains: params.search, mode: 'insensitive' } },
          { phone: { contains: params.search, mode: 'insensitive' } },
          { city: { contains: params.search, mode: 'insensitive' } },
        ],
      });
    }

    const where: Prisma.CustomerWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);
    const isAdmin = actor.role === UserRole.ADMIN;

    const [rows, total] = await prisma.$transaction([
      prisma.customer.findMany({
        where,
        select: {
          id: true,
          fullName: true,
          companyName: true,
          email: true,
          phone: true,
          city: true,
          createdAt: true,
          updatedAt: true,
          _count: {
            select: {
              leads: isAdmin ? true : { where: { assignedToId: actor.id } },
              callLogs: isAdmin ? true : { where: { employeeId: actor.id } },
              followUps: isAdmin ? true : { where: { employeeId: actor.id } },
              tasks: isAdmin ? true : { where: { assignedToId: actor.id } },
            },
          },
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.customer.count({ where }),
    ]);

    return {
      customers: rows.map(({ _count, ...customer }) => ({
        ...customer,
        summary: {
          leadsCount: _count.leads,
          callLogsCount: _count.callLogs,
          followUpsCount: _count.followUps,
          tasksCount: _count.tasks,
        },
      })),
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findCustomerDetailById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<AccessResult<CustomerDetailResult>> {
    return prisma.$transaction(async (tx) => {
      const access = await this.checkCustomerAccess(tx, id, actor);
      if (access !== 'OK') {
        return { status: access };
      }

      const [customer, summary] = await Promise.all([
        tx.customer.findUniqueOrThrow({
          where: { id },
          select: customerDetailSelect,
        }),
        this.getCustomerSummaryCounts(tx, id, actor),
      ]);

      return {
        status: 'OK',
        data: { customer, summary },
      };
    });
  }

  async updateCustomerById(
    id: string,
    data: {
      fullName?: string;
      phone?: string;
      companyName?: string | null;
      email?: string | null;
      alternatePhone?: string | null;
      address?: string | null;
      city?: string | null;
      notes?: string | null;
    },
    actor: AuthenticatedUser
  ): Promise<AccessResult<CustomerDetailResult>> {
    return prisma.$transaction(async (tx) => {
      const access = await this.checkCustomerAccess(tx, id, actor);
      if (access !== 'OK') {
        return { status: access };
      }

      const customer = await tx.customer.update({
        where: { id },
        data: {
          ...(data.fullName !== undefined ? { fullName: data.fullName } : {}),
          ...(data.phone !== undefined ? { phone: data.phone } : {}),
          ...(data.companyName !== undefined
            ? { companyName: data.companyName }
            : {}),
          ...(data.email !== undefined ? { email: data.email } : {}),
          ...(data.alternatePhone !== undefined
            ? { alternatePhone: data.alternatePhone }
            : {}),
          ...(data.address !== undefined ? { address: data.address } : {}),
          ...(data.city !== undefined ? { city: data.city } : {}),
          ...(data.notes !== undefined ? { notes: data.notes } : {}),
        },
        select: customerDetailSelect,
      });

      const summary = await this.getCustomerSummaryCounts(tx, id, actor);

      return {
        status: 'OK',
        data: { customer, summary },
      };
    });
  }

  async findCustomerHistoryById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<AccessResult<CustomerHistoryResult>> {
    return prisma.$transaction(async (tx) => {
      const access = await this.checkCustomerAccess(tx, id, actor);
      if (access !== 'OK') {
        return { status: access };
      }

      const isAdmin = actor.role === UserRole.ADMIN;

      const customer = await tx.customer.findUniqueOrThrow({
        where: { id },
        select: {
          id: true,
          fullName: true,
          companyName: true,
          phone: true,
          email: true,
        },
      });

      const [leads, leadHistory, callLogs, followUps, tasks] = await Promise.all(
        [
          tx.lead.findMany({
            where: {
              customerId: id,
              ...(isAdmin ? {} : { assignedToId: actor.id }),
            },
            select: {
              id: true,
              fullName: true,
              status: true,
              priority: true,
              assignedTo: { select: safeUserSelect },
              createdAt: true,
            },
            orderBy: { createdAt: 'desc' },
          }),
          tx.leadHistory.findMany({
            where: {
              lead: {
                customerId: id,
                ...(isAdmin ? {} : { assignedToId: actor.id }),
              },
            },
            select: {
              id: true,
              leadId: true,
              action: true,
              previousStatus: true,
              newStatus: true,
              note: true,
              changedBy: { select: safeUserSelect },
              createdAt: true,
            },
            orderBy: { createdAt: 'desc' },
          }),
          tx.callLog.findMany({
            where: {
              customerId: id,
              ...(isAdmin ? {} : { employeeId: actor.id }),
            },
            select: {
              id: true,
              leadId: true,
              phoneNumber: true,
              outcome: true,
              durationSeconds: true,
              notes: true,
              employee: { select: safeUserSelect },
              calledAt: true,
            },
            orderBy: { calledAt: 'desc' },
          }),
          tx.followUp.findMany({
            where: {
              customerId: id,
              ...(isAdmin ? {} : { employeeId: actor.id }),
            },
            select: {
              id: true,
              leadId: true,
              scheduledAt: true,
              status: true,
              notes: true,
              employee: { select: safeUserSelect },
              completedAt: true,
            },
            orderBy: { scheduledAt: 'desc' },
          }),
          tx.task.findMany({
            where: {
              customerId: id,
              ...(isAdmin ? {} : { assignedToId: actor.id }),
            },
            select: {
              id: true,
              title: true,
              status: true,
              priority: true,
              dueDate: true,
              assignedTo: { select: safeUserSelect },
              completedAt: true,
            },
            orderBy: { createdAt: 'desc' },
          }),
        ]
      );

      const timeline: CustomerTimelineItem[] = [
        ...leadHistory.map((item) => ({
          type: 'LEAD_HISTORY' as const,
          id: item.id,
          occurredAt: item.createdAt,
          title: `Lead ${item.action}`,
          description: item.note,
          metadata: {
            leadId: item.leadId,
            action: item.action,
            previousStatus: item.previousStatus,
            newStatus: item.newStatus,
            changedBy: item.changedBy,
          },
        })),
        ...callLogs.map((call) => ({
          type: 'CALL' as const,
          id: call.id,
          occurredAt: call.calledAt,
          title: `Call (${call.outcome})`,
          description: call.notes,
          metadata: {
            leadId: call.leadId,
            phoneNumber: call.phoneNumber,
            outcome: call.outcome,
            durationSeconds: call.durationSeconds,
            employee: call.employee,
          },
        })),
        ...followUps.map((followUp) => ({
          type: 'FOLLOW_UP' as const,
          id: followUp.id,
          occurredAt: followUp.scheduledAt,
          title: `Follow-up (${followUp.status})`,
          description: followUp.notes,
          metadata: {
            leadId: followUp.leadId,
            status: followUp.status,
            completedAt: followUp.completedAt,
            employee: followUp.employee,
          },
        })),
        ...tasks.map((task) => ({
          type: 'TASK' as const,
          id: task.id,
          occurredAt: task.completedAt ?? task.dueDate ?? new Date(0),
          title: `Task: ${task.title}`,
          description: `Status: ${task.status}`,
          metadata: {
            status: task.status,
            priority: task.priority,
            dueDate: task.dueDate,
            completedAt: task.completedAt,
            assignedTo: task.assignedTo,
          },
        })),
      ].sort((a, b) => b.occurredAt.getTime() - a.occurredAt.getTime());

      return {
        status: 'OK',
        data: {
          customer,
          leads,
          leadHistory,
          callLogs,
          followUps,
          tasks,
          timeline,
        },
      };
    });
  }
}
