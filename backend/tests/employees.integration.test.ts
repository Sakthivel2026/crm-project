import { UserRole } from '@prisma/client';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { createApp } from '../src/app';
import { prisma } from '../src/config/prisma';
import { hashPassword } from '../src/utils/password';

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

describe('Stage B Employee Management & Profile Integration', () => {
  const createdUserIds: string[] = [];
  const runId = crypto.randomUUID().slice(0, 8);

  const adminEmail = `stageb.admin.${runId}@crm-test.local`;
  const password = 'StageBPassword123!';
  const emp1Email = `stageb.emp1.${runId}@crm-test.local`;
  const emp2Email = `stageb.emp2.${runId}@crm-test.local`;

  let server: http.Server;
  let baseUrl = '';
  let adminToken = '';
  let emp1Id = '';
  let emp2Id = '';

  before(async () => {
    const passwordHash = await hashPassword(password);

    const admin = await prisma.user.create({
      data: {
        email: adminEmail,
        passwordHash,
        fullName: 'Stage B Admin',
        role: UserRole.ADMIN,
        isActive: true,
      },
      select: { id: true },
    });
    createdUserIds.push(admin.id);

    const emp1 = await prisma.user.create({
      data: {
        email: emp1Email,
        passwordHash,
        fullName: `Alpha Agent ${runId}`,
        phone: '+15551110001',
        role: UserRole.EMPLOYEE,
        isActive: true,
      },
      select: { id: true },
    });
    emp1Id = emp1.id;
    createdUserIds.push(emp1.id);

    const emp2 = await prisma.user.create({
      data: {
        email: emp2Email,
        passwordHash,
        fullName: `Beta Agent ${runId}`,
        phone: '+15551110002',
        role: UserRole.EMPLOYEE,
        isActive: false,
      },
      select: { id: true },
    });
    emp2Id = emp2.id;
    createdUserIds.push(emp2.id);

    const app = createApp({ disableRateLimit: true });
    server = http.createServer(app);
    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address() as AddressInfo;
        baseUrl = `http://127.0.0.1:${addr.port}`;
        resolve();
      });
    });

    const adminLogin = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: adminEmail, password },
    });
    assert.equal(adminLogin.status, 200);
    adminToken = (adminLogin.json.data as { tokens: { accessToken: string } })
      .tokens.accessToken;
  });

  after(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));
    if (createdUserIds.length > 0) {
      await prisma.user.deleteMany({
        where: { id: { in: createdUserIds } },
      });
    }
    await prisma.$disconnect();
  });

  it('allows authenticated employee to update own profile via PATCH /api/v1/auth/me', async () => {
    const loginRes = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: emp1Email, password },
    });
    assert.equal(loginRes.status, 200);
    const empToken = (loginRes.json.data as { tokens: { accessToken: string } })
      .tokens.accessToken;

    const emptyPatch = await requestJson(baseUrl, '/api/v1/auth/me', {
      method: 'PATCH',
      token: empToken,
      body: {},
    });
    assert.equal(emptyPatch.status, 400);
    assert.equal(emptyPatch.json.error?.code, 'VALIDATION_ERROR');

    const updateRes = await requestJson(baseUrl, '/api/v1/auth/me', {
      method: 'PATCH',
      token: empToken,
      body: {
        fullName: `Alpha Updated ${runId}`,
        phone: '+15559990001',
        role: 'ADMIN', // Ignored by Zod/service; role must remain EMPLOYEE
      },
    });
    assert.equal(updateRes.status, 200);
    const updatedUser = (updateRes.json.data as {
      user: { fullName: string; phone: string; role: string; passwordHash?: string };
    }).user;
    assert.equal(updatedUser.fullName, `Alpha Updated ${runId}`);
    assert.equal(updatedUser.phone, '+15559990001');
    assert.equal(updatedUser.role, 'EMPLOYEE');
    assert.equal(updatedUser.passwordHash, undefined);
  });

  it('enforces ADMIN-only authorization on /api/v1/admin/employees endpoints', async () => {
    const empLogin = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: emp1Email, password },
    });
    const empToken = (empLogin.json.data as { tokens: { accessToken: string } })
      .tokens.accessToken;

    const unauth = await requestJson(baseUrl, '/api/v1/admin/employees');
    assert.equal(unauth.status, 401);

    const forbiddenList = await requestJson(baseUrl, '/api/v1/admin/employees', {
      token: empToken,
    });
    assert.equal(forbiddenList.status, 403);

    const forbiddenDetail = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${emp1Id}`,
      { token: empToken }
    );
    assert.equal(forbiddenDetail.status, 403);

    const forbiddenPatch = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${emp1Id}`,
      { method: 'PATCH', token: empToken, body: { fullName: 'Hacked' } }
    );
    assert.equal(forbiddenPatch.status, 403);
  });

  it('lists employees with pagination, search, and isActive filtering', async () => {
    const searchRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees?search=${encodeURIComponent(runId)}&page=1&limit=10`,
      { token: adminToken }
    );
    assert.equal(searchRes.status, 200);
    const listData = searchRes.json.data as {
      employees: Array<{ id: string; role: string; passwordHash?: string }>;
      pagination: { total: number; page: number; limit: number };
    };
    assert.equal(listData.pagination.total, 2);
    assert.equal(listData.employees.length, 2);
    assert.ok(listData.employees.every((e) => e.role === 'EMPLOYEE'));
    assert.ok(listData.employees.every((e) => e.passwordHash === undefined));

    const inactiveRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees?search=${encodeURIComponent(runId)}&isActive=false`,
      { token: adminToken }
    );
    assert.equal(inactiveRes.status, 200);
    const inactiveData = inactiveRes.json.data as {
      employees: Array<{ id: string; isActive: boolean }>;
      pagination: { total: number };
    };
    assert.equal(inactiveData.pagination.total, 1);
    assert.equal(inactiveData.employees[0].id, emp2Id);
    assert.equal(inactiveData.employees[0].isActive, false);

    const badQuery = await requestJson(
      baseUrl,
      '/api/v1/admin/employees?isActive=invalid',
      { token: adminToken }
    );
    assert.equal(badQuery.status, 400);
    assert.equal(badQuery.json.error?.code, 'VALIDATION_ERROR');
  });

  it('returns employee details with summary and validates UUID params', async () => {
    const badUuid = await requestJson(
      baseUrl,
      '/api/v1/admin/employees/not-a-uuid',
      { token: adminToken }
    );
    assert.equal(badUuid.status, 400);
    assert.equal(badUuid.json.error?.code, 'VALIDATION_ERROR');

    const missingRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${crypto.randomUUID()}`,
      { token: adminToken }
    );
    assert.equal(missingRes.status, 404);
    assert.equal(missingRes.json.error?.code, 'EMPLOYEE_NOT_FOUND');

    const detailRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${emp1Id}`,
      { token: adminToken }
    );
    assert.equal(detailRes.status, 200);
    const detail = detailRes.json.data as {
      employee: { id: string; email: string };
      summary: {
        assignedLeadsCount: number;
        callsMadeCount: number;
        pendingFollowUpsCount: number;
        pendingTasksCount: number;
        completedTasksCount: number;
        reviewsCount: number;
        averageRating: number | null;
        activeSessionsCount: number;
      };
    };
    assert.equal(detail.employee.id, emp1Id);
    assert.equal(detail.summary.assignedLeadsCount, 0);
    assert.equal(detail.summary.averageRating, null);
    assert.ok(detail.summary.activeSessionsCount >= 1);
  });

  it('updates employee, atomically revokes refresh sessions on deactivation, and restores on activation', async () => {
    // Log in emp1 twice to verify ALL sessions are revoked atomically
    const loginA = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: emp1Email, password },
    });
    const loginB = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: emp1Email, password },
    });
    const tokensA = (loginA.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;
    const tokensB = (loginB.json.data as {
      tokens: { accessToken: string; refreshToken: string };
    }).tokens;

    // Duplicate email conflict check
    const conflictRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${emp1Id}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { email: emp2Email },
      }
    );
    assert.equal(conflictRes.status, 409);
    assert.equal(conflictRes.json.error?.code, 'CONFLICT');

    // Deactivate emp1 via /status endpoint
    const deactivateRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${emp1Id}/status`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { isActive: false },
      }
    );
    assert.equal(deactivateRes.status, 200);
    const deactivateData = deactivateRes.json.data as {
      employee: { isActive: boolean };
      revokedSessions: number;
    };
    assert.equal(deactivateData.employee.isActive, false);
    assert.ok(deactivateData.revokedSessions >= 2);

    // Existing access & refresh tokens are immediately rejected
    const meA = await requestJson(baseUrl, '/api/v1/auth/me', {
      token: tokensA.accessToken,
    });
    assert.equal(meA.status, 401);

    const refreshB = await requestJson(baseUrl, '/api/v1/auth/refresh', {
      method: 'POST',
      body: { refreshToken: tokensB.refreshToken },
    });
    assert.equal(refreshB.status, 401);

    // Deactivated employee cannot sign in
    const blockedLogin = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: emp1Email, password },
    });
    assert.equal(blockedLogin.status, 403);
    assert.equal(blockedLogin.json.error?.code, 'ACCOUNT_DISABLED');

    // Reactivate & update name via PATCH /admin/employees/:id
    const reactivateRes = await requestJson(
      baseUrl,
      `/api/v1/admin/employees/${emp1Id}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { isActive: true, fullName: `Alpha Restored ${runId}` },
      }
    );
    assert.equal(reactivateRes.status, 200);
    const reactivateData = reactivateRes.json.data as {
      employee: { isActive: boolean; fullName: string };
      revokedSessions: number;
    };
    assert.equal(reactivateData.employee.isActive, true);
    assert.equal(reactivateData.employee.fullName, `Alpha Restored ${runId}`);
    assert.equal(reactivateData.revokedSessions, 0);

    // Employee can sign in again after reactivation
    const restoredLogin = await requestJson(baseUrl, '/api/v1/auth/login', {
      method: 'POST',
      body: { email: emp1Email, password },
    });
    assert.equal(restoredLogin.status, 200);
  });
});
