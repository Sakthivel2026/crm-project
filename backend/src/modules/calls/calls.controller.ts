import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { CreateCallInput, ListCallsQuery } from './calls.schema';
import { CallsService } from './calls.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class CallsController {
  constructor(private readonly service: CallsService = new CallsService()) {}

  createCall = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateCallInput;
    const call = await this.service.createCall(input, requireActor(req));

    res.status(201).json({
      success: true,
      data: { call },
    });
  };

  listCalls = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListCallsQuery;
    const result = await this.service.listCalls(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getCall = async (req: Request, res: Response): Promise<void> => {
    const call = await this.service.getCallById(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { call },
    });
  };
}
