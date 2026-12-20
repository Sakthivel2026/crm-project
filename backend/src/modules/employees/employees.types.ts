import { UserRole } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';

export interface EmployeeRecord {
  id: string;
  email: string;
  fullName: string;
  phone: string | null;
  role: UserRole;
  isActive: boolean;
  lastLoginAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface EmployeeSummary {
  assignedLeadsCount: number;
  callsMadeCount: number;
  pendingFollowUpsCount: number;
  pendingTasksCount: number;
  completedTasksCount: number;
  reviewsCount: number;
  averageRating: number | null;
  activeSessionsCount: number;
}

export interface PaginatedEmployeesResult {
  employees: EmployeeRecord[];
  pagination: PaginationMeta;
}

export interface EmployeeDetailResult {
  employee: EmployeeRecord;
  summary: EmployeeSummary;
}

export interface UpdateEmployeeResult {
  employee: EmployeeRecord;
  revokedSessions: number;
}
