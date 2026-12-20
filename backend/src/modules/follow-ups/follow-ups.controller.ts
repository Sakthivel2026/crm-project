import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  CreateFollowUpInput,
  ListFollowUpsQuery,
  UpdateFollowUpInput,
  UpdateFollowUpStatusInput,
} from './follow-ups.schema';
import { FollowUpsService } from './follow-ups.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class FollowUpsController {
  constructor(
    private readonly service: FollowUpsService = new FollowUpsService()
  ) {}

  createFollowUp = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateFollowUpInput;
    const followUp = await this.service.createFollowUp(input, requireActor(req));

    res.status(201).json({
      success: true,
      data: { followUp },
    });
  };

  listFollowUps = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListFollowUpsQuery;
    const result = await this.service.listFollowUps(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getFollowUp = async (req: Request, res: Response): Promise<void> => {
    const followUp = await this.service.getFollowUpById(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { followUp },
    });
  };

  updateFollowUp = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateFollowUpInput;
    const followUp = await this.service.updateFollowUp(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { followUp },
    });
  };

  updateFollowUpStatus = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateFollowUpStatusInput;
    const followUp = await this.service.updateFollowUpStatus(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { followUp },
    });
  };

  deleteFollowUp = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.deleteFollowUp(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
