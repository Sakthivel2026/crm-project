import { LeadPriority, LeadStatus, TaskStatus } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';
import { SafeUserSummary } from '../customers/customers.types';

export interface TaskRecord {
  id: string;
  title: string;
  description: string | null;
  status: TaskStatus;
  priority: LeadPriority;
  dueDate: Date | null;
  completedAt: Date | null;
  assignedToId: string;
  assignedById: string | null;
  leadId: string | null;
  customerId: string | null;
  createdAt: Date;
  updatedAt: Date;
  assignedTo: SafeUserSummary;
  assignedBy: SafeUserSummary | null;
  lead: {
    id: string;
    fullName: string;
    phone: string;
    status: LeadStatus;
    priority: LeadPriority;
  } | null;
  customer: {
    id: string;
    fullName: string;
    companyName: string | null;
    phone: string;
  } | null;
}

export interface PaginatedTasksResult {
  tasks: TaskRecord[];
  pagination: PaginationMeta;
}

export interface DeletedTaskResult {
  id: string;
  deleted: true;
}
