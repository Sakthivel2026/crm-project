import { UserRole } from '@prisma/client';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import express from 'express';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { createApp } from '../src/app';
import { prisma } from '../src/config/prisma';
import { createAuthRateLimiter } from '../src/middleware/rateLimit.middleware';
import { AuthRepository } from '../src/modules/auth/auth.repository';
import { AuthService } from '../src/modules/auth/auth.service';
import {
  EmailService,
  PasswordResetEmailPayload,
} from '../src/services/email/email.service';
import { initializeSocketServer } from '../src/sockets';
import { hashPassword } from '../src/utils/password';

class CapturingEmailService implements EmailService {
  public readonly sent: PasswordResetEmailPayload[] = [];

  async sendPasswordResetEmail(payload: PasswordResetEmailPayload): Promise<void> {
    this.sent.push(payload);
  }
}

interface ApiJson {
  success: boolean;
  data?: Record<string, unknown>;
  message?: string;
  error?: {
    code: string;
    message: string;
    details?: Array<{ field: string; message: string }>;
  };
}

async function requestJson(
  baseUrl: string,
  path: string,
  options: {
    method?: string;
    body?: unknown;
    token?: string;
  } = {}
): Promise<{ status: number; json: ApiJson }> {
  const headers: Record<string, string> = {
    'Content-Type': 'application/json',
  };
  if (options.token) {
    headers['Authorization'] = `Bearer ${options.token}`;
  }

  const res = await fetch(`${baseUrl}${path}`, {
    method: options.method ?? 'GET',
    headers,
    body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
  });

  const json = (await res.json()) as ApiJson;
  return { status: res.status, json };
}

async function connectSocketAndCheckAuth(
  baseUrl: string,
  token?: string
): Promise<{ connected: boolean }> {
  const wsBase = baseUrl.replace(/^http/, 'ws');
  const wsUrl = `${wsBase}/socket.io/?EIO=4&transport=websocket`;

  return new Promise((resolve) => {
    const ws = new WebSocket(wsUrl);
    let settled = false;

    const finish = (connected: boolean) => {
      if (settled) return;
      settled = true;
      try {
        ws.close();
      } catch {
        // Ignore close errors during test teardown.
      }
      resolve({ connected });
    };

    const timer = setTimeout(() => finish(false), 3000);

    ws.addEventListener('message', (event) => {
      const msg = String(event.data);
      // Engine.IO open packet starts with '0'
      if (msg.startsWith('0')) {
        const connectFrame = token
          ? `40${JSON.stringify({ token })}`
          : '40';
        ws.send(connectFrame);
        return;
      }
      // Socket.IO CONNECT ack starts with '40'
      if (msg.startsWith('40')) {
        clearTimeout(timer);
        finish(true);
        return;
      }
      // Socket.IO CONNECT_ERROR starts with '44'
      if (msg.startsWith('44')) {
        clearTimeout(timer);
        finish(false);
      }
    });

    ws.addEventListener('error', () => {
      clearTimeout(timer);
      finish(false);
    });

    ws.addEventListener('close', () => {
      clearTimeout(timer);
      finish(false);
    });
  });
}

