import {
  CallOutcome,
  FollowUpStatus,
  LeadPriority,
  LeadStatus,
  NotificationType,
  TaskStatus,
  UserRole,
} from '@prisma/client';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { createApp } from '../src/app';
import { prisma } from '../src/config/prisma';
import {
  closeSocketServer,
  initializeSocketServer,
  SOCKET_EVENTS,
} from '../src/sockets';
import { hashPassword } from '../src/utils/password';

interface ApiJson {
  success: boolean;
  data?: Record<string, unknown>;
  error?: {
    code: string;
    message: string;
    details?: Array<{ field: string; message: string }>;
  };
}

interface ReceivedSocketEvent {
  event: string;
  payload: Record<string, unknown>;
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

async function connectSocketIoClient(
  port: number,
  token: string
): Promise<{
  events: ReceivedSocketEvent[];
  waitForEvent: (
    eventName: string,
    predicate?: (payload: Record<string, unknown>) => boolean,
    timeoutMs?: number
  ) => Promise<ReceivedSocketEvent>;
  close: () => Promise<void>;
}> {
  const events: ReceivedSocketEvent[] = [];
  const waiters: Array<{
    eventName: string;
    predicate?: (payload: Record<string, unknown>) => boolean;
    resolve: (ev: ReceivedSocketEvent) => void;
    reject: (err: Error) => void;
    timer: NodeJS.Timeout;
  }> = [];

  const ws = new WebSocket(
    `ws://127.0.0.1:${port}/socket.io/?EIO=4&transport=websocket`
  );

  await new Promise<void>((resolve, reject) => {
    const connectTimer = setTimeout(() => {
      reject(new Error('Timed out waiting for Socket.IO handshake'));
    }, 5000);

    ws.addEventListener('error', () => {
      clearTimeout(connectTimer);
      reject(new Error('WebSocket connection error during Socket.IO handshake'));
    });

    ws.addEventListener('message', (msg) => {
      const data = String(msg.data);

      if (data === '2') {
        ws.send('3');
        return;
      }

      if (data.startsWith('0')) {
        ws.send(`40${JSON.stringify({ token })}`);
        return;
      }

      if (data.startsWith('40')) {
        clearTimeout(connectTimer);
        resolve();
        return;
      }

      if (data.startsWith('44')) {
        clearTimeout(connectTimer);
        reject(new Error(`Socket.IO namespace rejected connection: ${data}`));
        return;
      }

      if (data.startsWith('42')) {
        const parsed = JSON.parse(data.slice(2)) as [
          string,
          Record<string, unknown>,
        ];
        const eventItem: ReceivedSocketEvent = {
          event: parsed[0],
          payload: parsed[1] ?? {},
        };
        events.push(eventItem);

        for (let i = waiters.length - 1; i >= 0; i--) {
          const waiter = waiters[i];
          if (
            waiter.eventName === eventItem.event &&
            (!waiter.predicate || waiter.predicate(eventItem.payload))
          ) {
            clearTimeout(waiter.timer);
            waiters.splice(i, 1);
            waiter.resolve(eventItem);
          }
        }
      }
    });
  });

  const waitForEvent = (
    eventName: string,
    predicate?: (payload: Record<string, unknown>) => boolean,
    timeoutMs = 5000
  ): Promise<ReceivedSocketEvent> => {
    const existing = events.find(
      (ev) => ev.event === eventName && (!predicate || predicate(ev.payload))
    );
    if (existing) {
      return Promise.resolve(existing);
    }

    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        reject(new Error(`Timed out waiting for Socket.IO event "${eventName}"`));
      }, timeoutMs);

      waiters.push({
        eventName,
        predicate,
        resolve,
        reject,
        timer,
      });
    });
  };

  const close = async (): Promise<void> => {
    if (
      ws.readyState === WebSocket.OPEN ||
      ws.readyState === WebSocket.CONNECTING
    ) {
      await new Promise<void>((resolve) => {
        ws.addEventListener('close', () => resolve(), { once: true });
        ws.close();
      });
    }
  };

  return { events, waitForEvent, close };
}

