import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { NotificationsRepository } from './notifications.repository';
import {
  ListNotificationsQuery,
  UnreadCountQuery,
} from './notifications.schema';
import {
  MarkAllReadResult,
  NotificationRecord,
  PaginatedNotificationsResult,
  UnreadCountResult,
} from './notifications.types';

export class NotificationsService {
  constructor(
    private readonly repository: NotificationsRepository = new NotificationsRepository()
  ) {}

  async listNotifications(
    query: ListNotificationsQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedNotificationsResult> {
    let effectiveRecipientId = query.recipientId;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.recipientId !== undefined &&
        query.recipientId !== actor.id
      ) {
        throw new AppError(
          'Employees can only access their own notifications',
          403,
          'FORBIDDEN'
        );
      }
      effectiveRecipientId = actor.id;
    }

    return this.repository.findNotifications({
      page: query.page,
      limit: query.limit,
      recipientId: effectiveRecipientId,
      isRead: query.isRead,
      type: query.type,
      search: query.search,
    });
  }

  async getUnreadCount(
    query: UnreadCountQuery,
    actor: AuthenticatedUser
  ): Promise<UnreadCountResult> {
    let targetRecipientId = actor.id;

    if (query.recipientId !== undefined) {
      if (
        actor.role === UserRole.EMPLOYEE &&
        query.recipientId !== actor.id
      ) {
        throw new AppError(
          'Employees can only access their own unread notification count',
          403,
          'FORBIDDEN'
        );
      }
      targetRecipientId = query.recipientId;
    }

    return this.repository.countUnread(targetRecipientId);
  }

  async markAsRead(
    id: string,
    actor: AuthenticatedUser
  ): Promise<NotificationRecord> {
    return this.repository.markAsRead(id, actor.id);
  }

  async markAllAsRead(actor: AuthenticatedUser): Promise<MarkAllReadResult> {
    return this.repository.markAllAsRead(actor.id);
  }
}
