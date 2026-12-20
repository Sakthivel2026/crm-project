import { FollowUpStatus, TaskStatus } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { DashboardStatistics } from './dashboard.types';

export class DashboardRepository {
  async ensureTargetUserExists(userId: string): Promise<void> {
    const user = await prisma.user.findUnique({
      where: { id: userId },
      select: { id: true },
    });

    if (!user) {
      throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
    }
  }

  async getEmployeeStatistics(userId: string): Promise<DashboardStatistics> {
    const [
      myLeadsCount,
      callsMadeCount,
      pendingFollowUpsCount,
      completedTasksCount,
      unreadNotificationsCount,
    ] = await Promise.all([
      prisma.lead.count({
        where: { assignedToId: userId },
      }),
      prisma.callLog.count({
        where: { employeeId: userId },
      }),
      prisma.followUp.count({
        where: {
          status: FollowUpStatus.PENDING,
          lead: { assignedToId: userId },
        },
      }),
      prisma.task.count({
        where: {
          assignedToId: userId,
          status: TaskStatus.COMPLETED,
        },
      }),
      prisma.notification.count({
        where: {
          recipientId: userId,
          isRead: false,
        },
      }),
    ]);

    return {
      myLeadsCount,
      callsMadeCount,
      pendingFollowUpsCount,
      completedTasksCount,
      unreadNotificationsCount,
    };
  }
}
