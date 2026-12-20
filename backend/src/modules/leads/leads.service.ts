import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { emitSocketEventToUser, SOCKET_EVENTS } from '../../sockets';
import { AuthenticatedUser } from '../../types/express';
import { LeadsRepository } from './leads.repository';
import {
  AssignLeadInput,
  BulkAssignLeadsInput,
  CreateLeadInput,
  ListLeadHistoryQuery,
  ListLeadsQuery,
  UpdateLeadInput,
} from './leads.schema';
import {
  AssignLeadResult,
  BulkAssignLeadsResult,
  LeadRecord,
  PaginatedLeadHistoryResult,
  PaginatedLeadsResult,
} from './leads.types';

export class LeadsService {
  constructor(
    private readonly repository: LeadsRepository = new LeadsRepository()
  ) {}

  async createLead(
    input: CreateLeadInput,
    actor: AuthenticatedUser
  ): Promise<LeadRecord> {
    const { lead, notification } = await this.repository.createLead(
      {
        fullName: input.fullName,
        phone: input.phone,
        companyName: input.companyName,
        email: input.email,
        source: input.source,
        notes: input.notes,
        status: input.status,
        priority: input.priority,
        customerId: input.customerId,
        assignedToId: input.assignedToId,
      },
      actor.id
    );

    if (lead.assignedToId && notification) {
      emitSocketEventToUser(lead.assignedToId, SOCKET_EVENTS.LEAD_ASSIGNED, {
        lead,
        notification,
        assignedById: actor.id,
        previousAssigneeId: null,
        isReassignment: false,
      });

      emitSocketEventToUser(lead.assignedToId, SOCKET_EVENTS.NOTIFICATION_NEW, {
        notification,
      });
    }

    return lead;
  }

  async listLeads(
    query: ListLeadsQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedLeadsResult> {
    let effectiveAssignedToId = query.assignedToId;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.unassigned === true ||
        (query.assignedToId !== undefined && query.assignedToId !== actor.id)
      ) {
        throw new AppError(
          'Employees can only view leads assigned to themselves',
          403,
          'FORBIDDEN'
        );
      }
      effectiveAssignedToId = actor.id;
    }

    return this.repository.findLeads({
      page: query.page,
      limit: query.limit,
      search: query.search,
      status: query.status,
      priority: query.priority,
      assignedToId: effectiveAssignedToId,
      customerId: query.customerId,
      unassigned:
        actor.role === UserRole.EMPLOYEE ? undefined : query.unassigned,
    });
  }

  async getLeadById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<LeadRecord> {
    return this.repository.findLeadById(id, actor);
  }

  async getLeadHistory(
    id: string,
    query: ListLeadHistoryQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedLeadHistoryResult> {
    return this.repository.findLeadHistory(
      id,
      { page: query.page, limit: query.limit },
      actor
    );
  }

  async updateLead(
    id: string,
    input: UpdateLeadInput,
    actor: AuthenticatedUser
  ): Promise<LeadRecord> {
    return this.repository.updateLead(
      id,
      {
        fullName: input.fullName,
        phone: input.phone,
        companyName: input.companyName,
        email: input.email,
        source: input.source,
        notes: input.notes,
        status: input.status,
        priority: input.priority,
        customerId: input.customerId,
        lastContactedAt: input.lastContactedAt,
      },
      actor
    );
  }

  async assignLead(
    leadId: string,
    input: AssignLeadInput,
    actor: AuthenticatedUser
  ): Promise<AssignLeadResult> {
    const result = await this.repository.assignLead(
      leadId,
      input.employeeId,
      actor.id,
      input.note
    );

    emitSocketEventToUser(input.employeeId, SOCKET_EVENTS.LEAD_ASSIGNED, {
      lead: result.lead,
      notification: result.notification,
      assignedById: actor.id,
      previousAssigneeId: result.previousAssigneeId,
      isReassignment: result.isReassignment,
    });

    emitSocketEventToUser(input.employeeId, SOCKET_EVENTS.NOTIFICATION_NEW, {
      notification: result.notification,
    });

    return result;
  }

  async bulkAssignLeads(
    input: BulkAssignLeadsInput,
    actor: AuthenticatedUser
  ): Promise<BulkAssignLeadsResult> {
    const result = await this.repository.bulkAssignLeads(
      input.leadIds,
      input.employeeId,
      actor.id,
      input.note
    );

    if (result.assignedCount > 0) {
      emitSocketEventToUser(input.employeeId, SOCKET_EVENTS.LEADS_ASSIGNED, {
        employeeId: result.employeeId,
        assignedById: actor.id,
        assignedCount: result.assignedCount,
        skippedCount: result.skippedCount,
        leads: result.leads,
        notifications: result.notifications,
      });

      emitSocketEventToUser(input.employeeId, SOCKET_EVENTS.NOTIFICATION_NEW, {
        count: result.notifications.length,
        notifications: result.notifications,
      });
    }

    return result;
  }
}
