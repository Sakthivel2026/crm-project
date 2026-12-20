import {
  CallOutcome,
  FollowUpStatus,
  LeadPriority,
  LeadStatus,
  TaskStatus,
  UserRole,
} from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';

export interface SafeUserSummary {
  id: string;
  fullName: string;
  email: string;
  role: UserRole;
}

export interface CustomerSummaryCounts {
  leadsCount: number;
  callLogsCount: number;
  followUpsCount: number;
  tasksCount: number;
}

export interface CustomerListItem {
  id: string;
  fullName: string;
  companyName: string | null;
  email: string | null;
  phone: string;
  city: string | null;
  createdAt: Date;
  updatedAt: Date;
  summary: CustomerSummaryCounts;
}

export interface CustomerRecord {
  id: string;
  fullName: string;
  companyName: string | null;
  email: string | null;
  phone: string;
  alternatePhone: string | null;
  address: string | null;
  city: string | null;
  notes: string | null;
  createdById: string | null;
  createdBy: SafeUserSummary | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface CustomerDetailResult {
  customer: CustomerRecord;
  summary: CustomerSummaryCounts;
}

export interface PaginatedCustomersResult {
  customers: CustomerListItem[];
  pagination: PaginationMeta;
}

export interface CustomerTimelineItem {
  type: 'LEAD_HISTORY' | 'CALL' | 'FOLLOW_UP' | 'TASK';
  id: string;
  occurredAt: Date;
  title: string;
  description: string | null;
  metadata: Record<string, unknown>;
}

export interface CustomerHistoryResult {
  customer: {
    id: string;
    fullName: string;
    companyName: string | null;
    phone: string;
    email: string | null;
  };
  leads: Array<{
    id: string;
    fullName: string;
    status: LeadStatus;
    priority: LeadPriority;
    assignedTo: SafeUserSummary | null;
    createdAt: Date;
  }>;
  leadHistory: Array<{
    id: string;
    leadId: string;
    action: string;
    previousStatus: LeadStatus | null;
    newStatus: LeadStatus | null;
    note: string | null;
    changedBy: SafeUserSummary | null;
    createdAt: Date;
  }>;
  callLogs: Array<{
    id: string;
    leadId: string | null;
    phoneNumber: string;
    outcome: CallOutcome;
    durationSeconds: number;
    notes: string | null;
    employee: SafeUserSummary;
    calledAt: Date;
  }>;
  followUps: Array<{
    id: string;
    leadId: string;
    scheduledAt: Date;
    status: FollowUpStatus;
    notes: string | null;
    employee: SafeUserSummary;
    completedAt: Date | null;
  }>;
  tasks: Array<{
    id: string;
    title: string;
    status: TaskStatus;
    priority: LeadPriority;
    dueDate: Date | null;
    assignedTo: SafeUserSummary;
    completedAt: Date | null;
  }>;
  timeline: CustomerTimelineItem[];
}
