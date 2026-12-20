import { NotificationType, Prisma } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  MarkAllReadResult,
  NotificationRecord,
  PaginatedNotificationsResult,
  UnreadCountResult,
} from './notifications.types';

const notificationSelect = {
  id: true,
  recipientId: true,
  type: true,
  title: true,
  message: true,
  entityType: true,
  entityId: true,
  isRead: true,
  readAt: true,
  createdAt: true,
} as const;

export class NotificationsRepository {
  async findNotifications(params: {
    page: number;
    limit: number;
    recipientId?: string;
    isRead?: boolean;
    type?: NotificationType;
    search?: string;
  }): Promise<PaginatedNotificationsResult> {
    const andClauses: Prisma.NotificationWhereInput[] = [];

    if (params.recipientId) {
      andClauses.push({ recipientId: params.recipientId });
    }
    if (params.isRead !== undefined) {
      andClauses.push({ isRead: params.isRead });
    }
    if (params.type) {
      andClauses.push({ type: params.type });
    }
    if (params.search) {
      andClauses.push({
        OR: [
          { title: { contains: params.search, mode: 'insensitive' } },
          { message: { contains: params.search, mode: 'insensitive' } },
        ],
      });
    }

    const where: Prisma.NotificationWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [notifications, total] = await prisma.$transaction([
      prisma.notification.findMany({
        where,
        select: notificationSelect,
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.notification.count({ where }),
    ]);

    return {
      notifications,
      pagination: buildPaginationMeta(params.page, params.limit, total),
    };
  }

  async countUnread(recipientId: string): Promise<UnreadCountResult> {
    const unreadCount = await prisma.notification.count({
      where: {
        recipientId,
        isRead: false,
      },
    });

    return { unreadCount };
  }

  async markAsRead(
    id: string,
    recipientId: string
  ): Promise<NotificationRecord> {
    return prisma.$transaction(async (tx) => {
      const existing = await tx.notification.findFirst({
        where: {
          id,
          recipientId,
        },
        select: notificationSelect,
      });

      if (!existing) {
        throw new AppError(
          'Notification not found',
          404,
          'NOTIFICATION_NOT_FOUND'
        );
      }

      if (existing.isRead) {
        return existing;
      }

      return tx.notification.update({
        where: { id: existing.id },
        data: {
          isRead: true,
          readAt: new Date(),
        },
        select: notificationSelect,
      });
    });
  }

  async markAllAsRead(recipientId: string): Promise<MarkAllReadResult> {
    const result = await prisma.notification.updateMany({
      where: {
        recipientId,
        isRead: false,
      },
      data: {
        isRead: true,
        readAt: new Date(),
      },
    });

    return { updatedCount: result.count };
  }
}
