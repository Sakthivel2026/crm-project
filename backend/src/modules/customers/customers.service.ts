import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import { AccessResult, CustomersRepository } from './customers.repository';
import {
  CreateCustomerInput,
  ListCustomersQuery,
  UpdateCustomerInput,
} from './customers.schema';
import {
  CustomerDetailResult,
  CustomerHistoryResult,
  PaginatedCustomersResult,
} from './customers.types';

function unwrapAccessResult<T>(result: AccessResult<T>): T {
  if (result.status === 'NOT_FOUND') {
    throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
  }
  if (result.status === 'FORBIDDEN') {
    throw new AppError(
      'You do not have permission to access this customer',
      403,
      'FORBIDDEN'
    );
  }
  return result.data;
}

export class CustomersService {
  constructor(
    private readonly repository: CustomersRepository = new CustomersRepository()
  ) {}

  async createCustomer(
    input: CreateCustomerInput,
    actor: AuthenticatedUser
  ): Promise<CustomerDetailResult> {
    return this.repository.createCustomer(
      {
        fullName: input.fullName,
        phone: input.phone,
        companyName: input.companyName,
        email: input.email,
        alternatePhone: input.alternatePhone,
        address: input.address,
        city: input.city,
        notes: input.notes,
      },
      actor.id
    );
  }

  async listCustomers(
    query: ListCustomersQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedCustomersResult> {
    return this.repository.findCustomers(
      {
        page: query.page,
        limit: query.limit,
        search: query.search,
        city: query.city,
      },
      actor
    );
  }

  async getCustomerById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<CustomerDetailResult> {
    const result = await this.repository.findCustomerDetailById(id, actor);
    return unwrapAccessResult(result);
  }

  async updateCustomer(
    id: string,
    input: UpdateCustomerInput,
    actor: AuthenticatedUser
  ): Promise<CustomerDetailResult> {
    const result = await this.repository.updateCustomerById(
      id,
      {
        fullName: input.fullName,
        phone: input.phone,
        companyName: input.companyName,
        email: input.email,
        alternatePhone: input.alternatePhone,
        address: input.address,
        city: input.city,
        notes: input.notes,
      },
      actor
    );
    return unwrapAccessResult(result);
  }

  async getCustomerHistory(
    id: string,
    actor: AuthenticatedUser
  ): Promise<CustomerHistoryResult> {
    const result = await this.repository.findCustomerHistoryById(id, actor);
    return unwrapAccessResult(result);
  }
}
