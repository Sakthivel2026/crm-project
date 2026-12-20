import {
  CallOutcome,
  FollowUpStatus,
  LeadPriority,
  LeadStatus,
} from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';
import { SafeUserSummary } from '../customers/customers.types';

export interface FollowUpRecord {
  id: string;
  leadId: string;
  customerId: string | null;
  employeeId: string;
  callLogId: string | null;
  scheduledAt: Date;
  status: FollowUpStatus;
  notes: string | null;
  completedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
  employee: SafeUserSummary;
  lead: {
    id: string;
    fullName: string;
    phone: string;
    status: LeadStatus;
    priority: LeadPriority;
    assignedToId: string | null;
  };
  customer: {
    id: string;
    fullName: string;
    companyName: string | null;
    phone: string;
  } | null;
  callLog: {
    id: string;
    outcome: CallOutcome;
    calledAt: Date;
  } | null;
}

export interface PaginatedFollowUpsResult {
  followUps: FollowUpRecord[];
  pagination: PaginationMeta;
}

export interface DeletedFollowUpResult {
  id: string;
  leadId: string;
  employeeId: string;
  leadAssignedToId: string | null;
  deleted: true;
}
