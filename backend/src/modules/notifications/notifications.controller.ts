import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  ListNotificationsQuery,
  UnreadCountQuery,
} from './notifications.schema';
import { NotificationsService } from './notifications.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class NotificationsController {
  constructor(
    private readonly service: NotificationsService = new NotificationsService()
  ) {}

  listNotifications = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListNotificationsQuery;
    const result = await this.service.listNotifications(
      query,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getUnreadCount = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as UnreadCountQuery;
    const result = await this.service.getUnreadCount(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  markAsRead = async (req: Request, res: Response): Promise<void> => {
    const notification = await this.service.markAsRead(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { notification },
    });
  };

  markAllAsRead = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.markAllAsRead(requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
