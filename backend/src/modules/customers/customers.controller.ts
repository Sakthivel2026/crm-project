import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  CreateCustomerInput,
  ListCustomersQuery,
  UpdateCustomerInput,
} from './customers.schema';
import { CustomersService } from './customers.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class CustomersController {
  constructor(
    private readonly service: CustomersService = new CustomersService()
  ) {}

  createCustomer = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateCustomerInput;
    const result = await this.service.createCustomer(input, requireActor(req));

    res.status(201).json({
      success: true,
      data: result,
    });
  };

  listCustomers = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListCustomersQuery;
    const result = await this.service.listCustomers(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getCustomer = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.getCustomerById(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  updateCustomer = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateCustomerInput;
    const result = await this.service.updateCustomer(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getCustomerHistory = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.getCustomerHistory(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
