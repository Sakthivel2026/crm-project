import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { DashboardRepository } from './dashboard.repository';
import { DashboardQuery } from './dashboard.schema';
import { DashboardResult } from './dashboard.types';

export class DashboardService {
  constructor(
    private readonly repository: DashboardRepository = new DashboardRepository()
  ) {}

  async getDashboard(
    query: DashboardQuery,
    actor: AuthenticatedUser
  ): Promise<DashboardResult> {
    let targetUserId = actor.id;

    if (query.employeeId !== undefined) {
      if (
        actor.role === UserRole.EMPLOYEE &&
        query.employeeId !== actor.id
      ) {
        throw new AppError(
          'Employees can only view their own dashboard statistics',
          403,
          'FORBIDDEN'
        );
      }

      if (actor.role === UserRole.ADMIN && query.employeeId !== actor.id) {
        await this.repository.ensureTargetUserExists(query.employeeId);
      }

      targetUserId = query.employeeId;
    }

    const statistics = await this.repository.getEmployeeStatistics(
      targetUserId
    );

    return { statistics };
  }
}
