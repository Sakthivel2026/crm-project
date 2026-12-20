import { Request, Response } from 'express';
import { AppError } from '../../middleware/errorHandler';
import {
  ChangePasswordInput,
  CreateEmployeeInput,
  ForgotPasswordInput,
  LoginInput,
  LogoutInput,
  RefreshInput,
  ResetPasswordInput,
  UpdateProfileInput,
} from './auth.schema';
import { AuthService } from './auth.service';
import { SessionMetadata } from './auth.types';

function extractSessionMetadata(req: Request): SessionMetadata {
  const userAgent = req.get('user-agent');
  return {
    userAgent: userAgent ? userAgent.slice(0, 255) : undefined,
    ipAddress: req.ip,
  };
}

export class AuthController {
  constructor(private readonly authService: AuthService = new AuthService()) {}

  login = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as LoginInput;
    const result = await this.authService.login(input, extractSessionMetadata(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  refresh = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as RefreshInput;
    const result = await this.authService.refresh(
      input.refreshToken,
      extractSessionMetadata(req)
    );

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  logout = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as LogoutInput;
    await this.authService.logout(input.refreshToken);

    res.status(200).json({
      success: true,
      message: 'Logged out successfully',
    });
  };

  logoutAll = async (req: Request, res: Response): Promise<void> => {
    if (!req.user) {
      throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
    }

    const revokedCount = await this.authService.logoutAll(req.user.id);

    res.status(200).json({
      success: true,
      data: { revokedSessions: revokedCount },
      message: 'All sessions have been revoked',
    });
  };

  me = async (req: Request, res: Response): Promise<void> => {
    if (!req.user) {
      throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
    }

    const user = await this.authService.getProfile(req.user.id);

    res.status(200).json({
      success: true,
      data: { user },
    });
  };

  updateMe = async (req: Request, res: Response): Promise<void> => {
    if (!req.user) {
      throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
    }

    const input = req.body as UpdateProfileInput;
    const user = await this.authService.updateProfile(req.user.id, input);

    res.status(200).json({
      success: true,
      data: { user },
    });
  };

  forgotPassword = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as ForgotPasswordInput;
    await this.authService.forgotPassword(input);

    res.status(200).json({
      success: true,
      message:
        'If an account with that email exists, password reset instructions have been processed.',
    });
  };

  resetPassword = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as ResetPasswordInput;
    await this.authService.resetPassword(input);

    res.status(200).json({
      success: true,
      message: 'Password has been reset successfully. Please sign in again.',
    });
  };

  changePassword = async (req: Request, res: Response): Promise<void> => {
    if (!req.user) {
      throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
    }

    const input = req.body as ChangePasswordInput;
    await this.authService.changePassword(req.user.id, input);

    res.status(200).json({
      success: true,
      message: 'Password changed successfully. Please sign in again.',
    });
  };

  createEmployee = async (req: Request, res: Response): Promise<void> => {
    const input = req.body as CreateEmployeeInput;
    const employee = await this.authService.createEmployee(input);

    res.status(201).json({
      success: true,
      data: { user: employee },
    });
  };
}
