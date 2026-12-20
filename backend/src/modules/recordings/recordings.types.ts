import { CallOutcome } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';
import {
  CallCustomerSummary,
  CallLeadSummary,
  CallRecordingMetadata,
} from '../calls/calls.types';
import { SafeUserSummary } from '../customers/customers.types';

export interface RecordingWithCallRecord extends CallRecordingMetadata {
  callLog: {
    id: string;
    employeeId: string;
    leadId: string | null;
    customerId: string | null;
    phoneNumber: string;
    outcome: CallOutcome;
    durationSeconds: number;
    calledAt: Date;
    employee: SafeUserSummary;
    lead: CallLeadSummary | null;
    customer: CallCustomerSummary | null;
  };
}

export interface PaginatedRecordingsResult {
  recordings: RecordingWithCallRecord[];
  pagination: PaginationMeta;
}

export interface StreamableRecordingInfo {
  id: string;
  callLogId: string;
  fileName: string;
  originalName: string;
  mimeType: string;
  sizeBytes: number;
  employeeId: string;
}

export interface DeletedRecordingResult {
  id: string;
  callLogId: string;
  fileName: string;
  deleted: true;
}
