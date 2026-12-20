import { CallOutcome, LeadPriority, LeadStatus } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';
import { SafeUserSummary } from '../customers/customers.types';

export interface CallRecordingMetadata {
  id: string;
  callLogId: string;
  uploadedById: string;
  fileName: string;
  originalName: string;
  mimeType: string;
  sizeBytes: number;
  durationSeconds: number | null;
  createdAt: Date;
  streamUrl: string;
}

export interface CallLeadSummary {
  id: string;
  fullName: string;
  phone: string;
  status: LeadStatus;
  priority: LeadPriority;
}

export interface CallCustomerSummary {
  id: string;
  fullName: string;
  companyName: string | null;
  phone: string;
}

export interface CallLogRecord {
  id: string;
  employeeId: string;
  leadId: string | null;
  customerId: string | null;
  phoneNumber: string;
  outcome: CallOutcome;
  durationSeconds: number;
  notes: string | null;
  calledAt: Date;
  createdAt: Date;
  updatedAt: Date;
  employee: SafeUserSummary;
  lead: CallLeadSummary | null;
  customer: CallCustomerSummary | null;
  recording: CallRecordingMetadata | null;
}

export interface PaginatedCallsResult {
  calls: CallLogRecord[];
  pagination: PaginationMeta;
}
