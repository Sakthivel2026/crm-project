import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { DashboardQuery } from './dashboard.schema';
import { DashboardService } from './dashboard.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class DashboardController {
  constructor(
    private readonly service: DashboardService = new DashboardService()
  ) {}

  getDashboard = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as DashboardQuery;
    const result = await this.service.getDashboard(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
