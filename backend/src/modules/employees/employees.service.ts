import { AppError } from '../../middleware/errorHandler';
import { EmployeesRepository } from './employees.repository';
import { ListEmployeesQuery, UpdateEmployeeInput } from './employees.schema';
import {
  EmployeeDetailResult,
  PaginatedEmployeesResult,
  UpdateEmployeeResult,
} from './employees.types';

export class EmployeesService {
  constructor(
    private readonly repository: EmployeesRepository = new EmployeesRepository()
  ) {}

  async listEmployees(
    query: ListEmployeesQuery
  ): Promise<PaginatedEmployeesResult> {
    return this.repository.findEmployees({
      page: query.page,
      limit: query.limit,
      search: query.search,
      isActive: query.isActive,
    });
  }

  async getEmployeeById(id: string): Promise<EmployeeDetailResult> {
    const detail = await this.repository.findEmployeeDetailById(id);
    if (!detail) {
      throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
    }
    return detail;
  }

  async updateEmployee(
    id: string,
    input: UpdateEmployeeInput
  ): Promise<UpdateEmployeeResult> {
    const updated = await this.repository.updateEmployeeAndRevokeIfDeactivated(
      id,
      {
        fullName: input.fullName,
        email: input.email,
        phone: input.phone,
        isActive: input.isActive,
      }
    );

    if (!updated) {
      throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
    }

    return updated;
  }
}
