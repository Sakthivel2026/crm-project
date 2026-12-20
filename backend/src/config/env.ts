import dotenv from 'dotenv';

dotenv.config();

export type NodeEnvironment = 'development' | 'test' | 'production';

export function parseNodeEnv(value: string | undefined): NodeEnvironment {
  if (value === undefined || value === 'development') {
    return 'development';
  }
  if (value === 'production' || value === 'test') {
    return value;
  }

  throw new Error(
    `Invalid NODE_ENV value "${value}". Expected "development", "test", or "production".`
  );
}

function parseNumber(value: string | undefined, fallback: number): number {
  if (!value) return fallback;
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

function requireInProduction(
  key: string,
  fallback: string,
  nodeEnv: NodeEnvironment,
  value: string | undefined
): string {
  if (value && value.trim().length > 0) {
    return value.trim();
  }
  if (nodeEnv === 'production') {
    throw new Error(`Missing required environment variable: ${key}`);
  }
  return fallback;
}

function parseDurationMs(value: string, fallbackMs: number): number {
  const match = /^(\d+)\s*(s|m|h|d)$/i.exec(value.trim());
  if (!match) return fallbackMs;
  const amount = Number(match[1]);
  const unit = match[2].toLowerCase();
  const multipliers: Record<string, number> = {
    s: 1000,
    m: 60 * 1000,
    h: 60 * 60 * 1000,
    d: 24 * 60 * 60 * 1000,
  };
  return amount * (multipliers[unit] ?? 1000);
}

export function loadEnvironment(source: NodeJS.ProcessEnv) {
  const nodeEnv = parseNodeEnv(source.NODE_ENV);
  const refreshExpiresIn = source.JWT_REFRESH_EXPIRES_IN?.trim() || '7d';

  return {
    nodeEnv,
    isProduction: nodeEnv === 'production',
    host: source.HOST?.trim() || '0.0.0.0',
    port: parseNumber(source.PORT, 4000),
    corsOrigin: source.CORS_ORIGIN?.trim() || '*',
    databaseUrl: requireInProduction(
      'DATABASE_URL',
      'postgresql://postgres:postgres@localhost:5432/crm_db?schema=public',
      nodeEnv,
      source.DATABASE_URL
    ),
    jwt: {
      accessSecret: requireInProduction(
        'JWT_ACCESS_SECRET',
        'dev_access_secret_replace_in_production',
        nodeEnv,
        source.JWT_ACCESS_SECRET
      ),
      refreshSecret: requireInProduction(
        'JWT_REFRESH_SECRET',
        'dev_refresh_secret_replace_in_production',
        nodeEnv,
        source.JWT_REFRESH_SECRET
      ),
      accessExpiresIn: source.JWT_ACCESS_EXPIRES_IN?.trim() || '15m',
      refreshExpiresIn,
      refreshExpiresMs: parseDurationMs(
        refreshExpiresIn,
        7 * 24 * 60 * 60 * 1000
      ),
    },
    bcrypt: {
      saltRounds: parseNumber(source.BCRYPT_SALT_ROUNDS, 12),
    },
    passwordReset: {
      expiresMinutes: parseNumber(source.PASSWORD_RESET_EXPIRES_MINUTES, 15),
    },
  } as const;
}

export const env = loadEnvironment(process.env);
