import { UserRole } from '@prisma/client';
import crypto from 'crypto';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { defaultEmailService, EmailService } from '../../services/email/email.service';
import { generateSecureToken, sha256 } from '../../utils/crypto';
import {
  signAccessToken,
  signRefreshToken,
  verifyRefreshToken,
} from '../../utils/jwt';
import { comparePassword, hashPassword } from '../../utils/password';
import { AuthRepository } from './auth.repository';
import {
  ChangePasswordInput,
  CreateEmployeeInput,
  ForgotPasswordInput,
  LoginInput,
  ResetPasswordInput,
  UpdateProfileInput,
} from './auth.schema';
import { AuthResponse, PublicUser, SessionMetadata } from './auth.types';

export class AuthService {
  constructor(
    private readonly repository: AuthRepository = new AuthRepository(),
    private readonly emailService: EmailService = defaultEmailService
  ) {}

  async login(
    input: LoginInput,
    metadata: SessionMetadata
  ): Promise<AuthResponse> {
    const requestedRole =
      input.role === 'EMPLOYEE' ? UserRole.EMPLOYEE : UserRole.ADMIN;

    let user = await this.repository.findUserByEmail(input.email);

    if (!user) {
      // Open-registration mode: unknown credentials create an account with
      // the role selected on the login screen.
      const newPasswordHash = await hashPassword(input.password);
      const emailPrefix = input.email.split('@')[0]?.trim() ?? '';
      const created = await this.repository.createUser({
        email: input.email,
        passwordHash: newPasswordHash,
        fullName: emailPrefix.length >= 2 ? emailPrefix : 'Admin',
        role: requestedRole,
      });
      user = { ...created, passwordHash: newPasswordHash };
    } else {
      const passwordValid = await comparePassword(
        input.password,
        user.passwordHash
      );
      if (!passwordValid) {
        throw new AppError(
          'Invalid email or password',
          401,
          'INVALID_CREDENTIALS'
        );
      }

      if (!user.isActive) {
        throw new AppError(
          'Account is disabled. Contact administrator.',
          403,
          'ACCOUNT_DISABLED'
        );
      }

      // Open-registration mode: the login screen role selection decides the
      // account role — EMPLOYEE demotes admins, ADMIN promotes employees.
      if (user.role !== requestedRole) {
        const updated = await this.repository.setUserRole(
          user.id,
          requestedRole
        );
        user = { ...user, ...updated };
      }
    }

    const sessionId = crypto.randomUUID();
    const familyId = crypto.randomUUID();
    const refreshToken = signRefreshToken({
      sub: user.id,
      sid: sessionId,
      fid: familyId,
      jti: crypto.randomUUID(),
    });
    const accessToken = signAccessToken({
      sub: user.id,
      role: user.role,
      sid: sessionId,
    });

    const publicUser = await this.repository.createLoginSession({
      sessionId,
      userId: user.id,
      familyId,
      tokenHash: sha256(refreshToken),
      expiresAt: new Date(Date.now() + env.jwt.refreshExpiresMs),
      metadata: {
        ...metadata,
        deviceName: input.deviceName ?? metadata.deviceName,
      },
    });

    return {
      user: publicUser,
      tokens: {
        accessToken,
        refreshToken,
      },
    };
  }

