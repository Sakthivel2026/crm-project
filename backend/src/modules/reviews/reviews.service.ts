import { UserRole } from '@prisma/client';
import { AppError } from '../../middleware/errorHandler';
import { emitSocketEventToUser, SOCKET_EVENTS } from '../../sockets';
import { AuthenticatedUser } from '../../types/express';
import { ReviewsRepository } from './reviews.repository';
import {
  CreateReviewInput,
  ListReviewsQuery,
  UpdateReviewInput,
} from './reviews.schema';
import {
  DeletedReviewResult,
  PaginatedReviewsResult,
  ReviewRecord,
} from './reviews.types';

export class ReviewsService {
  constructor(
    private readonly repository: ReviewsRepository = new ReviewsRepository()
  ) {}

  private assertReadOwnership(
    review: ReviewRecord,
    actor: AuthenticatedUser
  ): void {
    if (actor.role === UserRole.EMPLOYEE && review.employeeId !== actor.id) {
      throw new AppError(
        'You do not have permission to view this review',
        403,
        'FORBIDDEN'
      );
    }
  }

  async createReview(
    input: CreateReviewInput,
    actor: AuthenticatedUser
  ): Promise<ReviewRecord> {
    const { review, notification } = await this.repository.createReview(
      {
        employeeId: input.employeeId,
        customerId: input.customerId,
        leadId: input.leadId,
        callLogId: input.callLogId,
        rating: input.rating,
        comment: input.comment,
      },
      actor.id
    );

    emitSocketEventToUser(review.employeeId, SOCKET_EVENTS.REVIEW_ADDED, {
      review,
      notification,
    });
    emitSocketEventToUser(review.employeeId, SOCKET_EVENTS.NOTIFICATION_NEW, {
      notification,
    });

    return review;
  }

  async listReviews(
    query: ListReviewsQuery,
    actor: AuthenticatedUser
  ): Promise<PaginatedReviewsResult> {
    if (
      query.minRating !== undefined &&
      query.maxRating !== undefined &&
      query.minRating > query.maxRating
    ) {
      throw new AppError(
        'minRating cannot exceed maxRating',
        400,
        'VALIDATION_ERROR'
      );
    }

    let effectiveEmployeeId = query.employeeId;

    if (actor.role === UserRole.EMPLOYEE) {
      if (
        query.employeeId !== undefined &&
        query.employeeId !== actor.id
      ) {
        throw new AppError(
          'Employees can only view reviews for their own assigned work',
          403,
          'FORBIDDEN'
        );
      }
      effectiveEmployeeId = actor.id;
    }

    return this.repository.findReviews({
      page: query.page,
      limit: query.limit,
      search: query.search,
      employeeId: effectiveEmployeeId,
      customerId: query.customerId,
      leadId: query.leadId,
      callLogId: query.callLogId,
      rating: query.rating,
      minRating: query.minRating,
      maxRating: query.maxRating,
    });
  }

  async getReviewById(
    id: string,
    actor: AuthenticatedUser
  ): Promise<ReviewRecord> {
    const review = await this.repository.findReviewById(id);
    if (!review) {
      throw new AppError('Review not found', 404, 'REVIEW_NOT_FOUND');
    }

    this.assertReadOwnership(review, actor);
    return review;
  }

  async updateReview(
    id: string,
    input: UpdateReviewInput
  ): Promise<ReviewRecord> {
    return this.repository.updateReview(id, {
      rating: input.rating,
      comment: input.comment,
    });
  }

  async deleteReview(id: string): Promise<DeletedReviewResult> {
    return this.repository.deleteReview(id);
  }
}
