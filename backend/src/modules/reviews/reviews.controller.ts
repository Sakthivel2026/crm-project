import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  CreateReviewInput,
  ListReviewsQuery,
  UpdateReviewInput,
} from './reviews.schema';
import { ReviewsService } from './reviews.service';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class ReviewsController {
  constructor(
    private readonly service: ReviewsService = new ReviewsService()
  ) {}

  createReview = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateReviewInput;
    const review = await this.service.createReview(input, requireActor(req));

    res.status(201).json({
      success: true,
      data: { review },
    });
  };

  listReviews = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListReviewsQuery;
    const result = await this.service.listReviews(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  getReview = async (req: Request, res: Response): Promise<void> => {
    const review = await this.service.getReviewById(
      req.params.id,
      requireActor(req)
    );

    res.status(200).json({
      success: true,
      data: { review },
    });
  };

  updateReview = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as UpdateReviewInput;
    const review = await this.service.updateReview(req.params.id, input);

    res.status(200).json({
      success: true,
      data: { review },
    });
  };

  deleteReview = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.deleteReview(req.params.id);

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
