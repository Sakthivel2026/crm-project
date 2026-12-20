export interface PasswordResetEmailPayload {
  to: string;
  fullName: string;
  resetToken: string;
  expiresAt: Date;
}

/**
 * Abstraction for transactional email delivery.
 *
 * Production deployments must provide an SMTP/provider implementation
 * (e.g., Nodemailer, SES, SendGrid) to deliver password-reset tokens.
 */
export interface EmailService {
  sendPasswordResetEmail(payload: PasswordResetEmailPayload): Promise<void>;
}

/**
 * Default placeholder implementation used until an SMTP/email provider is configured.
 * Never logs or exposes the reset token.
 */
export class UnconfiguredEmailService implements EmailService {
  async sendPasswordResetEmail(payload: PasswordResetEmailPayload): Promise<void> {
    console.info(
      `[EmailService] Password reset requested for ${payload.to}; live delivery requires an SMTP/email provider implementation.`
    );
  }
}

export const defaultEmailService: EmailService = new UnconfiguredEmailService();