describe('CRM Stage 2 Backend Authentication Integration', () => {
  const createdUserIds: string[] = [];
  const emailService = new CapturingEmailService();
  const authService = new AuthService(new AuthRepository(), emailService);

  let server: http.Server;
  let io: ReturnType<typeof initializeSocketServer>;
  let baseUrl = '';

  const testRunId = crypto.randomUUID().slice(0, 8);
  const adminEmail = `admin.${testRunId}@crm-test.local`;
  const adminPassword = 'AdminPassword123!';
  const disabledEmail = `disabled.${testRunId}@crm-test.local`;
  const employeeEmail = `employee.${testRunId}@crm-test.local`;
  const employeePassword = 'EmployeePassword123!';

  before(async () => {
    const admin = await prisma.user.create({
      data: {
        email: adminEmail,
        passwordHash: await hashPassword(adminPassword),
        fullName: 'Test Admin',
        role: UserRole.ADMIN,
        isActive: true,
      },
      select: { id: true },
    });
    createdUserIds.push(admin.id);

    const disabledUser = await prisma.user.create({
      data: {
        email: disabledEmail,
        passwordHash: await hashPassword(adminPassword),
        fullName: 'Disabled User',
        role: UserRole.EMPLOYEE,
        isActive: false,
      },
      select: { id: true },
    });
    createdUserIds.push(disabledUser.id);

    const app = createApp({ authService, disableRateLimit: true });
    server = http.createServer(app);
    io = initializeSocketServer(server);

    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address() as AddressInfo;
        baseUrl = `http://127.0.0.1:${addr.port}`;
        resolve();
      });
    });
  });

  after(async () => {
    io.close();
    await new Promise<void>((resolve) => server.close(() => resolve()));

    if (createdUserIds.length > 0) {
      await prisma.user.deleteMany({
        where: { id: { in: createdUserIds } },
      });
    }
    await prisma.$disconnect();
  });

  it('preserves GET /api/v1/health endpoint', async () => {
    const res = await requestJson(baseUrl, '/api/v1/health');
    assert.equal(res.status, 200);
    assert.equal(res.json.success, true);
  });

  it('validates login inputs with Zod and blocks invalid/disabled users', async () => {
    const invalid = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: 'not-an-email', password: '' },
    });
    assert.equal(invalid.status, 400);
    assert.equal(invalid.json.error?.code, 'VALIDATION_ERROR');

    const wrongPass = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: adminEmail, password: 'WrongPassword!' },
    });
    assert.equal(wrongPass.status, 401);
    assert.equal(wrongPass.json.error?.code, 'INVALID_CREDENTIALS');

    const disabled = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: disabledEmail, password: adminPassword },
    });
    assert.equal(disabled.status, 403);
    assert.equal(disabled.json.error?.code, 'ACCOUNT_DISABLED');
  });

  it('logs in ADMIN via /api/v1/auth/login, fetches /auth/me, and enforces ADMIN-only employee creation', async () => {
    const loginRes = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: adminEmail, password: adminPassword, deviceName: 'test-suite' },
    });
    assert.equal(loginRes.status, 200);
    assert.equal(loginRes.json.success, true);

    const data = loginRes.json.data as {
      user: { id: string; role: string; email: string; passwordHash?: string };
      tokens: { accessToken: string; refreshToken: string };
    };
    assert.equal(data.user.role, 'ADMIN');
    assert.equal(data.user.email, adminEmail);
    assert.equal(data.user.passwordHash, undefined);
    assert.ok(data.tokens.accessToken);
    assert.ok(data.tokens.refreshToken);

    const meRes = await requestJson(baseUrl, '/api/v1/auth/me', {
      token: data.tokens.accessToken,
    });
    assert.equal(meRes.status, 200);

    const createEmpRes = await requestJson(baseUrl, '/api/v1/admin/employees', {
      method: 'POST',
      token: data.tokens.accessToken,
      body: {
        email: employeeEmail,
        password: employeePassword,
        fullName: 'Test Employee',
        phone: '+15550001234',
      },
    });
    assert.equal(createEmpRes.status, 201);
    const createdEmp = (createEmpRes.json.data as {
      user: { id: string; role: string; email: string; passwordHash?: string };
    }).user;
    createdUserIds.push(createdEmp.id);
    assert.equal(createdEmp.role, 'EMPLOYEE');
    assert.equal(createdEmp.passwordHash, undefined);

    // Duplicate email returns 409 CONFLICT
    const dupRes = await requestJson(baseUrl, '/api/v1/admin/employees', {
      method: 'POST',
      token: data.tokens.accessToken,
      body: {
        email: employeeEmail,
        password: employeePassword,
        fullName: 'Duplicate Employee',
      },
    });
    assert.equal(dupRes.status, 409);
    assert.equal(dupRes.json.error?.code, 'CONFLICT');

    // Employee login resolves EMPLOYEE role from DB and is blocked from admin employee creation
    const empLogin = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    assert.equal(empLogin.status, 200);
    const empData = empLogin.json.data as {
      user: { role: string };
      tokens: { accessToken: string };
    };
    assert.equal(empData.user.role, 'EMPLOYEE');

    const forbiddenCreate = await requestJson(baseUrl, '/api/v1/admin/employees', {
      method: 'POST',
      token: empData.tokens.accessToken,
      body: {
        email: `blocked.${testRunId}@crm-test.local`,
        password: employeePassword,
        fullName: 'Blocked Create',
      },
    });
    assert.equal(forbiddenCreate.status, 403);
    assert.equal(forbiddenCreate.json.error?.code, 'FORBIDDEN');
  });

  it('rotates refresh tokens atomically, blocks concurrent races, and revokes family on reuse', async () => {
    const loginRes = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    assert.equal(loginRes.status, 200);
    const initialTokens = (loginRes.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;

    // 1. Standard rotation
    const refresh1 = await requestJson(baseUrl, '/api/v1/auth/refresh', {
      method: 'POST',
      body: { refreshToken: initialTokens.refreshToken },
    });
    assert.equal(refresh1.status, 200);
    const rotatedTokens = (refresh1.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;
    assert.notEqual(rotatedTokens.refreshToken, initialTokens.refreshToken);

    // 2. Reuse detection: replaying initialTokens.refreshToken revokes entire family
    const replayRes = await requestJson(baseUrl, '/api/v1/auth/refresh', {
      method: 'POST',
      body: { refreshToken: initialTokens.refreshToken },
    });
    assert.equal(replayRes.status, 401);
    assert.equal(replayRes.json.error?.code, 'TOKEN_REUSE_DETECTED');

    // Newer rotated token in the same family must now also be revoked
    const revokedNewRefresh = await requestJson(baseUrl, '/api/v1/auth/refresh', {
      method: 'POST',
      body: { refreshToken: rotatedTokens.refreshToken },
    });
    assert.equal(revokedNewRefresh.status, 401);

    const revokedNewAccess = await requestJson(baseUrl, '/api/v1/auth/me', {
      token: rotatedTokens.accessToken,
    });
    assert.equal(revokedNewAccess.status, 401);

    // 3. Concurrent refresh protection: at most 1 of 2 simultaneous refresh calls can succeed
    const login2 = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    const concurrentToken = (login2.json.data as {
      tokens: { refreshToken: string };
    }).tokens.refreshToken;

    const [raceA, raceB] = await Promise.all([
      requestJson(baseUrl, '/api/v1/auth/refresh', {
        method: 'POST',
        body: { refreshToken: concurrentToken },
      }),
      requestJson(baseUrl, '/api/v1/auth/refresh', {
        method: 'POST',
        body: { refreshToken: concurrentToken },
      }),
    ]);

    const statuses = [raceA.status, raceB.status].sort();
    assert.equal(statuses.filter((s) => s === 200).length <= 1, true);
    assert.deepEqual(statuses, [200, 401]);
  });

  it('revokes sessions on logout and logout-all', async () => {
    const loginA = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    const tokensA = (loginA.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;

    const logoutRes = await requestJson(baseUrl, '/api/v1/auth/logout', {
      method: 'POST',
      body: { refreshToken: tokensA.refreshToken },
    });
    assert.equal(logoutRes.status, 200);

    const meAfterLogout = await requestJson(baseUrl, '/api/v1/auth/me', {
      token: tokensA.accessToken,
    });
    assert.equal(meAfterLogout.status, 401);

    const refreshAfterLogout = await requestJson(baseUrl, '/api/v1/auth/refresh', {
      method: 'POST',
      body: { refreshToken: tokensA.refreshToken },
    });
    assert.equal(refreshAfterLogout.status, 401);

    // Multi-session logout-all
    const loginB = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    const loginC = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    const tokensB = (loginB.json.data as {
      tokens: { accessToken: string };
    }).tokens;
    const tokensC = (loginC.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;

    const logoutAllRes = await requestJson(baseUrl, '/api/v1/auth/logout-all', {
      method: 'POST',
      token: tokensB.accessToken,
    });
    assert.equal(logoutAllRes.status, 200);

    const meCAfter = await requestJson(baseUrl, '/api/v1/auth/me', {
      token: tokensC.accessToken,
    });
    assert.equal(meCAfter.status, 401);
  });

  it('supports change-password (revoking all sessions) and forgot/reset-password via EmailService', async () => {
    const loginRes = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: employeePassword },
    });
    const tokens = (loginRes.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;

    const nextPassword = 'ChangedPassword456!';
    const changeRes = await requestJson(baseUrl, '/api/v1/auth/change-password', {
      method: 'POST',
      token: tokens.accessToken,
      body: {
        currentPassword: employeePassword,
        newPassword: nextPassword,
      },
    });
    assert.equal(changeRes.status, 200);

    // Existing sessions must be revoked after password change
    const meAfterChange = await requestJson(baseUrl, '/api/v1/auth/me', {
      token: tokens.accessToken,
    });
    assert.equal(meAfterChange.status, 401);

    // Forgot password delivers reset token to EmailService only (never in HTTP response)
    const forgotRes = await requestJson(baseUrl, '/api/v1/auth/forgot-password', {
      method: 'POST',
      body: { email: employeeEmail },
    });
    assert.equal(forgotRes.status, 200);
    assert.equal(forgotRes.json.data, undefined);
    assert.equal(emailService.sent.length, 1);

    const resetToken = emailService.sent[0].resetToken;
    const resetPassword = 'ResetPassword789!';
    const resetRes = await requestJson(baseUrl, '/api/v1/auth/reset-password', {
      method: 'POST',
      body: { token: resetToken, newPassword: resetPassword },
    });
    assert.equal(resetRes.status, 200);

    // Replaying the reset token fails
    const replayReset = await requestJson(baseUrl, '/api/v1/auth/reset-password', {
      method: 'POST',
      body: { token: resetToken, newPassword: 'AnotherPassword999!' },
    });
    assert.equal(replayReset.status, 400);

    // Logging in with the reset password succeeds
    const finalLogin = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: employeeEmail, password: resetPassword },
    });
    assert.equal(finalLogin.status, 200);
  });

  it('authenticates Socket.IO connections with Access JWT and rejects unauthenticated sockets', async () => {
    const unauthSocket = await connectSocketAndCheckAuth(baseUrl);
    assert.equal(unauthSocket.connected, false);

    const badJwtSocket = await connectSocketAndCheckAuth(baseUrl, 'invalid.jwt.token');
    assert.equal(badJwtSocket.connected, false);

    const loginRes = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: adminEmail, password: adminPassword },
    });
    const accessToken = (loginRes.json.data as {
      tokens: { accessToken: string };
    }).tokens.accessToken;

    const validSocket = await connectSocketAndCheckAuth(baseUrl, accessToken);
    assert.equal(validSocket.connected, true);
  });

  it('enforces express-rate-limit with 429 TOO_MANY_REQUESTS', async () => {
    const rateApp = express();
    rateApp.post('/limited', createAuthRateLimiter(2, 60_000), (_req, res) => {
      res.status(200).json({ success: true });
    });

    const rateServer = http.createServer(rateApp);
    await new Promise<void>((resolve) => rateServer.listen(0, '127.0.0.1', resolve));
    const addr = rateServer.address() as AddressInfo;
    const rateUrl = `http://127.0.0.1:${addr.port}/limited`;

    try {
      const r1 = await fetch(rateUrl, { method: 'POST' });
      const r2 = await fetch(rateUrl, { method: 'POST' });
      const r3 = await fetch(rateUrl, { method: 'POST' });

      assert.equal(r1.status, 200);
      assert.equal(r2.status, 200);
      assert.equal(r3.status, 429);
      const body3 = (await r3.json()) as ApiJson;
      assert.equal(body3.error?.code, 'TOO_MANY_REQUESTS');
    } finally {
      await new Promise<void>((resolve) => rateServer.close(() => resolve()));
    }
  });
});
