import {
  LeadPriority,
  NotificationType,
  Prisma,
  TaskStatus,
  UserRole,
} from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  DeletedTaskResult,
  PaginatedTasksResult,
  TaskRecord,
} from './tasks.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

const taskSelect = {
  id: true,
  title: true,
  description: true,
  status: true,
  priority: true,
  dueDate: true,
  completedAt: true,
  assignedToId: true,
  assignedById: true,
  leadId: true,
  customerId: true,
  createdAt: true,
  updatedAt: true,
  assignedTo: { select: safeUserSelect },
  assignedBy: { select: safeUserSelect },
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

type NotificationPayload = Prisma.NotificationGetPayload<{
  select: typeof notificationSelect;
}>;

async function validateActiveEmployee(
  tx: Prisma.TransactionClient,
  employeeId: string
): Promise<{ id: string; fullName: string }> {
  const user = await tx.user.findUnique({
    where: { id: employeeId },
    select: { id: true, fullName: true, role: true, isActive: true },
  });

  if (!user) {
    throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
  }
  if (user.role !== UserRole.EMPLOYEE) {
    throw new AppError(
      'Tasks can only be assigned to employees',
      400,
      'INVALID_ASSIGNEE_ROLE'
    );
  }
  if (!user.isActive) {
    throw new AppError(
      'Cannot assign task to an inactive employee',
      400,
      'EMPLOYEE_INACTIVE'
    );
  }
  return { id: user.id, fullName: user.fullName };
}

function validateTaskStatusTransition(
  currentStatus: TaskStatus,
  nextStatus: TaskStatus
): void {
  if (currentStatus === nextStatus) {
    return;
  }

  const allowed: Record<TaskStatus, TaskStatus[]> = {
    [TaskStatus.PENDING]: [TaskStatus.IN_PROGRESS, TaskStatus.COMPLETED],
    [TaskStatus.IN_PROGRESS]: [TaskStatus.PENDING, TaskStatus.COMPLETED],
    [TaskStatus.COMPLETED]: [],
  };

  if (!allowed[currentStatus].includes(nextStatus)) {
    throw new AppError(
      `Invalid task status transition from ${currentStatus} to ${nextStatus}`,
      400,
      'INVALID_STATUS_TRANSITION'
    );
  }
}

export class TasksRepository {
  async createTask(
    data: {
      title: string;
      description?: string | null;
      status?: TaskStatus;
      priority?: LeadPriority;
      dueDate?: Date | null;
      assignedToId: string;
      leadId?: string | null;
      customerId?: string | null;
    },
    adminId: string
  ): Promise<{ task: TaskRecord; notification: NotificationPayload }> {
    return prisma.$transaction(async (tx) => {
      await validateActiveEmployee(tx, data.assignedToId);

      let leadCustomerId: string | null = null;
      if (data.leadId) {
        const lead = await tx.lead.findUnique({
          where: { id: data.leadId },
          select: { id: true, customerId: true },
        });
        if (!lead) {
          throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
        }
        leadCustomerId = lead.customerId;
      }

      if (
        data.customerId &&
        leadCustomerId &&
        leadCustomerId !== data.customerId
      ) {
        throw new AppError(
          'Provided customerId does not match the customer linked to this lead',
          400,
          'LEAD_CUSTOMER_MISMATCH'
        );
      }

      const resolvedCustomerId =
        data.customerId !== undefined ? data.customerId : leadCustomerId;
      if (resolvedCustomerId) {
        const customer = await tx.customer.findUnique({
          where: { id: resolvedCustomerId },
          select: { id: true },
        });
        if (!customer) {
          throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
        }
      }

      const status = data.status ?? TaskStatus.PENDING;
      const now = new Date();

      const task = await tx.task.create({
        data: {
          title: data.title,
          description: data.description ?? null,
          status,
          priority: data.priority ?? LeadPriority.MEDIUM,
          dueDate: data.dueDate ?? null,
          completedAt: status === TaskStatus.COMPLETED ? now : null,
          assignedToId: data.assignedToId,
          assignedById: adminId,
          leadId: data.leadId ?? null,
          customerId: resolvedCustomerId ?? null,
        },
        select: taskSelect,
      });

      const notification = await tx.notification.create({
        data: {
          recipientId: data.assignedToId,
          type: NotificationType.TASK_ASSIGNED,
          title: 'New Task Assigned',
          message: `You have been assigned task "${task.title}".`,
          entityType: 'TASK',
          entityId: task.id,
        },
        select: notificationSelect,
      });

      if (task.leadId) {
        await tx.leadHistory.create({
          data: {
            leadId: task.leadId,
            changedById: adminId,
            action: 'TASK_ASSIGNED',
            note: `Task assigned: ${task.title}`,
          },
        });
      }

      return { task, notification };
    });
  }

  async findTasks(params: {
    page: number;
    limit: number;
    search?: string;
    status?: TaskStatus;
    priority?: LeadPriority;
    assignedToId?: string;
    leadId?: string;
    customerId?: string;
    dueFrom?: Date;
    dueTo?: Date;
    overdue?: boolean;
  }): Promise<PaginatedTasksResult> {
    const andClauses: Prisma.TaskWhereInput[] = [];

    if (params.assignedToId) {
      andClauses.push({ assignedToId: params.assignedToId });
    }
    if (params.status) {
      andClauses.push({ status: params.status });
    }
    if (params.priority) {
      andClauses.push({ priority: params.priority });
    }
    if (params.leadId) {
      andClauses.push({ leadId: params.leadId });
    }
    if (params.customerId) {
      andClauses.push({ customerId: params.customerId });
    }
    if (params.dueFrom || params.dueTo) {
      andClauses.push({
        dueDate: {
          ...(params.dueFrom ? { gte: params.dueFrom } : {}),
          ...(params.dueTo ? { lte: params.dueTo } : {}),
        },
      });
    }
    if (params.overdue !== undefined) {
      const now = new Date();
      if (params.overdue) {
        andClauses.push({
          status: { in: [TaskStatus.PENDING, TaskStatus.IN_PROGRESS] },
          dueDate: { lt: now },
        });
      } else {
        andClauses.push({
          OR: [
            { status: TaskStatus.COMPLETED },
            { dueDate: null },
            { dueDate: { gte: now } },
          ],
        });
      }
    }
    if (params.search) {
      andClauses.push({
        OR: [
          { title: { contains: params.search, mode: 'insensitive' } },
          { description: { contains: params.search, mode: 'insensitive' } },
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

    const where: Prisma.TaskWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [tasks, total] = await prisma.$transaction([
      prisma.task.findMany({
        where,
        select: taskSelect,
        orderBy: [{ dueDate: 'asc' }, { createdAt: 'desc' }],
        skip,
        take: params.limit,
      }),
      prisma.task.count({ where }),
    ]);

    return {
      tasks,
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async findTaskById(id: string): Promise<TaskRecord | null> {
    return prisma.task.findUnique({
      where: { id },
      select: taskSelect,
    });
  }

  async updateTask(
    id: string,
    data: {
      title?: string;
      description?: string | null;
      status?: TaskStatus;
      priority?: LeadPriority;
      dueDate?: Date | null;
      assignedToId?: string;
      leadId?: string | null;
      customerId?: string | null;
    },
    actor: AuthenticatedUser
  ): Promise<{
    task: TaskRecord;
    reassignmentNotification: NotificationPayload | null;
  }> {
    return prisma.$transaction(async (tx) => {
      const existing = await tx.task.findUnique({
        where: { id },
        select: {
          id: true,
          title: true,
          status: true,
          assignedToId: true,
          leadId: true,
          customerId: true,
        },
      });

      if (!existing) {
        throw new AppError('Task not found', 404, 'TASK_NOT_FOUND');
      }

      if (actor.role === UserRole.EMPLOYEE) {
        if (existing.assignedToId !== actor.id) {
          throw new AppError(
            'You do not have permission to update this task',
            403,
            'FORBIDDEN'
          );
        }

        const attemptedRestricted =
          data.assignedToId !== undefined ||
          data.title !== undefined ||
          data.priority !== undefined ||
          data.dueDate !== undefined ||
          data.leadId !== undefined ||
          data.customerId !== undefined;

        if (attemptedRestricted) {
          throw new AppError(
            'Employees can only update status and description on their own assigned tasks',
            403,
            'FORBIDDEN'
          );
        }
      }

      const nextStatus = data.status ?? existing.status;
      validateTaskStatusTransition(existing.status, nextStatus);

      if (
        data.assignedToId !== undefined &&
        data.assignedToId !== existing.assignedToId
      ) {
        await validateActiveEmployee(tx, data.assignedToId);
      }

      const effectiveLeadId =
        data.leadId !== undefined ? data.leadId : existing.leadId;
      let leadCustomerId: string | null = null;
      if (effectiveLeadId) {
        const lead = await tx.lead.findUnique({
          where: { id: effectiveLeadId },
          select: { id: true, customerId: true },
        });
        if (!lead) {
          throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
        }
        leadCustomerId = lead.customerId;
      }

      const effectiveCustomerId =
        data.customerId !== undefined ? data.customerId : existing.customerId;
      if (
        effectiveCustomerId &&
        leadCustomerId &&
        leadCustomerId !== effectiveCustomerId
      ) {
        throw new AppError(
          'Provided customerId does not match the customer linked to this lead',
          400,
          'LEAD_CUSTOMER_MISMATCH'
        );
      }

      if (data.customerId !== undefined && data.customerId !== null) {
        const customer = await tx.customer.findUnique({
          where: { id: data.customerId },
          select: { id: true },
        });
        if (!customer) {
          throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
        }
      }

      const statusChanged = nextStatus !== existing.status;
      const now = new Date();
      const reassigned =
        data.assignedToId !== undefined &&
        data.assignedToId !== existing.assignedToId;

      const updated = await tx.task.update({
        where: { id },
        data: {
          ...(data.title !== undefined ? { title: data.title } : {}),
          ...(data.description !== undefined
            ? { description: data.description }
            : {}),
          ...(data.status !== undefined ? { status: data.status } : {}),
          ...(data.priority !== undefined ? { priority: data.priority } : {}),
          ...(data.dueDate !== undefined ? { dueDate: data.dueDate } : {}),
          ...(data.assignedToId !== undefined
            ? { assignedToId: data.assignedToId, assignedById: actor.id }
            : {}),
          ...(data.leadId !== undefined ? { leadId: data.leadId } : {}),
          ...(data.customerId !== undefined
            ? { customerId: data.customerId }
            : {}),
          ...(statusChanged && nextStatus === TaskStatus.COMPLETED
            ? { completedAt: now }
            : {}),
        },
        select: taskSelect,
      });

      let reassignmentNotification: NotificationPayload | null = null;
      if (reassigned && data.assignedToId) {
        reassignmentNotification = await tx.notification.create({
          data: {
            recipientId: data.assignedToId,
            type: NotificationType.TASK_ASSIGNED,
            title: 'Task Assigned to You',
            message: `You have been assigned task "${updated.title}".`,
            entityType: 'TASK',
            entityId: updated.id,
          },
          select: notificationSelect,
        });
      }

      if (statusChanged && nextStatus === TaskStatus.COMPLETED && updated.leadId) {
        await tx.leadHistory.create({
          data: {
            leadId: updated.leadId,
            changedById: actor.id,
            action: 'TASK_COMPLETED',
            note: `Task completed: ${updated.title}`,
          },
        });
      }

      return { task: updated, reassignmentNotification };
    });
  }

  async deleteTask(id: string): Promise<DeletedTaskResult> {
    const existing = await prisma.task.findUnique({
      where: { id },
      select: { id: true },
    });

    if (!existing) {
      throw new AppError('Task not found', 404, 'TASK_NOT_FOUND');
    }

    await prisma.task.delete({ where: { id } });
    return { id: existing.id, deleted: true };
  }
}
