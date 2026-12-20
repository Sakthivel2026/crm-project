import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { emitSocketEventToUser, SOCKET_EVENTS } from '../../sockets';
import { AuthenticatedUser } from '../../types/express';
import { TasksRepository } from './tasks.repository';
import {
  CreateTaskInput,
  ListTasksQuery,
  UpdateTaskInput,
  UpdateTaskStatusInput,
} from './tasks.schema';
import {
  DeletedTaskResult,
  PaginatedTasksResult,
  TaskRecord,
} from './tasks.types';

export class TasksService {
  constructor(
    private readonly repository: TasksRepository = new TasksRepository()
  ) {}

  private assertOwnership(task: TaskRecord, actor: AuthenticatedUser): void {
    if (actor.role === UserRole.EMPLOYEE && task.assignedToId !== actor.id) {
      throw new AppError(
        'You do not have permission to access this task',
        403,
        'FORBIDDEN'
      );
    }
  }

  async createTask(
    input: CreateTaskInput,
    actor: AuthenticatedUser
  ): Promise<TaskRecord> {
    const { task, notification } = await this.repository.createTask(
      {
        title: input.title,
        description: input.description,
        status: input.status,
        priority: input.priority,
        dueDate: input.dueDate,
        assignedToId: input.assignedToId,
        leadId: input.leadId,
        customerId: input.customerId,
      },
      actor.id
    );

    emitSocketEventToUser(task.assignedToId, SOCKET_EVENTS.TASK_ASSIGNED, {
      task,
      notification,
    });
    emitSocketEventToUser(task.assignedToId, SOCKET_EVENTS.NOTIFICATION_NEW, {
      notification,
    });

    return task;
  }

  async listTasks(
    query: ListTasksQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedTasksResult> {
    let effectiveAssignedToId = query.assignedToId;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.assignedToId !== undefined &&
        query.assignedToId !== actor.id
      ) {
        throw new AppError(
          'Employees can only view their own assigned tasks',
          403,
          'FORBIDDEN'
        );
      }
      effectiveAssignedToId = actor.id;
    }

    return this.repository.findTasks({
      page: query.page,
      limit: query.limit,
      search: query.search,
      status: query.status,
      priority: query.priority,
      assignedToId: effectiveAssignedToId,
      leadId: query.leadId,
      customerId: query.customerId,
      dueFrom: query.dueFrom,
      dueTo: query.dueTo,
      overdue: query.overdue,
    });
  }

  async getTaskById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<TaskRecord> {
    const task = await this.repository.findTaskById(id);
    if (!task) {
      throw new AppError('Task not found', 404, 'TASK_NOT_FOUND');
    }

    this.assertOwnership(task, actor);
    return task;
  }

  async updateTask(
    id: string,
    input: UpdateTaskInput,
    actor: AuthenticatedUser
  ): Promise<TaskRecord> {
    const existing = await this.repository.findTaskById(id);
    if (!existing) {
      throw new AppError('Task not found', 404, 'TASK_NOT_FOUND');
    }

    this.assertOwnership(existing, actor);

    if (
      actor.role === UserRole.EMPLOYEE &&
      (input.assignedToId !== undefined ||
        input.title !== undefined ||
        input.priority !== undefined ||
        input.dueDate !== undefined ||
        input.leadId !== undefined ||
        input.customerId !== undefined)
    ) {
      throw new AppError(
        'Employees can only update status and description on their own assigned tasks',
        403,
        'FORBIDDEN'
      );
    }

    const { task, reassignmentNotification } = await this.repository.updateTask(
      id,
      {
        title: input.title,
        description: input.description,
        status: input.status,
        priority: input.priority,
        dueDate: input.dueDate,
        assignedToId: input.assignedToId,
        leadId: input.leadId,
        customerId: input.customerId,
      },
      actor
    );

    if (reassignmentNotification) {
      emitSocketEventToUser(task.assignedToId, SOCKET_EVENTS.TASK_ASSIGNED, {
        task,
        notification: reassignmentNotification,
      });
      emitSocketEventToUser(task.assignedToId, SOCKET_EVENTS.NOTIFICATION_NEW, {
        notification: reassignmentNotification,
      });
    }

    return task;
  }

  async updateTaskStatus(
    id: string,
    input: UpdateTaskStatusInput,
    actor: AuthenticatedUser
  ): Promise<TaskRecord> {
    const existing = await this.repository.findTaskById(id);
    if (!existing) {
      throw new AppError('Task not found', 404, 'TASK_NOT_FOUND');
    }

    this.assertOwnership(existing, actor);

    const { task } = await this.repository.updateTask(
      id,
      { status: input.status },
      actor
    );
    return task;
  }

  async deleteTask(id: string): Promise<DeletedTaskResult> {
    return this.repository.deleteTask(id);
  }
}
