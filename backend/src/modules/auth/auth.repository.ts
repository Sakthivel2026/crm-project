import { UserRole } from '@prisma/client';
import { prisma } from '../../config/prisma';
import { PublicUser, SessionMetadata } from './auth.types';

const publicUserSelect = {
  id: true,
  email: true,
  fullName: true,
  phone: true,
  role: true,
  isActive: true,
  lastLoginAt: true,
  createdAt: true,
} as const;

export type RotateSessionResult =
  | { status: 'ROTATED'; user: PublicUser }
  | { status: 'INVALID' }
  | { status: 'EXPIRED' }
  | { status: 'REUSED' }
  | { status: 'CONCURRENT_CONFLICT' };

export class AuthRepository {
  async findUserByEmail(email: string) {
    return prisma.user.findUnique({
      where: { email },
      select: {
        ...publicUserSelect,
        passwordHash: true,
      },
    });
  }

  async findUserAuthById(userId: string) {
    return prisma.user.findUnique({
      where: { id: userId },
      select: {
        ...publicUserSelect,
        passwordHash: true,
      },
    });
  }

  async findPublicUserById(userId: string): Promise<PublicUser | null> {
    return prisma.user.findUnique({
      where: { id: userId },
      select: publicUserSelect,
    });
  }

  async updateUserProfile(
    userId: string,
    data: { fullName?: string; phone?: string | null }
  ): Promise<PublicUser> {
    return prisma.user.update({
      where: { id: userId },
      data: {
        ...(data.fullName !== undefined ? { fullName: data.fullName } : {}),
        ...(data.phone !== undefined ? { phone: data.phone } : {}),
      },
      select: publicUserSelect,
    });
  }

  async createUser(params: {
    email: string;
    passwordHash: string;
    fullName: string;
    phone?: string;
    role: UserRole;
  }): Promise<PublicUser> {
    return prisma.user.create({
      data: {
        email: params.email,
        passwordHash: params.passwordHash,
        fullName: params.fullName,
        phone: params.phone ?? null,
        role: params.role,
      },
      select: publicUserSelect,
    });
  }

  async promoteUserToAdmin(userId: string): Promise<PublicUser> {
    return this.setUserRole(userId, UserRole.ADMIN);
  }

  async setUserRole(userId: string, role: UserRole): Promise<PublicUser> {
    return prisma.user.update({
      where: { id: userId },
      data: { role },
      select: publicUserSelect,
    });
  }

  async createLoginSession(params: {
    sessionId: string;
    userId: string;
    familyId: string;
    tokenHash: string;
    expiresAt: Date;
    metadata: SessionMetadata;
  }): Promise<PublicUser> {
    const now = new Date();
    return prisma.$transaction(async (tx) => {
      await tx.refreshSession.create({
        data: {
          id: params.sessionId,
          userId: params.userId,
          familyId: params.familyId,
          tokenHash: params.tokenHash,
          expiresAt: params.expiresAt,
          deviceName: params.metadata.deviceName ?? null,
          userAgent: params.metadata.userAgent ?? null,
          ipAddress: params.metadata.ipAddress ?? null,
        },
      });

      return tx.user.update({
        where: { id: params.userId },
        data: { lastLoginAt: now },
        select: publicUserSelect,
      });
    });
  }

