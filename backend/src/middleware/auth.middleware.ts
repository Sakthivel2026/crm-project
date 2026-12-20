import { UserRole } from '@prisma/client';
import { NextFunction, Request, Response } from 'express';
import { prisma } from '../config/prisma';
import { AuthenticatedUser } from '../types/express';
import { verifyAccessToken } from '../utils/jwt';
import { AppError } from './errorHandler';

export async function authenticateAccessToken(
  token: string
): Promise<AuthenticatedUser> {
  const payload = verifyAccessToken(token);

  const session = await prisma.refreshSession.findUnique({
    where: { id: payload.sid },
    select: {
      id: true,
      revokedAt: true,
      expiresAt: true,
      user: {
        select: {
          id: true,
          email: true,
          fullName: true,
          role: true,
          isActive: true,
        },
      },
    },
  });

  if (!session || session.revokedAt !== null || session.expiresAt <= new Date()) {
    throw new AppError('Session is invalid or revoked', 401, 'SESSION_REVOKED');
  }

  if (session.user.id !== payload.sub || !session.user.isActive) {
    throw new AppError('User account is inactive or unauthorized', 401, 'UNAUTHORIZED');
  }

  return {
    id: session.user.id,
    email: session.user.email,
    fullName: session.user.fullName,
    role: session.user.role,
    sessionId: session.id,
  };
}

export async function authenticate(
  req: Request,
  _res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      throw new AppError('Authentication token is required', 401, 'UNAUTHORIZED');
    }

    const token = authHeader.slice('Bearer '.length).trim();
    if (!token) {
      throw new AppError('Authentication token is required', 401, 'UNAUTHORIZED');
    }

    req.user = await authenticateAccessToken(token);
    next();
  } catch (error) {
    next(error);
  }
}

export function authorizeRoles(...allowedRoles: UserRole[]) {
  return (req: Request, _res: Response, next: NextFunction): void => {
    if (!req.user) {
      next(new AppError('Authentication required', 401, 'UNAUTHORIZED'));
      return;
    }

    if (!allowedRoles.includes(req.user.role)) {
      next(
        new AppError(
          'You do not have permission to access this resource',
          403,
          'FORBIDDEN'
        )
      );
      return;
    }

    next();
  };
}
