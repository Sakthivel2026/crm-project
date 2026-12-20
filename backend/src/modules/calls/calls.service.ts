import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { CallsRepository } from './calls.repository';
import { CreateCallInput, ListCallsQuery } from './calls.schema';
import { CallLogRecord, PaginatedCallsResult } from './calls.types';

export class CallsService {
  constructor(
    private readonly repository: CallsRepository = new CallsRepository()
  ) {}

  async createCall(
    input: CreateCallInput,
    actor: AuthenticatedUser
  ): Promise<CallLogRecord> {
    return this.repository.createCall(
      {
        phoneNumber: input.phoneNumber,
        outcome: input.outcome,
        durationSeconds: input.durationSeconds,
        notes: input.notes,
        calledAt: input.calledAt,
        leadId: input.leadId,
        customerId: input.customerId,
        employeeId: input.employeeId,
      },
      actor
    );
  }

  async listCalls(
    query: ListCallsQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedCallsResult> {
    let effectiveEmployeeId = query.employeeId;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.employeeId !== undefined &&
        query.employeeId !== actor.id
      ) {
        throw new AppError(
          'Employees can only view their own call history',
          403,
          'FORBIDDEN'
        );
      }
      effectiveEmployeeId = actor.id;
    }

    return this.repository.findCalls({
      page: query.page,
      limit: query.limit,
      search: query.search,
      outcome: query.outcome,
      employeeId: effectiveEmployeeId,
      leadId: query.leadId,
      customerId: query.customerId,
      hasRecording: query.hasRecording,
      dateFrom: query.dateFrom,
      dateTo: query.dateTo,
    });
  }

  async getCallById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<CallLogRecord> {
    return this.repository.findCallById(id, actor);
  }
}
