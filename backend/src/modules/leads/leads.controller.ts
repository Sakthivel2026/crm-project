import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  AssignLeadInput,
  BulkAssignLeadsInput,
  CreateLeadInput,
  ListLeadHistoryQuery,
  ListLeadsQuery,
  UpdateLeadInput,
} from './leads.schema';
import { LeadsService } from './leads.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class LeadsController {
  constructor(private readonly service: LeadsService = new LeadsService()) {}

  createLead = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateLeadInput;
    const lead = await this.service.createLead(input, requireActor(req));

    res.status(201).json({
      success: true,
      data: { lead },
    });
  };

  listLeads = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListLeadsQuery;
    const result = await this.service.listLeads(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getLead = async (req: Request, res: Response): Promise<void> => {
    const lead = await this.service.getLeadById(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { lead },
    });
  };

  getLeadHistory = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListLeadHistoryQuery;
    const result = await this.service.getLeadHistory(
      req.params.id,
      query,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  updateLead = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateLeadInput;
    const lead = await this.service.updateLead(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { lead },
    });
  };

  assignLead = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as AssignLeadInput;
    const result = await this.service.assignLead(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  bulkAssignLeads = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as BulkAssignLeadsInput;
    const result = await this.service.bulkAssignLeads(
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
