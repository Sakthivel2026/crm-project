import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { loadEnvironment, parseNodeEnv } from '../src/config/env';

describe('environment configuration', () => {
  it('accepts the supported NODE_ENV values and defaults only when unset', () => {
    assert.equal(parseNodeEnv(undefined), 'development');
    assert.equal(parseNodeEnv('development'), 'development');
    assert.equal(parseNodeEnv('test'), 'test');
    assert.equal(parseNodeEnv('production'), 'production');
  });

  it('rejects invalid NODE_ENV values instead of falling back to development', () => {
    for (const value of ['', 'prod', 'staging', 'Production']) {
      assert.throws(
        () => parseNodeEnv(value),
        /Invalid NODE_ENV value.*Expected "development", "test", or "production"/
      );
    }
  });

  it('preserves development and test fallback configuration', () => {
    for (const NODE_ENV of ['development', 'test']) {
      const config = loadEnvironment({ NODE_ENV });
      assert.equal(
        config.databaseUrl,
        'postgresql://postgres:postgres@localhost:5432/crm_db?schema=public'
      );
      assert.equal(config.jwt.accessSecret, 'dev_access_secret_replace_in_production');
      assert.equal(config.jwt.refreshSecret, 'dev_refresh_secret_replace_in_production');
    }
  });

  it('requires DATABASE_URL in production', () => {
    assert.throws(
      () => loadEnvironment({ NODE_ENV: 'production' }),
      /Missing required environment variable: DATABASE_URL/
    );
  });

  it('requires both JWT secrets in production and never uses development fallbacks', () => {
    const withDatabase = {
      NODE_ENV: 'production',
      DATABASE_URL: 'postgresql://db.example/crm',
    };

    assert.throws(
      () => loadEnvironment(withDatabase),
      /Missing required environment variable: JWT_ACCESS_SECRET/
    );
    assert.throws(
      () =>
        loadEnvironment({
          ...withDatabase,
          JWT_ACCESS_SECRET: 'production-access-secret',
        }),
      /Missing required environment variable: JWT_REFRESH_SECRET/
    );

    const config = loadEnvironment({
      ...withDatabase,
      JWT_ACCESS_SECRET: 'production-access-secret',
      JWT_REFRESH_SECRET: 'production-refresh-secret',
    });
    assert.equal(config.jwt.accessSecret, 'production-access-secret');
    assert.equal(config.jwt.refreshSecret, 'production-refresh-secret');
    assert.notEqual(config.jwt.accessSecret, 'dev_access_secret_replace_in_production');
    assert.notEqual(config.jwt.refreshSecret, 'dev_refresh_secret_replace_in_production');
  });
});
