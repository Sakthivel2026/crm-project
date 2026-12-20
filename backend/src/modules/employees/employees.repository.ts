import { FollowUpStatus, Prisma, TaskStatus, UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  EmployeeDetailResult,
  EmployeeRecord,
  PaginatedEmployeesResult,
  UpdateEmployeeResult,
} from './employees.types';

const employeeSelect = {
  id: true,
  email: true,
  fullName: true,
  phone: true,
  role: true,
  isActive: true,
  lastLoginAt: true,
  createdAt: true,
  updatedAt: true,
} as const;

export class EmployeesRepository {
  async findEmployees(params: {
    page: number;
    limit: number;
    search?: string;
    isActive?: boolean;
  }): Promise<PaginatedEmployeesResult> {
    const where: Prisma.UserWhereInput = {
      role: UserRole.EMPLOYEE,
      ...(params.isActive !== undefined ? { isActive: params.isActive } : {}),
      ...(params.search
        ? {
            OR: [
              { fullName: { contains: params.search, mode: 'insensitive' } },
              { email: { contains: params.search, mode: 'insensitive' } },
              { phone: { contains: params.search, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const skip = getPaginationOffset(params.page, params.limit);

    const [employees, total] = await prisma.$transaction([
      prisma.user.findMany({
        where,
        select: employeeSelect,
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.user.count({ where }),
    ]);

    return {
      employees,
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findEmployeeDetailById(id: string): Promise<EmployeeDetailResult | null> {
    const now = new Date();

    const employee = await prisma.user.findFirst({
      where: { id, role: UserRole.EMPLOYEE },
      select: {
        ...employeeSelect,
        _count: {
          select: {
            assignedLeads: true,
            callLogs: true,
          },
        },
      },
    });

    if (!employee) {
      return null;
    }

    const [
      pendingFollowUpsCount,
      pendingTasksCount,
      completedTasksCount,
      reviewStats,
      activeSessionsCount,
    ] = await prisma.$transaction([
      prisma.followUp.count({
        where: { employeeId: id, status: FollowUpStatus.PENDING },
      }),
      prisma.task.count({
        where: {
          assignedToId: id,
          status: { in: [TaskStatus.PENDING, TaskStatus.IN_PROGRESS] },
        },
      }),
      prisma.task.count({
        where: { assignedToId: id, status: TaskStatus.COMPLETED },
      }),
      prisma.review.aggregate({
        where: { employeeId: id },
        _count: { _all: true },
        _avg: { rating: true },
      }),
      prisma.refreshSession.count({
        where: { userId: id, revokedAt: null, expiresAt: { gt: now } },
      }),
    ]);

    const { _count, ...employeeRecord } = employee;

    return {
      employee: employeeRecord,
      summary: {
        assignedLeadsCount: _count.assignedLeads,
        callsMadeCount: _count.callLogs,
        pendingFollowUpsCount,
        pendingTasksCount,
        completedTasksCount,
        reviewsCount: reviewStats._count._all,
        averageRating:
          reviewStats._avg.rating !== null
            ? Number(reviewStats._avg.rating.toFixed(2))
            : null,
        activeSessionsCount,
      },
    };
  }

  async updateEmployeeAndRevokeIfDeactivated(
    id: string,
    data: {
      fullName?: string;
      email?: string;
      phone?: string | null;
      isActive?: boolean;
    }
  ): Promise<UpdateEmployeeResult | null> {
    const now = new Date();

    return prisma.$transaction(async (tx) => {
      const existing = await tx.user.findFirst({
        where: { id, role: UserRole.EMPLOYEE },
        select: { id: true },
      });

      if (!existing) {
        return null;
      }

      const employee: EmployeeRecord = await tx.user.update({
        where: { id },
        data: {
          ...(data.fullName !== undefined ? { fullName: data.fullName } : {}),
          ...(data.email !== undefined ? { email: data.email } : {}),
          ...(data.phone !== undefined ? { phone: data.phone } : {}),
          ...(data.isActive !== undefined ? { isActive: data.isActive } : {}),
        },
        select: employeeSelect,
      });

      let revokedSessions = 0;
      if (data.isActive === false) {
        const revoked = await tx.refreshSession.updateMany({
          where: { userId: id, revokedAt: null },
          data: { revokedAt: now },
        });
        revokedSessions = revoked.count;
      }

      return {
        employee,
        revokedSessions,
      };
    });
  }
}
