import { UserRole } from '@prisma/client';
import jwt, { SignOptions } from 'jsonwebtoken';
import { env } from '../config/env';
import { AppError } from '../middleware/errorHandler';

export interface AccessTokenPayload {
  sub: string;
  role: UserRole;
  sid: string;
  type: 'access';
}

export interface RefreshTokenPayload {
  sub: string;
  sid: string;
  fid: string;
  jti: string;
  type: 'refresh';
}

export function signAccessToken(payload: Omit<AccessTokenPayload, 'type'>): string {
  const tokenPayload: AccessTokenPayload = {
    ...payload,
    type: 'access',
  };
  return jwt.sign(tokenPayload, env.jwt.accessSecret, {
    expiresIn: env.jwt.accessExpiresIn as SignOptions['expiresIn'],
  });
}

export function signRefreshToken(payload: Omit<RefreshTokenPayload, 'type'>): string {
  const tokenPayload: RefreshTokenPayload = {
    ...payload,
    type: 'refresh',
  };
  return jwt.sign(tokenPayload, env.jwt.refreshSecret, {
    expiresIn: env.jwt.refreshExpiresIn as SignOptions['expiresIn'],
  });
}

export function verifyAccessToken(token: string): AccessTokenPayload {
  try {
    const decoded = jwt.verify(token, env.jwt.accessSecret) as Partial<AccessTokenPayload>;
    if (
      decoded.type !== 'access' ||
      typeof decoded.sub !== 'string' ||
      typeof decoded.sid !== 'string' ||
      (decoded.role !== UserRole.ADMIN && decoded.role !== UserRole.EMPLOYEE)
    ) {
      throw new AppError('Invalid access token', 401, 'INVALID_ACCESS_TOKEN');
    }
    return decoded as AccessTokenPayload;
  } catch (error) {
    if (error instanceof AppError) throw error;
    throw new AppError('Invalid or expired access token', 401, 'INVALID_ACCESS_TOKEN');
  }
}

export function verifyRefreshToken(token: string): RefreshTokenPayload {
  try {
    const decoded = jwt.verify(token, env.jwt.refreshSecret) as Partial<RefreshTokenPayload>;
    if (
      decoded.type !== 'refresh' ||
      typeof decoded.sub !== 'string' ||
      typeof decoded.sid !== 'string' ||
      typeof decoded.fid !== 'string' ||
      typeof decoded.jti !== 'string'
    ) {
      throw new AppError('Invalid refresh token', 401, 'INVALID_REFRESH_TOKEN');
    }
    return decoded as RefreshTokenPayload;
  } catch (error) {
    if (error instanceof AppError) throw error;
    throw new AppError('Invalid or expired refresh token', 401, 'INVALID_REFRESH_TOKEN');
  }
}
