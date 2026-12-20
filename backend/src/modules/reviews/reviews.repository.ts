import { NotificationType, Prisma, UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { AppError } from '../../middleware/errorHandler';
import { buildPaginationMeta, getPaginationOffset } from '../../utils/pagination';
import {
  DeletedReviewResult,
  PaginatedReviewsResult,
  ReviewRecord,
  ReviewsSummary,
} from './reviews.types';

const safeUserSelect = {
  id: true,
  fullName: true,
  email: true,
  role: true,
} as const;

const reviewSelect = {
  id: true,
  employeeId: true,
  createdById: true,
  leadId: true,
  callLogId: true,
  customerId: true,
  rating: true,
  comment: true,
  createdAt: true,
  updatedAt: true,
  employee: { select: safeUserSelect },
  createdBy: { select: safeUserSelect },
  lead: {
    select: {
      id: true,
      fullName: true,
      phone: true,
      status: true,
      priority: true,
    },
  },
  customer: {
    select: {
      id: true,
      fullName: true,
      companyName: true,
      phone: true,
    },
  },
  callLog: {
    select: {
      id: true,
      outcome: true,
      calledAt: true,
    },
  },
} as const;

const notificationSelect = {
  id: true,
  recipientId: true,
  type: true,
  title: true,
  message: true,
  entityType: true,
  entityId: true,
  isRead: true,
  readAt: true,
  createdAt: true,
} as const;

type NotificationPayload = Prisma.NotificationGetPayload<{
  select: typeof notificationSelect;
}>;

export class ReviewsRepository {
  async createReview(
    data: {
      employeeId: string;
      customerId?: string | null;
      leadId?: string | null;
      callLogId?: string | null;
      rating: number;
      comment?: string | null;
    },
    adminId: string
  ): Promise<{ review: ReviewRecord; notification: NotificationPayload }> {
    return prisma.$transaction(async (tx) => {
      const employee = await tx.user.findUnique({
        where: { id: data.employeeId },
        select: { id: true, role: true },
      });

      if (!employee) {
        throw new AppError('Employee not found', 404, 'EMPLOYEE_NOT_FOUND');
      }
      if (employee.role !== UserRole.EMPLOYEE) {
        throw new AppError(
          'Reviews can only be recorded for users with EMPLOYEE role',
          400,
          'INVALID_REVIEW_TARGET'
        );
      }

      let resolvedLeadId = data.leadId ?? null;
      let resolvedCustomerId = data.customerId ?? null;

      if (data.callLogId) {
        const callLog = await tx.callLog.findUnique({
          where: { id: data.callLogId },
          select: {
            id: true,
            employeeId: true,
            leadId: true,
            customerId: true,
          },
        });

        if (!callLog) {
          throw new AppError('Call log not found', 404, 'CALL_NOT_FOUND');
        }
        if (callLog.employeeId !== employee.id) {
          throw new AppError(
            'Call log does not belong to the specified employee',
            400,
            'REVIEW_RELATION_MISMATCH'
          );
        }
        if (resolvedLeadId && callLog.leadId && resolvedLeadId !== callLog.leadId) {
          throw new AppError(
            'Call log belongs to a different lead',
            400,
            'REVIEW_RELATION_MISMATCH'
          );
        }
        if (
          resolvedCustomerId &&
          callLog.customerId &&
          resolvedCustomerId !== callLog.customerId
        ) {
          throw new AppError(
            'Call log belongs to a different customer',
            400,
            'REVIEW_RELATION_MISMATCH'
          );
        }

        resolvedLeadId = resolvedLeadId ?? callLog.leadId;
        resolvedCustomerId = resolvedCustomerId ?? callLog.customerId;
      }

      if (resolvedLeadId) {
        const lead = await tx.lead.findUnique({
          where: { id: resolvedLeadId },
          select: { id: true, customerId: true, assignedToId: true },
        });
        if (!lead) {
          throw new AppError('Lead not found', 404, 'LEAD_NOT_FOUND');
        }
        if (data.leadId && lead.assignedToId !== employee.id) {
          throw new AppError(
            'Lead is not assigned to the specified employee',
            400,
            'REVIEW_RELATION_MISMATCH'
          );
        }
        if (
          resolvedCustomerId &&
          lead.customerId &&
          resolvedCustomerId !== lead.customerId
        ) {
          throw new AppError(
            'Provided customerId does not match the customer linked to this lead',
            400,
            'LEAD_CUSTOMER_MISMATCH'
          );
        }
        resolvedCustomerId = resolvedCustomerId ?? lead.customerId;
      }

      if (resolvedCustomerId) {
        const customer = await tx.customer.findUnique({
          where: { id: resolvedCustomerId },
          select: { id: true },
        });
        if (!customer) {
          throw new AppError('Customer not found', 404, 'CUSTOMER_NOT_FOUND');
        }
      }

      const review = await tx.review.create({
        data: {
          employeeId: employee.id,
          createdById: adminId,
          customerId: resolvedCustomerId,
          leadId: resolvedLeadId,
          callLogId: data.callLogId ?? null,
          rating: data.rating,
          comment: data.comment ?? null,
        },
        select: reviewSelect,
      });

      const notification = await tx.notification.create({
        data: {
          recipientId: employee.id,
          type: NotificationType.REVIEW_ADDED,
          title: 'New Performance Review',
          message: `You received a ${data.rating}/5 rating review.`,
          entityType: 'REVIEW',
          entityId: review.id,
        },
        select: notificationSelect,
      });

      return { review, notification };
    });
  }

  async findReviews(params: {
    page: number;
    limit: number;
    search?: string;
    employeeId?: string;
    customerId?: string;
    leadId?: string;
    callLogId?: string;
    rating?: number;
    minRating?: number;
    maxRating?: number;
  }): Promise<PaginatedReviewsResult> {
    const andClauses: Prisma.ReviewWhereInput[] = [];

    if (params.employeeId) {
      andClauses.push({ employeeId: params.employeeId });
    }
    if (params.customerId) {
      andClauses.push({ customerId: params.customerId });
    }
    if (params.leadId) {
      andClauses.push({ leadId: params.leadId });
    }
    if (params.callLogId) {
      andClauses.push({ callLogId: params.callLogId });
    }
    if (params.rating !== undefined) {
      andClauses.push({ rating: params.rating });
    } else if (
      params.minRating !== undefined ||
      params.maxRating !== undefined
    ) {
      andClauses.push({
        rating: {
          ...(params.minRating !== undefined ? { gte: params.minRating } : {}),
          ...(params.maxRating !== undefined ? { lte: params.maxRating } : {}),
        },
      });
    }
    if (params.search) {
      andClauses.push({
        OR: [
          { comment: { contains: params.search, mode: 'insensitive' } },
          {
            employee: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
          {
            customer: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
          {
            lead: {
              fullName: { contains: params.search, mode: 'insensitive' },
            },
          },
        ],
      });
    }

    const where: Prisma.ReviewWhereInput =
      andClauses.length > 0 ? { AND: andClauses } : {};
    const skip = getPaginationOffset(params.page, params.limit);

    const [reviews, total, aggregate, grouped] = await prisma.$transaction([
      prisma.review.findMany({
        where,
        select: reviewSelect,
        orderBy: { createdAt: 'desc' },
        skip,
        take: params.limit,
      }),
      prisma.review.count({ where }),
      prisma.review.aggregate({
        where,
        _avg: { rating: true },
        _count: { _all: true },
      }),
      prisma.review.groupBy({
        by: ['rating'],
        where,
        orderBy: { rating: 'asc' },
        _count: { _all: true },
      }),
    ]);

    const ratingBreakdown: ReviewsSummary['ratingBreakdown'] = {
      1: 0,
      2: 0,
      3: 0,
      4: 0,
      5: 0,
    };
    for (const row of grouped) {
      if (row.rating >= 1 && row.rating <= 5) {
        const key = row.rating as 1 | 2 | 3 | 4 | 5;
        ratingBreakdown[key] =
          typeof row._count === 'object' && row._count !== null
            ? row._count._all ?? 0
            : 0;
      }
    }

    return {
      reviews,
      pagination: buildPaginationMeta(params.page, params.limit, total),
      summary: {
        totalReviews: aggregate._count._all,
        averageRating:
          aggregate._avg.rating !== null
            ? Number(aggregate._avg.rating.toFixed(2))
            : null,
        ratingBreakdown,
      },
    };
  }

  async findReviewById(id: string): Promise<ReviewRecord | null> {
    return prisma.review.findUnique({
      where: { id },
      select: reviewSelect,
    });
  }

  async updateReview(
    id: string,
    data: {
      rating?: number;
      comment?: string | null;
    }
  ): Promise<ReviewRecord> {
    const existing = await prisma.review.findUnique({
      where: { id },
      select: { id: true },
    });

    if (!existing) {
      throw new AppError('Review not found', 404, 'REVIEW_NOT_FOUND');
    }

    return prisma.review.update({
      where: { id },
      data: {
        ...(data.rating !== undefined ? { rating: data.rating } : {}),
        ...(data.comment !== undefined ? { comment: data.comment } : {}),
      },
      select: reviewSelect,
    });
  }

  async deleteReview(id: string): Promise<DeletedReviewResult> {
    const existing = await prisma.review.findUnique({
      where: { id },
      select: { id: true },
    });

    if (!existing) {
      throw new AppError('Review not found', 404, 'REVIEW_NOT_FOUND');
    }

    await prisma.review.delete({ where: { id } });
    return { id: existing.id, deleted: true };
  }
}
