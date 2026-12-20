import { Request, Response } from 'express';
import {
  ListEmployeesQuery,
  UpdateEmployeeInput,
  UpdateEmployeeStatusInput,
} from './employees.schema';
import { EmployeesService } from './employees.service';

export class EmployeesController {
  constructor(
    private readonly service: EmployeesService = new EmployeesService()
  ) {}

  listEmployees = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListEmployeesQuery;
    const result = await this.service.listEmployees(query);

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getEmployee = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.getEmployeeById(req.params.id);

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  updateEmployee = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateEmployeeInput;
    const result = await this.service.updateEmployee(req.params.id, input);

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  updateEmployeeStatus = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateEmployeeStatusInput;
    const result = await this.service.updateEmployee(req.params.id, {
      isActive: input.isActive,
    });

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
