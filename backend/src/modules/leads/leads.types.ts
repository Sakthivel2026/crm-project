import { LeadPriority, LeadStatus, NotificationType } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';
import { SafeUserSummary } from '../customers/customers.types';

export interface LeadCustomerSummary {
  id: string;
  fullName: string;
  companyName: string | null;
  phone: string;
  email: string | null;
  city: string | null;
}

export interface LeadSummaryCounts {
  callLogsCount: number;
  followUpsCount: number;
  tasksCount: number;
  historyCount: number;
}

export interface LeadRecord {
  id: string;
  customerId: string | null;
  fullName: string;
  companyName: string | null;
  email: string | null;
  phone: string;
  source: string | null;
  notes: string | null;
  status: LeadStatus;
  priority: LeadPriority;
  assignedToId: string | null;
  assignedById: string | null;
  createdById: string | null;
  assignedAt: Date | null;
  lastContactedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
  customer: LeadCustomerSummary | null;
  assignedTo: SafeUserSummary | null;
  assignedBy: SafeUserSummary | null;
  createdBy: SafeUserSummary | null;
  summary: LeadSummaryCounts;
}

export interface PaginatedLeadsResult {
  leads: LeadRecord[];
  pagination: PaginationMeta;
}

export interface LeadHistoryRecord {
  id: string;
  leadId: string;
  changedById: string | null;
  action: string;
  previousStatus: LeadStatus | null;
  newStatus: LeadStatus | null;
  previousAssigneeId: string | null;
  newAssigneeId: string | null;
  note: string | null;
  changedBy: SafeUserSummary | null;
  createdAt: Date;
}

export interface PaginatedLeadHistoryResult {
  lead: {
    id: string;
    fullName: string;
    phone: string;
    status: LeadStatus;
    priority: LeadPriority;
    assignedToId: string | null;
  };
  history: LeadHistoryRecord[];
  pagination: PaginationMeta;
}

export interface AssignmentNotificationRecord {
  id: string;
  recipientId: string;
  type: NotificationType;
  title: string;
  message: string;
  entityType: string | null;
  entityId: string | null;
  isRead: boolean;
  readAt: Date | null;
  createdAt: Date;
}

export interface AssignLeadResult {
  lead: LeadRecord;
  notification: AssignmentNotificationRecord;
  previousAssigneeId: string | null;
  isReassignment: boolean;
}

export interface BulkAssignLeadsResult {
  assignedCount: number;
  skippedCount: number;
  employeeId: string;
  leads: LeadRecord[];
  notifications: AssignmentNotificationRecord[];
}
