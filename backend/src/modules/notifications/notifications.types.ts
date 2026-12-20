import { NotificationType } from '@prisma/client';
import { PaginationMeta } from '../../utils/pagination';

export interface NotificationRecord {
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

export interface PaginatedNotificationsResult {
  notifications: NotificationRecord[];
  pagination: PaginationMeta;
}

export interface UnreadCountResult {
  unreadCount: number;
}

export interface MarkAllReadResult {
  updatedCount: number;
}
