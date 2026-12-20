import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { emitSocketEventToUser, SOCKET_EVENTS } from '../../sockets';
import { AuthenticatedUser } from '../../types/express';
import { FollowUpsRepository } from './follow-ups.repository';
import {
  CreateFollowUpInput,
  ListFollowUpsQuery,
  UpdateFollowUpInput,
  UpdateFollowUpStatusInput,
} from './follow-ups.schema';
import {
  DeletedFollowUpResult,
  FollowUpRecord,
  PaginatedFollowUpsResult,
} from './follow-ups.types';

function assertFutureScheduledAt(scheduledAt: Date): void {
  if (scheduledAt.getTime() <= Date.now()) {
    throw new AppError(
      'Follow-up scheduledAt must be in the future',
      400,
      'INVALID_SCHEDULE_DATE'
    );
  }
}

export class FollowUpsService {
  constructor(
    private readonly repository: FollowUpsRepository = new FollowUpsRepository()
  ) {}

  private assertOwnership(
    followUp: FollowUpRecord,
    actor: AuthenticatedUser
  ): void {
    if (
      actor.role === UserRole.EMPLOYEE &&
      followUp.lead.assignedToId !== actor.id
    ) {
      throw new AppError(
        'You can only access follow-ups for leads currently assigned to you',
        403,
        'FORBIDDEN'
      );
    }
  }

  private emitFollowUpUpdated(
    action: 'CREATED' | 'UPDATED' | 'STATUS_CHANGED',
    followUp: FollowUpRecord
  ): void {
    const targetUserId = followUp.lead.assignedToId ?? followUp.employeeId;
    emitSocketEventToUser(targetUserId, SOCKET_EVENTS.FOLLOW_UP_UPDATED, {
      action,
      followUp,
    });
  }

  async createFollowUp(
    input: CreateFollowUpInput,
    actor: AuthenticatedUser
  ): Promise<FollowUpRecord> {
    if (
      actor.role === UserRole.EMPLOYEE &&
      input.employeeId !== undefined &&
      input.employeeId !== actor.id
    ) {
      throw new AppError(
        'Employees can only schedule follow-ups for themselves',
        403,
        'FORBIDDEN'
      );
    }

    assertFutureScheduledAt(input.scheduledAt);

    const created = await this.repository.createFollowUp(
      {
        leadId: input.leadId,
        customerId: input.customerId,
        callLogId: input.callLogId,
        employeeId: input.employeeId,
        scheduledAt: input.scheduledAt,
        notes: input.notes,
      },
      actor
    );

    this.emitFollowUpUpdated('CREATED', created);
    return created;
  }

  async listFollowUps(
    query: ListFollowUpsQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedFollowUpsResult> {
    let assignedToIdFilter: string | undefined;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.employeeId !== undefined &&
        query.employeeId !== actor.id
      ) {
        throw new AppError(
          'Employees can only view follow-ups for their assigned leads',
          403,
          'FORBIDDEN'
        );
      }
      assignedToIdFilter = actor.id;
    }

    return this.repository.findFollowUps({
      page: query.page,
      limit: query.limit,
      search: query.search,
      status: query.status,
      employeeId:
        actor.role === UserRole.ADMIN ? query.employeeId : undefined,
      assignedToId: assignedToIdFilter,
      leadId: query.leadId,
      customerId: query.customerId,
      dateFrom: query.dateFrom,
      dateTo: query.dateTo,
      overdue: query.overdue,
    });
  }

  async getFollowUpById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<FollowUpRecord> {
    const followUp = await this.repository.findFollowUpById(id);
    if (!followUp) {
      throw new AppError('Follow-up not found', 404, 'FOLLOW_UP_NOT_FOUND');
    }

    this.assertOwnership(followUp, actor);
    return followUp;
  }

  async updateFollowUp(
    id: string,
    input: UpdateFollowUpInput,
    actor: AuthenticatedUser
  ): Promise<FollowUpRecord> {
    if (input.scheduledAt !== undefined) {
      assertFutureScheduledAt(input.scheduledAt);
    }

    const existing = await this.repository.findFollowUpById(id);
    if (!existing) {
      throw new AppError('Follow-up not found', 404, 'FOLLOW_UP_NOT_FOUND');
    }
    this.assertOwnership(existing, actor);

    const updated = await this.repository.updateFollowUp(
      id,
      {
        scheduledAt: input.scheduledAt,
        status: input.status,
        notes: input.notes,
      },
      actor
    );

    this.emitFollowUpUpdated('UPDATED', updated);
    return updated;
  }

  async updateFollowUpStatus(
    id: string,
    input: UpdateFollowUpStatusInput,
    actor: AuthenticatedUser
  ): Promise<FollowUpRecord> {
    if (input.scheduledAt !== undefined) {
      assertFutureScheduledAt(input.scheduledAt);
    }

    const existing = await this.repository.findFollowUpById(id);
    if (!existing) {
      throw new AppError('Follow-up not found', 404, 'FOLLOW_UP_NOT_FOUND');
    }
    this.assertOwnership(existing, actor);

    const updated = await this.repository.updateFollowUp(
      id,
      {
        status: input.status,
        notes: input.notes,
        scheduledAt: input.scheduledAt,
      },
      actor
    );

    this.emitFollowUpUpdated('STATUS_CHANGED', updated);
    return updated;
  }

  async deleteFollowUp(
    id: string,
    actor: AuthenticatedUser
  ): Promise<DeletedFollowUpResult> {
    const existing = await this.repository.findFollowUpById(id);
    if (!existing) {
      throw new AppError('Follow-up not found', 404, 'FOLLOW_UP_NOT_FOUND');
    }
    this.assertOwnership(existing, actor);

    const result = await this.repository.deleteFollowUp(id, actor);
    const targetUserId = result.leadAssignedToId ?? result.employeeId;
    emitSocketEventToUser(targetUserId, SOCKET_EVENTS.FOLLOW_UP_UPDATED, {
      action: 'DELETED',
      followUpId: result.id,
      leadId: result.leadId,
    });

    return result;
  }
}
