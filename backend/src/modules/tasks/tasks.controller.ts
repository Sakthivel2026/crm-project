import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  CreateTaskInput,
  ListTasksQuery,
  UpdateTaskInput,
  UpdateTaskStatusInput,
} from './tasks.schema';
import { TasksService } from './tasks.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class TasksController {
  constructor(private readonly service: TasksService = new TasksService()) {}

  createTask = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateTaskInput;
    const task = await this.service.createTask(input, requireActor(req));

    res.status(201).json({
      success: true,
      data: { task },
    });
  };

  listTasks = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListTasksQuery;
    const result = await this.service.listTasks(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getTask = async (req: Request, res: Response): Promise<void> => {
    const task = await this.service.getTaskById(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { task },
    });
  };

  updateTask = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateTaskInput;
    const task = await this.service.updateTask(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { task },
    });
  };

  updateTaskStatus = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateTaskStatusInput;
    const task = await this.service.updateTaskStatus(
      req.params.id,
      input,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { task },
    });
  };

  deleteTask = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.deleteTask(req.params.id);

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
