import { CallOutcome, LeadPriority, LeadStatus } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';
import { SafeUserSummary } from '../customers/customers.types';

export interface ReviewRecord {
  id: string;
  employeeId: string;
  createdById: string;
  leadId: string | null;
  callLogId: string | null;
  customerId: string | null;
  rating: number;
  comment: string | null;
  createdAt: Date;
  updatedAt: Date;
  employee: SafeUserSummary;
  createdBy: SafeUserSummary;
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
  callLog: {
    id: string;
    outcome: CallOutcome;
    calledAt: Date;
  } | null;
}

export interface ReviewsSummary {
  totalReviews: number;
  averageRating: number | null;
  ratingBreakdown: Record<1 | 2 | 3 | 4 | 5, number>;
}

export interface PaginatedReviewsResult {
  reviews: ReviewRecord[];
  pagination: PaginationMeta;
  summary: ReviewsSummary;
}

export interface DeletedReviewResult {
  id: string;
  deleted: true;
}
