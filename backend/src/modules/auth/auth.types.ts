import { UserRole } from '@prisma/client';

export interface PublicUser {
  id: string;
  email: string;
  fullName: string;
  phone: string | null;
  role: UserRole;
  isActive: boolean;
  lastLoginAt: Date | null;
  createdAt: Date;
}

export interface AuthTokenPair {
  accessToken: string;
  refreshToken: string;
}

export interface AuthResponse {
  user: PublicUser;
  tokens: AuthTokenPair;
}

export interface SessionMetadata {
  deviceName?: string;
  userAgent?: string;
  ipAddress?: string;
}