  /**
   * Atomically rotates a refresh session inside a single PostgreSQL transaction.
   *
   * Concurrency & reuse guarantees:
   * - Uses a conditional `updateMany` matching `(id, tokenHash, revokedAt IS NULL, expiresAt > now)`.
   * - Under PostgreSQL row-level write locks, at most one concurrent request can claim the row.
   * - Any losing concurrent request or replay sees `count === 0` (or `revokedAt !== null`),
   *   revokes the entire `familyId`, commits the revocation, and returns a conflict/reused status
   *   so the caller rejects with 401 *after* the revocation is durably committed.
   */
  async rotateRefreshSession(params: {
    sessionId: string;
    userId: string;
    familyId: string;
    incomingTokenHash: string;
    newSessionId: string;
    newTokenHash: string;
    newExpiresAt: Date;
    metadata: SessionMetadata;
  }): Promise<RotateSessionResult> {
    const now = new Date();

    return prisma.$transaction(async (tx) => {
      const existing = await tx.refreshSession.findUnique({
        where: { id: params.sessionId },
        select: {
          id: true,
          userId: true,
          familyId: true,
          tokenHash: true,
          revokedAt: true,
          expiresAt: true,
          user: {
            select: publicUserSelect,
          },
        },
      });

      if (!existing || existing.userId !== params.userId || !existing.user.isActive) {
        return { status: 'INVALID' };
      }

      if (
        existing.revokedAt !== null ||
        existing.tokenHash !== params.incomingTokenHash ||
        existing.familyId !== params.familyId
      ) {
        await tx.refreshSession.updateMany({
          where: { familyId: existing.familyId, revokedAt: null },
          data: { revokedAt: now },
        });
        return { status: 'REUSED' };
      }

      if (existing.expiresAt <= now) {
        await tx.refreshSession.updateMany({
          where: { id: existing.id, revokedAt: null },
          data: { revokedAt: now },
        });
        return { status: 'EXPIRED' };
      }

      const claimed = await tx.refreshSession.updateMany({
        where: {
          id: existing.id,
          tokenHash: params.incomingTokenHash,
          revokedAt: null,
          expiresAt: { gt: now },
        },
        data: {
          revokedAt: now,
          replacedById: params.newSessionId,
        },
      });

      if (claimed.count !== 1) {
        await tx.refreshSession.updateMany({
          where: { familyId: existing.familyId, revokedAt: null },
          data: { revokedAt: now },
        });
        return { status: 'CONCURRENT_CONFLICT' };
      }

      await tx.refreshSession.create({
        data: {
          id: params.newSessionId,
          userId: existing.userId,
          familyId: existing.familyId,
          tokenHash: params.newTokenHash,
          expiresAt: params.newExpiresAt,
          deviceName: params.metadata.deviceName ?? null,
          userAgent: params.metadata.userAgent ?? null,
          ipAddress: params.metadata.ipAddress ?? null,
        },
      });

      return { status: 'ROTATED', user: existing.user };
    });
  }

  async revokeSessionByTokenHash(tokenHash: string): Promise<void> {
    await prisma.refreshSession.updateMany({
      where: {
        tokenHash,
        revokedAt: null,
      },
      data: {
        revokedAt: new Date(),
      },
    });
  }

  async revokeAllUserSessions(userId: string): Promise<number> {
    const result = await prisma.refreshSession.updateMany({
      where: {
        userId,
        revokedAt: null,
      },
      data: {
        revokedAt: new Date(),
      },
    });
    return result.count;
  }

  async createPasswordResetToken(params: {
    userId: string;
    tokenHash: string;
    expiresAt: Date;
  }): Promise<void> {
    const now = new Date();
    await prisma.$transaction(async (tx) => {
      await tx.passwordResetToken.updateMany({
        where: {
          userId: params.userId,
          usedAt: null,
        },
        data: {
          usedAt: now,
        },
      });

      await tx.passwordResetToken.create({
        data: {
          userId: params.userId,
          tokenHash: params.tokenHash,
          expiresAt: params.expiresAt,
        },
      });
    });
  }

  async resetPasswordWithToken(params: {
    tokenHash: string;
    newPasswordHash: string;
  }): Promise<boolean> {
    const now = new Date();
    return prisma.$transaction(async (tx) => {
      const resetRecord = await tx.passwordResetToken.findUnique({
        where: { tokenHash: params.tokenHash },
        select: {
          id: true,
          userId: true,
          usedAt: true,
          expiresAt: true,
        },
      });

      if (!resetRecord || resetRecord.usedAt !== null || resetRecord.expiresAt <= now) {
        return false;
      }

      const claimed = await tx.passwordResetToken.updateMany({
        where: {
          id: resetRecord.id,
          usedAt: null,
          expiresAt: { gt: now },
        },
        data: {
          usedAt: now,
        },
      });

      if (claimed.count !== 1) {
        return false;
      }

      await tx.user.update({
        where: { id: resetRecord.userId },
        data: { passwordHash: params.newPasswordHash },
      });

      // Revoke all active refresh sessions so fresh login is required everywhere.
      await tx.refreshSession.updateMany({
        where: {
          userId: resetRecord.userId,
          revokedAt: null,
        },
        data: {
          revokedAt: now,
        },
      });

      return true;
    });
  }

  /**
   * Updates user password and revokes ALL active refresh sessions for maximum security,
   * requiring fresh authentication on all devices after credential change.
   */
  async changePasswordAndRevokeAllSessions(
    userId: string,
    newPasswordHash: string
  ): Promise<void> {
    const now = new Date();
    await prisma.$transaction(async (tx) => {
      await tx.user.update({
        where: { id: userId },
        data: { passwordHash: newPasswordHash },
      });

      await tx.refreshSession.updateMany({
        where: {
          userId,
          revokedAt: null,
        },
        data: {
          revokedAt: now,
        },
      });
    });
  }
}