  /**
   * Rotates a refresh token atomically.
   *
   * Note on concurrency:
   * - Client apps (such as Flutter's Dio AuthInterceptor) should use a single-flight lock
   *   so parallel 401 responses do not send simultaneous `/auth/refresh` requests.
   * - Even if two requests race, `rotateRefreshSession` enforces single-winner rotation via
   *   a conditional PostgreSQL update and revokes the entire token family on conflict.
   */
  async refresh(
    refreshToken: string,
    metadata: SessionMetadata
  ): Promise<AuthResponse> {
    const payload = verifyRefreshToken(refreshToken);
    const incomingTokenHash = sha256(refreshToken);

    const newSessionId = crypto.randomUUID();
    const newRefreshToken = signRefreshToken({
      sub: payload.sub,
      sid: newSessionId,
      fid: payload.fid,
      jti: crypto.randomUUID(),
    });
    const newTokenHash = sha256(newRefreshToken);

    const result = await this.repository.rotateRefreshSession({
      sessionId: payload.sid,
      userId: payload.sub,
      familyId: payload.fid,
      incomingTokenHash,
      newSessionId,
      newTokenHash,
      newExpiresAt: new Date(Date.now() + env.jwt.refreshExpiresMs),
      metadata,
    });

    if (result.status === 'REUSED' || result.status === 'CONCURRENT_CONFLICT') {
      throw new AppError(
        'Refresh token reuse detected. Session family has been revoked.',
        401,
        'TOKEN_REUSE_DETECTED'
      );
    }

    if (result.status === 'EXPIRED' || result.status === 'INVALID') {
      throw new AppError(
        'Refresh session is invalid or expired',
        401,
        'INVALID_REFRESH_TOKEN'
      );
    }

    const accessToken = signAccessToken({
      sub: result.user.id,
      role: result.user.role,
      sid: newSessionId,
    });

    return {
      user: result.user,
      tokens: {
        accessToken,
        refreshToken: newRefreshToken,
      },
    };
  }

  async logout(refreshToken: string): Promise<void> {
    const tokenHash = sha256(refreshToken);
    await this.repository.revokeSessionByTokenHash(tokenHash);
  }

  async logoutAll(userId: string): Promise<number> {
    return this.repository.revokeAllUserSessions(userId);
  }

  async getProfile(userId: string): Promise<PublicUser> {
    const user = await this.repository.findPublicUserById(userId);
    if (!user) {
      throw new AppError('User not found', 404, 'USER_NOT_FOUND');
    }
    return user;
  }

  async updateProfile(
    userId: string,
    input: UpdateProfileInput
  ): Promise<PublicUser> {
    return this.repository.updateUserProfile(userId, {
      fullName: input.fullName,
      phone: input.phone,
    });
  }

  async forgotPassword(input: ForgotPasswordInput): Promise<void> {
    const user = await this.repository.findUserByEmail(input.email);
    if (!user || !user.isActive) {
      // Uniform response avoids email enumeration.
      return;
    }

    const resetToken = generateSecureToken(32);
    const expiresAt = new Date(
      Date.now() + env.passwordReset.expiresMinutes * 60 * 1000
    );

    await this.repository.createPasswordResetToken({
      userId: user.id,
      tokenHash: sha256(resetToken),
      expiresAt,
    });

    await this.emailService.sendPasswordResetEmail({
      to: user.email,
      fullName: user.fullName,
      resetToken,
      expiresAt,
    });
  }

  async resetPassword(input: ResetPasswordInput): Promise<void> {
    const newPasswordHash = await hashPassword(input.newPassword);
    const updated = await this.repository.resetPasswordWithToken({
      tokenHash: sha256(input.token),
      newPasswordHash,
    });

    if (!updated) {
      throw new AppError(
        'Password reset token is invalid or expired',
        400,
        'INVALID_RESET_TOKEN'
      );
    }
  }

  async changePassword(
    userId: string,
    input: ChangePasswordInput
  ): Promise<void> {
    const user = await this.repository.findUserAuthById(userId);
    if (!user) {
      throw new AppError('User not found', 404, 'USER_NOT_FOUND');
    }

    const currentValid = await comparePassword(
      input.currentPassword,
      user.passwordHash
    );
    if (!currentValid) {
      throw new AppError(
        'Current password is incorrect',
        400,
        'INVALID_CURRENT_PASSWORD'
      );
    }

    const newPasswordHash = await hashPassword(input.newPassword);
    await this.repository.changePasswordAndRevokeAllSessions(
      userId,
      newPasswordHash
    );
  }

  async createEmployee(input: CreateEmployeeInput): Promise<PublicUser> {
    const passwordHash = await hashPassword(input.password);
    return this.repository.createUser({
      email: input.email,
      passwordHash,
      fullName: input.fullName,
      phone: input.phone,
      role: UserRole.EMPLOYEE,
    });
  }
}