describe('Stage E Follow-ups, Tasks & Reviews Integration', () => {
  const runId = crypto.randomUUID().slice(0, 8);
  const password = 'StageEPassword123!';

  const createdUserIds: string[] = [];
  const createdCustomerIds: string[] = [];
  const createdLeadIds: string[] = [];
  const createdCallIds: string[] = [];
  const createdFollowUpIds: string[] = [];
  const createdTaskIds: string[] = [];
  const createdReviewIds: string[] = [];

  const adminEmail = `stagee.admin.${runId}@crm-test.local`;
  const emp1Email = `stagee.emp1.${runId}@crm-test.local`;
  const emp2Email = `stagee.emp2.${runId}@crm-test.local`;
  const inactiveEmail = `stagee.inactive.${runId}@crm-test.local`;

  let adminId = '';
  let emp1Id = '';
  let emp2Id = '';
  let inactiveEmpId = '';

  let adminToken = '';
  let emp1Token = '';
  let emp2Token = '';

  let customerId = '';
  let otherCustomerId = '';
  let emp1LeadId = '';
  let emp2LeadId = '';
  let reassignLeadId = '';
  let emp1CallId = '';
  let emp2CallId = '';

  let server: http.Server;
  let port = 0;
  let baseUrl = '';

  before(async () => {
    const passwordHash = await hashPassword(password);

    const [admin, emp1, emp2, inactiveEmp] = await Promise.all([
      prisma.user.create({
        data: {
          email: adminEmail,
          passwordHash,
          fullName: 'Stage E Admin',
          role: UserRole.ADMIN,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: emp1Email,
          passwordHash,
          fullName: `Stage E Emp1 ${runId}`,
          phone: '+15557000001',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: emp2Email,
          passwordHash,
          fullName: `Stage E Emp2 ${runId}`,
          phone: '+15557000002',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: inactiveEmail,
          passwordHash,
          fullName: `Stage E Inactive ${runId}`,
          phone: '+15557000003',
          role: UserRole.EMPLOYEE,
          isActive: false,
        },
        select: { id: true },
      }),
    ]);

    adminId = admin.id;
    emp1Id = emp1.id;
    emp2Id = emp2.id;
    inactiveEmpId = inactiveEmp.id;
    createdUserIds.push(adminId, emp1Id, emp2Id, inactiveEmpId);

    const app = createApp({ disableRateLimit: true });
    server = http.createServer(app);
    initializeSocketServer(server);

    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address() as AddressInfo;
        port = addr.port;
        baseUrl = `http://127.0.0.1:${port}`;
        resolve();
      });
    });

    const [adminLogin, emp1Login, emp2Login] = await Promise.all([
      requestJson(baseUrl, '/api/v1/auth/login', {
        method: 'POST',
        body: { email: adminEmail, password },
      }),
      requestJson(baseUrl, '/api/v1/auth/login', {
        method: 'POST',
        body: { email: emp1Email, password },
      }),
      requestJson(baseUrl, '/api/v1/auth/login', {
        method: 'POST',
        body: { email: emp2Email, password },
      }),
    ]);

    assert.equal(adminLogin.status, 200);
    assert.equal(emp1Login.status, 200);
    assert.equal(emp2Login.status, 200);

    adminToken = (
      adminLogin.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;
    emp1Token = (
      emp1Login.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;
    emp2Token = (
      emp2Login.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;

    const [cust1Res, cust2Res] = await Promise.all([
      requestJson(baseUrl, '/api/v1/customers', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage E Customer ${runId}`,
          phone: '+15557100001',
        },
      }),
      requestJson(baseUrl, '/api/v1/customers', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage E Other Customer ${runId}`,
          phone: '+15557100002',
        },
      }),
    ]);
    assert.equal(cust1Res.status, 201);
    assert.equal(cust2Res.status, 201);
    customerId = (cust1Res.json.data?.customer as { id: string }).id;
    otherCustomerId = (cust2Res.json.data?.customer as { id: string }).id;
    createdCustomerIds.push(customerId, otherCustomerId);

    const [lead1Res, lead2Res, lead3Res] = await Promise.all([
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage E Lead 1 ${runId}`,
          phone: '+15557200001',
          customerId,
          assignedToId: emp1Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage E Lead 2 ${runId}`,
          phone: '+15557200002',
          assignedToId: emp2Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage E Reassign Lead ${runId}`,
          phone: '+15557200003',
          assignedToId: emp1Id,
        },
      }),
    ]);

    assert.equal(lead1Res.status, 201);
    assert.equal(lead2Res.status, 201);
    assert.equal(lead3Res.status, 201);
    emp1LeadId = (lead1Res.json.data?.lead as { id: string }).id;
    emp2LeadId = (lead2Res.json.data?.lead as { id: string }).id;
    reassignLeadId = (lead3Res.json.data?.lead as { id: string }).id;
    createdLeadIds.push(emp1LeadId, emp2LeadId, reassignLeadId);

    const [call1Res, call2Res] = await Promise.all([
      requestJson(baseUrl, '/api/v1/calls', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadId,
          outcome: CallOutcome.CONNECTED,
          durationSeconds: 120,
        },
      }),
      requestJson(baseUrl, '/api/v1/calls', {
        method: 'POST',
        token: emp2Token,
        body: {
          leadId: emp2LeadId,
          outcome: CallOutcome.CONNECTED,
          durationSeconds: 60,
        },
      }),
    ]);

    assert.equal(call1Res.status, 201);
    assert.equal(call2Res.status, 201);
    emp1CallId = (call1Res.json.data?.call as { id: string }).id;
    emp2CallId = (call2Res.json.data?.call as { id: string }).id;
    createdCallIds.push(emp1CallId, emp2CallId);
  });

  after(async () => {
    closeSocketServer();
    await new Promise<void>((resolve) => server.close(() => resolve()));

    if (createdReviewIds.length > 0) {
      await prisma.review.deleteMany({
        where: { id: { in: createdReviewIds } },
      });
    }
    if (createdTaskIds.length > 0) {
      await prisma.task.deleteMany({
        where: { id: { in: createdTaskIds } },
      });
    }
    if (createdFollowUpIds.length > 0) {
      await prisma.followUp.deleteMany({
        where: { id: { in: createdFollowUpIds } },
      });
    }
    if (createdCallIds.length > 0) {
      await prisma.callLog.deleteMany({
        where: { id: { in: createdCallIds } },
      });
    }
    if (createdLeadIds.length > 0) {
      await prisma.lead.deleteMany({
        where: { id: { in: createdLeadIds } },
      });
    }
    if (createdCustomerIds.length > 0) {
      await prisma.customer.deleteMany({
        where: { id: { in: createdCustomerIds } },
      });
    }
    if (createdUserIds.length > 0) {
      await prisma.notification.deleteMany({
        where: { recipientId: { in: createdUserIds } },
      });
      await prisma.user.deleteMany({
        where: { id: { in: createdUserIds } },
      });
    }

    await prisma.$disconnect();
  });

  it('manages follow-ups with past-date validation, PATCH details, CANCELLED/terminal validation, overdue=true/false filters, and Socket.IO FOLLOW_UP_UPDATED', async () => {
    const sockEmp1 = await connectSocketIoClient(port, emp1Token);

    try {
      const unauth = await requestJson(baseUrl, '/api/v1/follow-ups');
      assert.equal(unauth.status, 401);

      const invalidUuid = await requestJson(
        baseUrl,
        '/api/v1/follow-ups/not-a-uuid',
        { token: emp1Token }
      );
      assert.equal(invalidUuid.status, 400);

      const missingRes = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${crypto.randomUUID()}`,
        { token: emp1Token }
      );
      assert.equal(missingRes.status, 404);

      // Employee cannot specify another employeeId on POST /follow-ups
      const future1Iso = new Date(Date.now() + 3600_000).toISOString();
      const empImpersonate = await requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadId,
          employeeId: emp2Id,
          scheduledAt: future1Iso,
        },
      });
      assert.equal(empImpersonate.status, 403);

      // Admin cannot schedule follow-up for inactive employee or ADMIN user
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/follow-ups', {
            method: 'POST',
            token: adminToken,
            body: {
              leadId: emp1LeadId,
              employeeId: inactiveEmpId,
              scheduledAt: future1Iso,
            },
          })
        ).status,
        400
      );
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/follow-ups', {
            method: 'POST',
            token: adminToken,
            body: {
              leadId: emp1LeadId,
              employeeId: adminId,
              scheduledAt: future1Iso,
            },
          })
        ).status,
        400
      );

      // Past date rejected and no Socket.IO event emitted on failure
      const pastIso = new Date(Date.now() - 3600_000).toISOString();
      const pastRes = await requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadId,
          scheduledAt: pastIso,
          notes: 'Past date attempt',
        },
      });
      assert.equal(pastRes.status, 400);
      assert.equal(pastRes.json.error?.code, 'INVALID_SCHEDULE_DATE');
      assert.equal(sockEmp1.events.length, 0);

      // Employee 1 creates follow-up on own lead -> updates lead status to FOLLOW_UP + emits FOLLOW_UP_UPDATED
      const createdEventWaiter = sockEmp1.waitForEvent(
        SOCKET_EVENTS.FOLLOW_UP_UPDATED,
        (payload) => payload.action === 'CREATED'
      );
      const createRes = await requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadId,
          callLogId: emp1CallId,
          scheduledAt: future1Iso,
          notes: `Pricing follow-up ${runId}`,
        },
      });
      assert.equal(createRes.status, 201);
      const fu1 = createRes.json.data?.followUp as {
        id: string;
        status: FollowUpStatus;
        customerId: string;
        employeeId: string;
      };
      createdFollowUpIds.push(fu1.id);
      assert.equal(fu1.status, FollowUpStatus.PENDING);
      assert.equal(fu1.customerId, customerId);
      assert.equal(fu1.employeeId, emp1Id);

      const createdSock = await createdEventWaiter;
      assert.equal(
        (createdSock.payload.followUp as { id: string }).id,
        fu1.id
      );

      const leadAfterCreate = await prisma.lead.findUniqueOrThrow({
        where: { id: emp1LeadId },
        select: { status: true },
      });
      assert.equal(leadAfterCreate.status, LeadStatus.FOLLOW_UP);

      // GET by ID succeeds for owning employee and Admin
      const getEmp1 = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${fu1.id}`,
        { token: emp1Token }
      );
      assert.equal(getEmp1.status, 200);
      assert.equal((getEmp1.json.data?.followUp as { id: string }).id, fu1.id);

      const getAdmin = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${fu1.id}`,
        { token: adminToken }
      );
      assert.equal(getAdmin.status, 200);

      // PATCH /api/v1/follow-ups/:id updates notes & reschedules scheduledAt + emits FOLLOW_UP_UPDATED
      const updatedScheduleIso = new Date(Date.now() + 4500_000).toISOString();
      const updatedEventWaiter = sockEmp1.waitForEvent(
        SOCKET_EVENTS.FOLLOW_UP_UPDATED,
        (payload) => payload.action === 'UPDATED'
      );
      const patchDetails = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${fu1.id}`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: {
            scheduledAt: updatedScheduleIso,
            notes: `Updated proposal review ${runId}`,
          },
        }
      );
      assert.equal(patchDetails.status, 200);
      assert.equal(
        (patchDetails.json.data?.followUp as { notes: string }).notes,
        `Updated proposal review ${runId}`
      );
      await updatedEventWaiter;

      // Overdue filters: create an overdue PENDING follow-up in DB alongside upcoming & completed records
      const overdueFu = await prisma.followUp.create({
        data: {
          leadId: emp1LeadId,
          customerId,
          employeeId: emp1Id,
          scheduledAt: new Date(Date.now() - 1200_000),
          status: FollowUpStatus.PENDING,
          notes: `Overdue follow-up ${runId}`,
        },
        select: { id: true },
      });
      createdFollowUpIds.push(overdueFu.id);

      const cancelFuRes = await requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadId,
          scheduledAt: new Date(Date.now() + 6000_000).toISOString(),
          notes: `Cancel candidate ${runId}`,
        },
      });
      assert.equal(cancelFuRes.status, 201);
      const cancelFuId = (cancelFuRes.json.data?.followUp as { id: string }).id;
      createdFollowUpIds.push(cancelFuId);

      // CANCELLED transition & terminal validation
      const cancelRes = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${cancelFuId}/status`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: { status: FollowUpStatus.CANCELLED, notes: 'Client postponed' },
        }
      );
      assert.equal(cancelRes.status, 200);
      assert.equal(
        (cancelRes.json.data?.followUp as { status: FollowUpStatus }).status,
        FollowUpStatus.CANCELLED
      );

      const invalidFromCancelled = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${cancelFuId}/status`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: { status: FollowUpStatus.COMPLETED },
        }
      );
      assert.equal(invalidFromCancelled.status, 400);
      assert.equal(
        invalidFromCancelled.json.error?.code,
        'INVALID_STATUS_TRANSITION'
      );

      // Test overdue=true, overdue=false, and omitted overdue
      const overdueOnly = await requestJson(
        baseUrl,
        `/api/v1/follow-ups?leadId=${emp1LeadId}&overdue=true`,
        { token: emp1Token }
      );
      assert.equal(overdueOnly.status, 200);
      const overdueIds = (
        overdueOnly.json.data as { followUps: Array<{ id: string }> }
      ).followUps.map((f) => f.id);
      assert.deepEqual(overdueIds, [overdueFu.id]);

      const nonOverdueOnly = await requestJson(
        baseUrl,
        `/api/v1/follow-ups?leadId=${emp1LeadId}&overdue=false`,
        { token: emp1Token }
      );
      assert.equal(nonOverdueOnly.status, 200);
      const nonOverdueIds = (
        nonOverdueOnly.json.data as { followUps: Array<{ id: string }> }
      ).followUps.map((f) => f.id);
      assert.ok(nonOverdueIds.includes(fu1.id));
      assert.ok(nonOverdueIds.includes(cancelFuId));
      assert.equal(nonOverdueIds.includes(overdueFu.id), false);

      const allFollowUps = await requestJson(
        baseUrl,
        `/api/v1/follow-ups?leadId=${emp1LeadId}`,
        { token: emp1Token }
      );
      assert.equal(allFollowUps.status, 200);
      assert.equal(
        (allFollowUps.json.data as { followUps: unknown[] }).followUps.length,
        3
      );

      // Status transitions on fu1: PENDING -> MISSED -> PENDING -> COMPLETED -> (reject COMPLETED -> PENDING)
      const missedRes = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${fu1.id}/status`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: { status: FollowUpStatus.MISSED, notes: 'Customer unavailable' },
        }
      );
      assert.equal(missedRes.status, 200);
      const leadAfterMissed = await prisma.lead.findUniqueOrThrow({
        where: { id: emp1LeadId },
        select: { status: true },
      });
      assert.equal(leadAfterMissed.status, LeadStatus.OVERDUE);

      const completeRes = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${fu1.id}/status`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: { status: FollowUpStatus.COMPLETED, notes: 'Closed call' },
        }
      );
      assert.equal(completeRes.status, 200);
      assert.ok(
        (completeRes.json.data?.followUp as { completedAt: string }).completedAt
      );

      const countBeforeInvalid = sockEmp1.events.length;
      const invalidReopen = await requestJson(
        baseUrl,
        `/api/v1/follow-ups/${fu1.id}/status`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: { status: FollowUpStatus.PENDING },
        }
      );
      assert.equal(invalidReopen.status, 400);
      assert.equal(
        invalidReopen.json.error?.code,
        'INVALID_STATUS_TRANSITION'
      );
      assert.equal(sockEmp1.events.length, countBeforeInvalid);
    } finally {
      await sockEmp1.close();
    }
  });

  it('revokes Employee A follow-up access and grants Employee B & Admin access when a lead is reassigned', async () => {
    // Employee 1 creates a follow-up on reassignLeadId (initially assigned to Employee 1)
    const createFuRes = await requestJson(baseUrl, '/api/v1/follow-ups', {
      method: 'POST',
      token: emp1Token,
      body: {
        leadId: reassignLeadId,
        scheduledAt: new Date(Date.now() + 7200_000).toISOString(),
        notes: `Reassignment handoff ${runId}`,
      },
    });
    assert.equal(createFuRes.status, 201);
    const fuId = (createFuRes.json.data?.followUp as { id: string }).id;
    createdFollowUpIds.push(fuId);

    // Admin reassigns reassignLeadId from Employee 1 to Employee 2
    const reassignRes = await requestJson(
      baseUrl,
      `/api/v1/leads/${reassignLeadId}/assign`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { employeeId: emp2Id, note: 'Handing over follow-up lead' },
      }
    );
    assert.equal(reassignRes.status, 200);

    // Employee 1 is now rejected on GET, PATCH details, PATCH status, and DELETE (403)
    assert.equal(
      (
        await requestJson(baseUrl, `/api/v1/follow-ups/${fuId}`, {
          token: emp1Token,
        })
      ).status,
      403
    );
    assert.equal(
      (
        await requestJson(baseUrl, `/api/v1/follow-ups/${fuId}`, {
          method: 'PATCH',
          token: emp1Token,
          body: { notes: 'Unauthorized edit after reassignment' },
        })
      ).status,
      403
    );
    assert.equal(
      (
        await requestJson(baseUrl, `/api/v1/follow-ups/${fuId}/status`, {
          method: 'PATCH',
          token: emp1Token,
          body: { status: FollowUpStatus.COMPLETED },
        })
      ).status,
      403
    );
    assert.equal(
      (
        await requestJson(baseUrl, `/api/v1/follow-ups/${fuId}`, {
          method: 'DELETE',
          token: emp1Token,
        })
      ).status,
      403
    );

    // Employee 1 listing no longer includes reassigned lead's follow-up
    const emp1ListAfterReassign = await requestJson(
      baseUrl,
      `/api/v1/follow-ups?leadId=${reassignLeadId}`,
      { token: emp1Token }
    );
    assert.equal(emp1ListAfterReassign.status, 200);
    assert.equal(
      (emp1ListAfterReassign.json.data as { followUps: unknown[] }).followUps
        .length,
      0
    );

    // Employee 2 (new lead owner) and Admin can access, update, change status, and delete
    const emp2List = await requestJson(
      baseUrl,
      `/api/v1/follow-ups?leadId=${reassignLeadId}`,
      { token: emp2Token }
    );
    assert.equal(emp2List.status, 200);
    assert.deepEqual(
      (emp2List.json.data as { followUps: Array<{ id: string }> }).followUps.map(
        (f) => f.id
      ),
      [fuId]
    );

    const emp2Get = await requestJson(baseUrl, `/api/v1/follow-ups/${fuId}`, {
      token: emp2Token,
    });
    assert.equal(emp2Get.status, 200);

    const emp2Patch = await requestJson(
      baseUrl,
      `/api/v1/follow-ups/${fuId}`,
      {
        method: 'PATCH',
        token: emp2Token,
        body: { notes: `Emp2 took over ${runId}` },
      }
    );
    assert.equal(emp2Patch.status, 200);

    const emp2Status = await requestJson(
      baseUrl,
      `/api/v1/follow-ups/${fuId}/status`,
      {
        method: 'PATCH',
        token: emp2Token,
        body: { status: FollowUpStatus.COMPLETED },
      }
    );
    assert.equal(emp2Status.status, 200);

    const adminDelete = await requestJson(
      baseUrl,
      `/api/v1/follow-ups/${fuId}`,
      { method: 'DELETE', token: adminToken }
    );
    assert.equal(adminDelete.status, 200);
  });

  it('enforces Admin task creation/updates/reassignment, employee ownership, overdue=true/false/priority/date filters, and status transitions', async () => {
    const sockEmp2 = await connectSocketIoClient(port, emp2Token);

    try {
      // Employee cannot create task (403)
      const empCreateTask = await requestJson(baseUrl, '/api/v1/tasks', {
        method: 'POST',
        token: emp1Token,
        body: {
          title: `Blocked Task ${runId}`,
          assignedToId: emp1Id,
        },
      });
      assert.equal(empCreateTask.status, 403);

      // Admin cannot assign task to inactive employee or Admin
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/tasks', {
            method: 'POST',
            token: adminToken,
            body: { title: 'Bad assignee', assignedToId: inactiveEmpId },
          })
        ).status,
        400
      );
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/tasks', {
            method: 'POST',
            token: adminToken,
            body: { title: 'Bad role', assignedToId: adminId },
          })
        ).status,
        400
      );

      // Invalid UUID & missing task ID checks
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/tasks/not-a-uuid', {
            token: emp1Token,
          })
        ).status,
        400
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${crypto.randomUUID()}`, {
            token: emp1Token,
          })
        ).status,
        404
      );

      // Admin creates 3 tasks for emp1 to test overdue=true/false, priority, and due date filters:
      // 1) Overdue HIGH task (past dueDate, PENDING)
      // 2) Upcoming URGENT task (future dueDate, PENDING)
      // 3) No dueDate LOW task (dueDate=null, PENDING)
      const pastDueIso = new Date(Date.now() - 3600_000).toISOString();
      const futureDueIso = new Date(Date.now() + 86400_000).toISOString();

      const [tOverdueRes, tUpcomingRes, tNoDueRes] = await Promise.all([
        requestJson(baseUrl, '/api/v1/tasks', {
          method: 'POST',
          token: adminToken,
          body: {
            title: `Overdue Task ${runId}`,
            priority: LeadPriority.HIGH,
            dueDate: pastDueIso,
            assignedToId: emp1Id,
            leadId: emp1LeadId,
          },
        }),
        requestJson(baseUrl, '/api/v1/tasks', {
          method: 'POST',
          token: adminToken,
          body: {
            title: `Upcoming Task ${runId}`,
            description: 'Prepare PDF proposal and quote',
            priority: LeadPriority.URGENT,
            dueDate: futureDueIso,
            assignedToId: emp1Id,
            leadId: emp1LeadId,
          },
        }),
        requestJson(baseUrl, '/api/v1/tasks', {
          method: 'POST',
          token: adminToken,
          body: {
            title: `Undated Task ${runId}`,
            priority: LeadPriority.LOW,
            dueDate: null,
            assignedToId: emp1Id,
          },
        }),
      ]);

      assert.equal(tOverdueRes.status, 201);
      assert.equal(tUpcomingRes.status, 201);
      assert.equal(tNoDueRes.status, 201);

      const overdueTaskId = (tOverdueRes.json.data?.task as { id: string }).id;
      const upcomingTaskId = (tUpcomingRes.json.data?.task as { id: string })
        .id;
      const noDueTaskId = (tNoDueRes.json.data?.task as { id: string }).id;
      createdTaskIds.push(overdueTaskId, upcomingTaskId, noDueTaskId);

      // GET /api/v1/tasks/:id succeeds for owner & Admin; 403 for Employee 2
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            token: emp1Token,
          })
        ).status,
        200
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            token: adminToken,
          })
        ).status,
        200
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            token: emp2Token,
          })
        ).status,
        403
      );

      // Employee 1 cannot filter tasks by Employee 2
      assert.equal(
        (
          await requestJson(
            baseUrl,
            `/api/v1/tasks?assignedToId=${emp2Id}`,
            { token: emp1Token }
          )
        ).status,
        403
      );

      // Overdue=true, overdue=false (must retain null dueDate & upcoming), omitted overdue, priority & due date filters
      const overdueTasksRes = await requestJson(
        baseUrl,
        `/api/v1/tasks?search=${encodeURIComponent(runId)}&overdue=true`,
        { token: emp1Token }
      );
      assert.equal(overdueTasksRes.status, 200);
      assert.deepEqual(
        (
          overdueTasksRes.json.data as { tasks: Array<{ id: string }> }
        ).tasks.map((t) => t.id),
        [overdueTaskId]
      );

      const nonOverdueTasksRes = await requestJson(
        baseUrl,
        `/api/v1/tasks?search=${encodeURIComponent(runId)}&overdue=false`,
        { token: emp1Token }
      );
      assert.equal(nonOverdueTasksRes.status, 200);
      const nonOverdueTaskIds = (
        nonOverdueTasksRes.json.data as { tasks: Array<{ id: string }> }
      ).tasks.map((t) => t.id);
      assert.ok(nonOverdueTaskIds.includes(upcomingTaskId));
      assert.ok(nonOverdueTaskIds.includes(noDueTaskId));
      assert.equal(nonOverdueTaskIds.includes(overdueTaskId), false);

      const priorityAndDateRes = await requestJson(
        baseUrl,
        `/api/v1/tasks?search=${encodeURIComponent(runId)}&priority=URGENT&dueFrom=${encodeURIComponent(new Date().toISOString())}`,
        { token: emp1Token }
      );
      assert.equal(priorityAndDateRes.status, 200);
      assert.deepEqual(
        (
          priorityAndDateRes.json.data as { tasks: Array<{ id: string }> }
        ).tasks.map((t) => t.id),
        [upcomingTaskId]
      );

      // Employee 1 cannot change task ownership or Admin-only fields
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            method: 'PATCH',
            token: emp1Token,
            body: { assignedToId: emp2Id },
          })
        ).status,
        403
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            method: 'PATCH',
            token: emp1Token,
            body: { title: 'Tampered Title' },
          })
        ).status,
        403
      );

      // Employee 1 transitions status PENDING -> IN_PROGRESS -> COMPLETED; COMPLETED -> PENDING fails
      assert.equal(
        (
          await requestJson(
            baseUrl,
            `/api/v1/tasks/${upcomingTaskId}/status`,
            {
              method: 'PATCH',
              token: emp1Token,
              body: { status: TaskStatus.IN_PROGRESS },
            }
          )
        ).status,
        200
      );
      const completedRes = await requestJson(
        baseUrl,
        `/api/v1/tasks/${upcomingTaskId}`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: {
            status: TaskStatus.COMPLETED,
            description: 'Sent proposal by email',
          },
        }
      );
      assert.equal(completedRes.status, 200);
      assert.ok(
        (completedRes.json.data?.task as { completedAt: string | null })
          .completedAt !== null
      );
      assert.equal(
        (
          await requestJson(
            baseUrl,
            `/api/v1/tasks/${upcomingTaskId}/status`,
            {
              method: 'PATCH',
              token: emp1Token,
              body: { status: TaskStatus.PENDING },
            }
          )
        ).status,
        400
      );

      // Admin updates & reassigns overdueTaskId -> emp2Id + emits Socket.IO task:assigned
      const emp2TaskSocketWaiter = sockEmp2.waitForEvent(
        SOCKET_EVENTS.TASK_ASSIGNED,
        (payload) =>
          (payload.task as { id?: string } | undefined)?.id === overdueTaskId
      );
      const adminReassignTask = await requestJson(
        baseUrl,
        `/api/v1/tasks/${overdueTaskId}`,
        {
          method: 'PATCH',
          token: adminToken,
          body: {
            title: `Reassigned Task ${runId}`,
            assignedToId: emp2Id,
            priority: LeadPriority.MEDIUM,
          },
        }
      );
      assert.equal(adminReassignTask.status, 200);
      assert.equal(
        (adminReassignTask.json.data?.task as { assignedToId: string })
          .assignedToId,
        emp2Id
      );
      await emp2TaskSocketWaiter;

      // Employee 1 can no longer view reassigned task; Employee 2 can
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${overdueTaskId}`, {
            token: emp1Token,
          })
        ).status,
        403
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${overdueTaskId}`, {
            token: emp2Token,
          })
        ).status,
        200
      );

      // Employee cannot delete tasks; Admin deletes cleanly
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            method: 'DELETE',
            token: emp1Token,
          })
        ).status,
        403
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/tasks/${upcomingTaskId}`, {
            method: 'DELETE',
            token: adminToken,
          })
        ).status,
        200
      );
    } finally {
      await sockEmp2.close();
    }
  });

  it('enforces review assignment consistency, inactive-employee history preservation, rating validation, notifications, summaries, and GET/PATCH/DELETE permissions', async () => {
    const sockEmp1 = await connectSocketIoClient(port, emp1Token);

    try {
      // Invalid UUID & nonexistent ID checks
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/reviews/not-a-uuid', {
            token: adminToken,
          })
        ).status,
        400
      );
      assert.equal(
        (
          await requestJson(
            baseUrl,
            `/api/v1/reviews/${crypto.randomUUID()}`,
            { token: adminToken }
          )
        ).status,
        404
      );

      // Employee cannot create reviews (403)
      assert.equal(
        (
          await requestJson(baseUrl, '/api/v1/reviews', {
            method: 'POST',
            token: emp1Token,
            body: {
              employeeId: emp1Id,
              rating: 5,
              comment: 'Self review',
            },
          })
        ).status,
        403
      );

      // ADMIN user cannot be reviewed (400 INVALID_REVIEW_TARGET)
      const adminTargetRes = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: adminId,
          rating: 5,
        },
      });
      assert.equal(adminTargetRes.status, 400);
      assert.equal(adminTargetRes.json.error?.code, 'INVALID_REVIEW_TARGET');

      // Employee 1 + Employee 2's lead without callLogId fails (400 REVIEW_RELATION_MISMATCH)
      const wrongLeadRes = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp1Id,
          leadId: emp2LeadId,
          rating: 4,
        },
      });
      assert.equal(wrongLeadRes.status, 400);
      assert.equal(wrongLeadRes.json.error?.code, 'REVIEW_RELATION_MISMATCH');

      // Mismatched leadId + customerId fails (400 LEAD_CUSTOMER_MISMATCH)
      const badCustLeadRes = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp1Id,
          leadId: emp1LeadId,
          customerId: otherCustomerId,
          rating: 4,
        },
      });
      assert.equal(badCustLeadRes.status, 400);
      assert.equal(badCustLeadRes.json.error?.code, 'LEAD_CUSTOMER_MISMATCH');

      // Mismatched callLogId fails (400 REVIEW_RELATION_MISMATCH)
      const mismatchCallRes = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp1Id,
          callLogId: emp2CallId,
          rating: 4,
        },
      });
      assert.equal(mismatchCallRes.status, 400);
      assert.equal(
        mismatchCallRes.json.error?.code,
        'REVIEW_RELATION_MISMATCH'
      );

      // Rating boundary validation (0, 6, float 4.5 rejected) and minRating > maxRating rejected
      for (const badRating of [0, 6, 4.5]) {
        const badRes = await requestJson(baseUrl, '/api/v1/reviews', {
          method: 'POST',
          token: adminToken,
          body: {
            employeeId: emp1Id,
            rating: badRating,
          },
        });
        assert.equal(badRes.status, 400);
      }
      assert.equal(
        (
          await requestJson(
            baseUrl,
            '/api/v1/reviews?minRating=5&maxRating=2',
            { token: adminToken }
          )
        ).status,
        400
      );

      // Valid employee + assigned lead (without callLogId) succeeds + creates notification & emits Socket.IO event
      const reviewSockWaiter = sockEmp1.waitForEvent(
        SOCKET_EVENTS.REVIEW_ADDED
      );
      const notifSockWaiter = sockEmp1.waitForEvent(
        SOCKET_EVENTS.NOTIFICATION_NEW,
        (payload) =>
          (payload.notification as { type?: string } | undefined)?.type ===
          NotificationType.REVIEW_ADDED
      );

      const r1Res = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp1Id,
          leadId: emp1LeadId,
          rating: 5,
          comment: `Excellent lead handling ${runId}`,
        },
      });
      assert.equal(r1Res.status, 201);
      const r1 = r1Res.json.data?.review as {
        id: string;
        customerId: string;
      };
      createdReviewIds.push(r1.id);
      assert.equal(r1.customerId, customerId);

      await Promise.all([reviewSockWaiter, notifSockWaiter]);

      const reviewNotif = await prisma.notification.findFirst({
        where: {
          recipientId: emp1Id,
          type: NotificationType.REVIEW_ADDED,
          entityId: r1.id,
        },
      });
      assert.ok(reviewNotif !== null);

      const r2Res = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp1Id,
          callLogId: emp1CallId,
          rating: 4,
          comment: `Strong discovery call ${runId}`,
        },
      });
      const r3Res = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp2Id,
          callLogId: emp2CallId,
          rating: 3,
          comment: `Needs pacing improvement ${runId}`,
        },
      });
      // Preserves historical review creation for inactive employee
      const rInactiveRes = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: inactiveEmpId,
          rating: 4,
          comment: `Historical review ${runId}`,
        },
      });

      assert.equal(r2Res.status, 201);
      assert.equal(r3Res.status, 201);
      assert.equal(rInactiveRes.status, 201);

      const r2Id = (r2Res.json.data?.review as { id: string }).id;
      const r3Id = (r3Res.json.data?.review as { id: string }).id;
      const rInactiveId = (rInactiveRes.json.data?.review as { id: string }).id;
      createdReviewIds.push(r2Id, r3Id, rInactiveId);

      // GET /api/v1/reviews/:id for owning employee, Admin, and peer rejection
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/reviews/${r1.id}`, {
            token: emp1Token,
          })
        ).status,
        200
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/reviews/${r1.id}`, {
            token: adminToken,
          })
        ).status,
        200
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/reviews/${r3Id}`, {
            token: emp1Token,
          })
        ).status,
        403
      );

      // Employee 1 sees only own reviews with accurate summary
      const emp1Reviews = await requestJson(baseUrl, '/api/v1/reviews', {
        token: emp1Token,
      });
      assert.equal(emp1Reviews.status, 200);
      const emp1RevData = emp1Reviews.json.data as {
        reviews: Array<{ id: string }>;
        summary: {
          totalReviews: number;
          averageRating: number;
          ratingBreakdown: Record<string, number>;
        };
      };
      assert.equal(emp1RevData.reviews.length, 2);
      assert.equal(emp1RevData.summary.totalReviews, 2);
      assert.equal(emp1RevData.summary.averageRating, 4.5);
      assert.equal(emp1RevData.summary.ratingBreakdown['5'], 1);
      assert.equal(emp1RevData.summary.ratingBreakdown['4'], 1);

      assert.equal(
        (
          await requestJson(
            baseUrl,
            `/api/v1/reviews?employeeId=${emp2Id}`,
            { token: emp1Token }
          )
        ).status,
        403
      );

      // Employee cannot update or delete reviews (403)
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/reviews/${r1.id}`, {
            method: 'PATCH',
            token: emp1Token,
            body: { rating: 1 },
          })
        ).status,
        403
      );
      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/reviews/${r1.id}`, {
            method: 'DELETE',
            token: emp1Token,
          })
        ).status,
        403
      );

      // Admin views filtered reviews + summary, updates r3, and deletes r2
      const adminList = await requestJson(
        baseUrl,
        `/api/v1/reviews?search=${encodeURIComponent(runId)}&minRating=4`,
        { token: adminToken }
      );
      assert.equal(adminList.status, 200);
      assert.equal(
        (adminList.json.data as { reviews: unknown[] }).reviews.length,
        3
      );

      const adminPatch = await requestJson(
        baseUrl,
        `/api/v1/reviews/${r3Id}`,
        {
          method: 'PATCH',
          token: adminToken,
          body: { rating: 4, comment: `Improved ${runId}` },
        }
      );
      assert.equal(adminPatch.status, 200);
      assert.equal(
        (adminPatch.json.data?.review as { rating: number }).rating,
        4
      );

      const adminDel = await requestJson(
        baseUrl,
        `/api/v1/reviews/${r2Id}`,
        { method: 'DELETE', token: adminToken }
      );
      assert.equal(adminDel.status, 200);

      assert.equal(
        (
          await requestJson(baseUrl, `/api/v1/reviews/${r2Id}`, {
            token: adminToken,
          })
        ).status,
        404
      );
    } finally {
      await sockEmp1.close();
    }
  });
});
