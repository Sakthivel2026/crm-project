import { LeadPriority, LeadStatus, NotificationType, UserRole } from '@prisma/client';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { createApp } from '../src/app';
import { prisma } from '../src/config/prisma';
import { closeSocketServer, initializeSocketServer, SOCKET_EVENTS } from '../src/sockets';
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

describe('Stage C Customers, Leads & Lead Assignment Integration', () => {
  const runId = crypto.randomUUID().slice(0, 8);
  const password = 'StageCPassword123!';
  const createdUserIds: string[] = [];
  const createdCustomerIds: string[] = [];
  const createdLeadIds: string[] = [];

  const adminEmail = `stagec.admin.${runId}@crm-test.local`;
  const emp1Email = `stagec.emp1.${runId}@crm-test.local`;
  const emp2Email = `stagec.emp2.${runId}@crm-test.local`;
  const inactiveEmail = `stagec.inactive.${runId}@crm-test.local`;

  let adminId = '';
  let emp1Id = '';
  let emp2Id = '';
  let inactiveEmpId = '';

  let adminToken = '';
  let emp1Token = '';
  let emp2Token = '';

  let server: http.Server;
  let port = 0;
  let baseUrl = '';

  let customer1Id = '';
  let emp1CustomerId = '';

  before(async () => {
    const passwordHash = await hashPassword(password);

    const admin = await prisma.user.create({
      data: {
        email: adminEmail,
        passwordHash,
        fullName: 'Stage C Admin',
        role: UserRole.ADMIN,
        isActive: true,
      },
      select: { id: true },
    });
    adminId = admin.id;
    createdUserIds.push(admin.id);

    const emp1 = await prisma.user.create({
      data: {
        email: emp1Email,
        passwordHash,
        fullName: `Employee One ${runId}`,
        phone: '+15552000001',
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
        fullName: `Employee Two ${runId}`,
        phone: '+15552000002',
        role: UserRole.EMPLOYEE,
        isActive: true,
      },
      select: { id: true },
    });
    emp2Id = emp2.id;
    createdUserIds.push(emp2.id);

    const inactiveEmp = await prisma.user.create({
      data: {
        email: inactiveEmail,
        passwordHash,
        fullName: `Inactive Employee ${runId}`,
        phone: '+15552000003',
        role: UserRole.EMPLOYEE,
        isActive: false,
      },
      select: { id: true },
    });
    inactiveEmpId = inactiveEmp.id;
    createdUserIds.push(inactiveEmp.id);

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
  });

  after(async () => {
    closeSocketServer();
    await new Promise<void>((resolve) => {
      server.close(() => resolve());
    });

    if (createdUserIds.length > 0) {
      await prisma.notification.deleteMany({
        where: { recipientId: { in: createdUserIds } },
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
      await prisma.user.deleteMany({
        where: { id: { in: createdUserIds } },
      });
    }

    await prisma.$disconnect();
  });

  it('supports Customer CRUD, pagination, search, interaction history, and employee access isolation', async () => {
    const unauth = await requestJson(baseUrl, '/api/v1/customers');
    assert.equal(unauth.status, 401);

    const createAdminCustomer = await requestJson(baseUrl, '/api/v1/customers', {
      method: 'POST',
      token: adminToken,
      body: {
        fullName: `Acme Client ${runId}`,
        companyName: 'Acme Corp',
        email: `acme.${runId}@crm-test.local`,
        phone: '+15553000001',
        alternatePhone: '+15553000099',
        address: '42 Market St',
        city: 'Austin',
        notes: 'Enterprise account',
      },
    });
    assert.equal(createAdminCustomer.status, 201);
    const createdCustomer = createAdminCustomer.json.data?.customer as {
      id: string;
      fullName: string;
      city: string;
    };
    customer1Id = createdCustomer.id;
    createdCustomerIds.push(customer1Id);
    assert.equal(createdCustomer.city, 'Austin');

    const createEmpCustomer = await requestJson(baseUrl, '/api/v1/customers', {
      method: 'POST',
      token: emp1Token,
      body: {
        fullName: `Emp1 Client ${runId}`,
        phone: '+15553000002',
        city: 'Dallas',
      },
    });
    assert.equal(createEmpCustomer.status, 201);
    const empCreated = createEmpCustomer.json.data?.customer as { id: string };
    emp1CustomerId = empCreated.id;
    createdCustomerIds.push(emp1CustomerId);

    // Search and pagination for Admin
    const adminList = await requestJson(
      baseUrl,
      `/api/v1/customers?page=1&limit=1&search=${encodeURIComponent(runId)}`,
      { token: adminToken }
    );
    assert.equal(adminList.status, 200);
    const adminListData = adminList.json.data as {
      customers: Array<{ id: string; notes?: string }>;
      pagination: { total: number; page: number; limit: number };
    };
    assert.equal(adminListData.customers.length, 1);
    assert.equal(adminListData.pagination.total, 2);
    assert.equal(adminListData.customers[0].notes, undefined);

    // Employee 2 cannot view or update unrelated customer1Id
    const emp2ForbiddenDetail = await requestJson(
      baseUrl,
      `/api/v1/customers/${customer1Id}`,
      { token: emp2Token }
    );
    assert.equal(emp2ForbiddenDetail.status, 403);

    const emp2ForbiddenUpdate = await requestJson(
      baseUrl,
      `/api/v1/customers/${customer1Id}`,
      {
        method: 'PATCH',
        token: emp2Token,
        body: { city: 'UnauthorizedCity' },
      }
    );
    assert.equal(emp2ForbiddenUpdate.status, 403);

    // Admin updates customer1Id
    const updatedCustomerRes = await requestJson(
      baseUrl,
      `/api/v1/customers/${customer1Id}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { city: 'Houston', notes: 'Updated notes' },
      }
    );
    assert.equal(updatedCustomerRes.status, 200);
    const updatedCustomer = updatedCustomerRes.json.data?.customer as {
      city: string;
      notes: string;
    };
    assert.equal(updatedCustomer.city, 'Houston');
    assert.equal(updatedCustomer.notes, 'Updated notes');

    // Invalid UUID and empty update validation
    const invalidUuid = await requestJson(
      baseUrl,
      '/api/v1/customers/not-a-uuid',
      { token: adminToken }
    );
    assert.equal(invalidUuid.status, 400);

    const emptyUpdate = await requestJson(
      baseUrl,
      `/api/v1/customers/${customer1Id}`,
      { method: 'PATCH', token: adminToken, body: {} }
    );
    assert.equal(emptyUpdate.status, 400);

    // Interaction history for admin
    const historyRes = await requestJson(
      baseUrl,
      `/api/v1/customers/${customer1Id}/history`,
      { token: adminToken }
    );
    assert.equal(historyRes.status, 200);
    const historyData = historyRes.json.data as {
      customer: { id: string };
      leads: unknown[];
      timeline: unknown[];
    };
    assert.equal(historyData.customer.id, customer1Id);
    assert.ok(Array.isArray(historyData.leads));
    assert.ok(Array.isArray(historyData.timeline));
  });

  it('enforces Admin-only lead creation, employee ownership isolation, field-level update rules, and LeadHistory', async () => {
    // Employee cannot create leads
    const empCreateLead = await requestJson(baseUrl, '/api/v1/leads', {
      method: 'POST',
      token: emp1Token,
      body: {
        fullName: `Blocked Lead ${runId}`,
        phone: '+15554000001',
      },
    });
    assert.equal(empCreateLead.status, 403);

    // Admin creating lead with nonexistent customer returns 404
    const missingCustomerLead = await requestJson(baseUrl, '/api/v1/leads', {
      method: 'POST',
      token: adminToken,
      body: {
        fullName: `Bad Customer Lead ${runId}`,
        phone: '+15554000002',
        customerId: crypto.randomUUID(),
      },
    });
    assert.equal(missingCustomerLead.status, 404);

    // Admin creates lead linked to customer1Id and initially assigned to emp1
    const createAssignedRes = await requestJson(baseUrl, '/api/v1/leads', {
      method: 'POST',
      token: adminToken,
      body: {
        fullName: `Lead Alpha ${runId}`,
        companyName: 'Alpha LLC',
        email: `lead.alpha.${runId}@crm-test.local`,
        phone: '+15554000010',
        source: 'Website',
        priority: LeadPriority.HIGH,
        customerId: customer1Id,
        assignedToId: emp1Id,
      },
    });
    assert.equal(createAssignedRes.status, 201);
    const leadAlpha = createAssignedRes.json.data?.lead as {
      id: string;
      status: LeadStatus;
      assignedToId: string;
    };
    createdLeadIds.push(leadAlpha.id);
    assert.equal(leadAlpha.status, LeadStatus.PENDING);
    assert.equal(leadAlpha.assignedToId, emp1Id);

    // Admin creates an unassigned lead
    const createUnassignedRes = await requestJson(baseUrl, '/api/v1/leads', {
      method: 'POST',
      token: adminToken,
      body: {
        fullName: `Lead Beta ${runId}`,
        phone: '+15554000020',
        priority: LeadPriority.LOW,
      },
    });
    assert.equal(createUnassignedRes.status, 201);
    const leadBeta = createUnassignedRes.json.data?.lead as {
      id: string;
      assignedToId: string | null;
    };
    createdLeadIds.push(leadBeta.id);
    assert.equal(leadBeta.assignedToId, null);

    // Employee 1 sees only their assigned lead
    const emp1List = await requestJson(
      baseUrl,
      `/api/v1/leads?search=${encodeURIComponent(runId)}`,
      { token: emp1Token }
    );
    assert.equal(emp1List.status, 200);
    const emp1Leads = (emp1List.json.data as { leads: Array<{ id: string }> })
      .leads;
    assert.deepEqual(
      emp1Leads.map((l) => l.id),
      [leadAlpha.id]
    );

    // Employee 1 cannot query unassigned leads or another employee's leads
    const emp1UnassignedFilter = await requestJson(
      baseUrl,
      '/api/v1/leads?unassigned=true',
      { token: emp1Token }
    );
    assert.equal(emp1UnassignedFilter.status, 403);

    const emp1OtherFilter = await requestJson(
      baseUrl,
      `/api/v1/leads?assignedToId=${emp2Id}`,
      { token: emp1Token }
    );
    assert.equal(emp1OtherFilter.status, 403);

    // Employee 2 cannot read or update leadAlpha
    const emp2Get = await requestJson(baseUrl, `/api/v1/leads/${leadAlpha.id}`, {
      token: emp2Token,
    });
    assert.equal(emp2Get.status, 403);

    const emp2Patch = await requestJson(
      baseUrl,
      `/api/v1/leads/${leadAlpha.id}`,
      {
        method: 'PATCH',
        token: emp2Token,
        body: { status: LeadStatus.CALLED },
      }
    );
    assert.equal(emp2Patch.status, 403);

    // Employee 1 cannot edit Admin-only lead fields (e.g. phone or fullName)
    const emp1RestrictedPatch = await requestJson(
      baseUrl,
      `/api/v1/leads/${leadAlpha.id}`,
      {
        method: 'PATCH',
        token: emp1Token,
        body: { fullName: 'Hacked Name' },
      }
    );
    assert.equal(emp1RestrictedPatch.status, 403);

    // Employee 1 updates status, priority, and notes on own lead
    const emp1ValidPatch = await requestJson(
      baseUrl,
      `/api/v1/leads/${leadAlpha.id}`,
      {
        method: 'PATCH',
        token: emp1Token,
        body: {
          status: LeadStatus.CALLED,
          priority: LeadPriority.URGENT,
          notes: 'Spoke with decision maker',
        },
      }
    );
    assert.equal(emp1ValidPatch.status, 200);
    const updatedByEmp1 = emp1ValidPatch.json.data?.lead as {
      status: LeadStatus;
      priority: LeadPriority;
      notes: string;
      lastContactedAt: string | null;
    };
    assert.equal(updatedByEmp1.status, LeadStatus.CALLED);
    assert.equal(updatedByEmp1.priority, LeadPriority.URGENT);
    assert.equal(updatedByEmp1.notes, 'Spoke with decision maker');
    assert.ok(updatedByEmp1.lastContactedAt !== null);

    // Admin updates all fields including source and phone
    const adminPatch = await requestJson(
      baseUrl,
      `/api/v1/leads/${leadAlpha.id}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: {
          source: 'Referral',
          phone: '+15554000011',
        },
      }
    );
    assert.equal(adminPatch.status, 200);
    const updatedByAdmin = adminPatch.json.data?.lead as {
      source: string;
      phone: string;
    };
    assert.equal(updatedByAdmin.source, 'Referral');
    assert.equal(updatedByAdmin.phone, '+15554000011');

    // Verify LeadHistory records all important changes
    const historyRes = await requestJson(
      baseUrl,
      `/api/v1/leads/${leadAlpha.id}/history`,
      { token: emp1Token }
    );
    assert.equal(historyRes.status, 200);
    const historyActions = (
      historyRes.json.data as { history: Array<{ action: string }> }
    ).history.map((h) => h.action);
    assert.ok(historyActions.includes('CREATED'));
    assert.ok(historyActions.includes('ASSIGNED'));
    assert.ok(historyActions.includes('STATUS_CHANGED'));
    assert.ok(historyActions.includes('PRIORITY_CHANGED'));
    assert.ok(historyActions.includes('LEAD_UPDATED'));

    // Employee 1 now has access to customer1Id interaction history through assigned lead
    const emp1CustomerHistory = await requestJson(
      baseUrl,
      `/api/v1/customers/${customer1Id}/history`,
      { token: emp1Token }
    );
    assert.equal(emp1CustomerHistory.status, 200);
    const emp1CustHistData = emp1CustomerHistory.json.data as {
      leads: Array<{ id: string }>;
      leadHistory: unknown[];
      timeline: unknown[];
    };
    assert.equal(emp1CustHistData.leads.length, 1);
    assert.equal(emp1CustHistData.leads[0].id, leadAlpha.id);
    assert.ok(emp1CustHistData.leadHistory.length >= 4);
    assert.ok(emp1CustHistData.timeline.length >= 4);
  });

  it('assigns, reassigns, and bulk-assigns leads with history, notifications, validation, and real-time Socket.IO events', async () => {
    const sockEmp1 = await connectSocketIoClient(port, emp1Token);
    const sockEmp2 = await connectSocketIoClient(port, emp2Token);

    try {
      // Create 2 fresh leads for assignment & bulk assignment tests
      const lead1Res = await requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Assign Lead 1 ${runId}`,
          phone: '+15555000001',
        },
      });
      const lead2Res = await requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Assign Lead 2 ${runId}`,
          phone: '+15555000002',
        },
      });
      const lead3Res = await requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Assign Lead 3 ${runId}`,
          phone: '+15555000003',
        },
      });
      assert.equal(lead1Res.status, 201);
      assert.equal(lead2Res.status, 201);
      assert.equal(lead3Res.status, 201);

      const lead1Id = (lead1Res.json.data?.lead as { id: string }).id;
      const lead2Id = (lead2Res.json.data?.lead as { id: string }).id;
      const lead3Id = (lead3Res.json.data?.lead as { id: string }).id;
      createdLeadIds.push(lead1Id, lead2Id, lead3Id);

      // Cannot assign to ADMIN role
      const assignToAdmin = await requestJson(
        baseUrl,
        `/api/v1/leads/${lead1Id}/assign`,
        {
          method: 'PATCH',
          token: adminToken,
          body: { employeeId: adminId },
        }
      );
      assert.equal(assignToAdmin.status, 400);
      assert.equal(assignToAdmin.json.error?.code, 'INVALID_ASSIGNEE_ROLE');

      // Cannot assign to inactive employee
      const assignToInactive = await requestJson(
        baseUrl,
        `/api/v1/leads/${lead1Id}/assign`,
        {
          method: 'PATCH',
          token: adminToken,
          body: { employeeId: inactiveEmpId },
        }
      );
      assert.equal(assignToInactive.status, 400);
      assert.equal(assignToInactive.json.error?.code, 'EMPLOYEE_INACTIVE');

      // Employee cannot assign leads
      const empAssignForbidden = await requestJson(
        baseUrl,
        `/api/v1/leads/${lead1Id}/assign`,
        {
          method: 'PATCH',
          token: emp1Token,
          body: { employeeId: emp2Id },
        }
      );
      assert.equal(empAssignForbidden.status, 403);

      // Admin assigns lead1Id -> emp1Id (verify notification + Socket.IO event)
      const emp1AssignedWaiter = sockEmp1.waitForEvent(
        SOCKET_EVENTS.LEAD_ASSIGNED,
        (payload) => (payload.lead as { id?: string } | undefined)?.id === lead1Id
      );
      const emp1NotifWaiter = sockEmp1.waitForEvent(
        SOCKET_EVENTS.NOTIFICATION_NEW,
        (payload) =>
          (payload.notification as { entityId?: string } | undefined)
            ?.entityId === lead1Id
      );

      const assignRes = await requestJson(
        baseUrl,
        `/api/v1/leads/${lead1Id}/assign`,
        {
          method: 'PATCH',
          token: adminToken,
          body: { employeeId: emp1Id, note: 'Initial territory assignment' },
        }
      );
      assert.equal(assignRes.status, 200);
      const assignData = assignRes.json.data as {
        isReassignment: boolean;
        previousAssigneeId: string | null;
        notification: { id: string; recipientId: string; type: NotificationType };
      };
      assert.equal(assignData.isReassignment, false);
      assert.equal(assignData.previousAssigneeId, null);
      assert.equal(assignData.notification.recipientId, emp1Id);
      assert.equal(assignData.notification.type, NotificationType.LEAD_ASSIGNED);

      const [sockAssignedEvent, sockNotifEvent] = await Promise.all([
        emp1AssignedWaiter,
        emp1NotifWaiter,
      ]);
      assert.equal(sockAssignedEvent.payload.isReassignment, false);
      assert.equal(
        (sockNotifEvent.payload.notification as { entityId: string }).entityId,
        lead1Id
      );

      // Reassign lead1Id -> emp2Id (verify reassignment history + emp2 Socket.IO event)
      const emp2ReassignedWaiter = sockEmp2.waitForEvent(
        SOCKET_EVENTS.LEAD_ASSIGNED,
        (payload) => (payload.lead as { id?: string } | undefined)?.id === lead1Id
      );

      const reassignRes = await requestJson(
        baseUrl,
        `/api/v1/leads/${lead1Id}/assign`,
        {
          method: 'PATCH',
          token: adminToken,
          body: { employeeId: emp2Id, note: 'Load balancing reassignment' },
        }
      );
      assert.equal(reassignRes.status, 200);
      const reassignData = reassignRes.json.data as {
        isReassignment: boolean;
        previousAssigneeId: string;
        lead: { assignedToId: string };
      };
      assert.equal(reassignData.isReassignment, true);
      assert.equal(reassignData.previousAssigneeId, emp1Id);
      assert.equal(reassignData.lead.assignedToId, emp2Id);

      const emp2SockEvent = await emp2ReassignedWaiter;
      assert.equal(emp2SockEvent.payload.isReassignment, true);
      assert.equal(emp2SockEvent.payload.previousAssigneeId, emp1Id);

      // Reassigning to same assignee fails with 400
      const sameAssigneeRes = await requestJson(
        baseUrl,
        `/api/v1/leads/${lead1Id}/assign`,
        {
          method: 'PATCH',
          token: adminToken,
          body: { employeeId: emp2Id },
        }
      );
      assert.equal(sameAssigneeRes.status, 400);
      assert.equal(sameAssigneeRes.json.error?.code, 'LEAD_ALREADY_ASSIGNED');

      // Bulk assign failure if any leadId does not exist (atomic rollback)
      const bulkMissingRes = await requestJson(
        baseUrl,
        '/api/v1/leads/bulk-assign',
        {
          method: 'POST',
          token: adminToken,
          body: {
            leadIds: [lead2Id, crypto.randomUUID()],
            employeeId: emp2Id,
          },
        }
      );
      assert.equal(bulkMissingRes.status, 404);

      const lead2StillUnassigned = await prisma.lead.findUniqueOrThrow({
        where: { id: lead2Id },
        select: { assignedToId: true },
      });
      assert.equal(lead2StillUnassigned.assignedToId, null);

      // Bulk assign [lead1Id (already emp2), lead2Id, lead3Id] -> emp2Id
      const emp2BulkWaiter = sockEmp2.waitForEvent(
        SOCKET_EVENTS.LEADS_ASSIGNED,
        (payload) => payload.assignedCount === 2
      );

      const bulkRes = await requestJson(
        baseUrl,
        '/api/v1/leads/bulk-assign',
        {
          method: 'POST',
          token: adminToken,
          body: {
            leadIds: [lead1Id, lead2Id, lead3Id],
            employeeId: emp2Id,
            note: 'Batch assignment',
          },
        }
      );
      assert.equal(bulkRes.status, 200);
      const bulkData = bulkRes.json.data as {
        assignedCount: number;
        skippedCount: number;
        employeeId: string;
        leads: Array<{ id: string }>;
        notifications: Array<{ id: string; entityId: string }>;
      };
      assert.equal(bulkData.assignedCount, 2);
      assert.equal(bulkData.skippedCount, 1);
      assert.equal(bulkData.employeeId, emp2Id);
      assert.equal(bulkData.leads.length, 2);
      assert.equal(bulkData.notifications.length, 2);

      const bulkSockEvent = await emp2BulkWaiter;
      assert.equal(bulkSockEvent.payload.employeeId, emp2Id);

      // Confirm emp1 socket did NOT receive emp2's bulk event
      const leakedToEmp1 = sockEmp1.events.some(
        (ev) => ev.event === SOCKET_EVENTS.LEADS_ASSIGNED
      );
      assert.equal(leakedToEmp1, false);

      // Confirm assignment history & notifications in PostgreSQL
      const lead1History = await prisma.leadHistory.findMany({
        where: { leadId: lead1Id },
        orderBy: { createdAt: 'asc' },
      });
      assert.deepEqual(
        lead1History.map((h) => h.action),
        ['CREATED', 'ASSIGNED', 'REASSIGNED']
      );
      assert.equal(lead1History[2].previousAssigneeId, emp1Id);
      assert.equal(lead1History[2].newAssigneeId, emp2Id);

      const emp2Notifications = await prisma.notification.findMany({
        where: {
          recipientId: emp2Id,
          type: NotificationType.LEAD_ASSIGNED,
        },
      });
      assert.equal(emp2Notifications.length, 3);
    } finally {
      await Promise.all([sockEmp1.close(), sockEmp2.close()]);
    }
  });
});
