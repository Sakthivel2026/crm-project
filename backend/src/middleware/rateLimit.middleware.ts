import { rateLimit } from 'express-rate-limit';

export function createAuthRateLimiter(max = 30, windowMs = 15 * 60 * 1000) {
  return rateLimit({
    windowMs,
    max,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    message: {
      success: false,
      error: {
        code: 'TOO_MANY_REQUESTS',
        message: 'Too many authentication attempts. Please try again later.',
      },
    },
  });
}

export const authRateLimiter = createAuthRateLimiter(30, 15 * 60 * 1000);
export const passwordResetRateLimiter = createAuthRateLimiter(10, 15 * 60 * 1000);
