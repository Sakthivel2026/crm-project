import {
  CallOutcome,
  FollowUpStatus,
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

describe('Stage F & G Notifications & Employee Dashboard Integration', () => {
  const runId = crypto.randomUUID().slice(0, 8);
  const password = 'StageFGPassword123!';

  const createdUserIds: string[] = [];
  const createdLeadIds: string[] = [];
  const createdCallIds: string[] = [];
  const createdFollowUpIds: string[] = [];
  const createdTaskIds: string[] = [];
  const createdReviewIds: string[] = [];

  const adminEmail = `stagefg.admin.${runId}@crm-test.local`;
  const emp1Email = `stagefg.emp1.${runId}@crm-test.local`;
  const emp2Email = `stagefg.emp2.${runId}@crm-test.local`;
  const empEmptyEmail = `stagefg.empty.${runId}@crm-test.local`;

  let emp1Id = '';
  let emp2Id = '';
  let empEmptyId = '';

  let adminToken = '';
  let emp1Token = '';
  let emp2Token = '';
  let empEmptyToken = '';

  let server: http.Server;
  let port = 0;
  let baseUrl = '';

  before(async () => {
    const passwordHash = await hashPassword(password);

    const [admin, emp1, emp2, empEmpty] = await Promise.all([
      prisma.user.create({
        data: {
          email: adminEmail,
          passwordHash,
          fullName: 'Stage FG Admin',
          role: UserRole.ADMIN,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: emp1Email,
          passwordHash,
          fullName: `Stage FG Emp1 ${runId}`,
          phone: '+15558000001',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: emp2Email,
          passwordHash,
          fullName: `Stage FG Emp2 ${runId}`,
          phone: '+15558000002',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: empEmptyEmail,
          passwordHash,
          fullName: `Stage FG Empty Emp ${runId}`,
          phone: '+15558000003',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
    ]);

    emp1Id = emp1.id;
    emp2Id = emp2.id;
    empEmptyId = empEmpty.id;
    createdUserIds.push(admin.id, emp1Id, emp2Id, empEmptyId);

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

    const [adminLogin, emp1Login, emp2Login, empEmptyLogin] = await Promise.all([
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
      requestJson(baseUrl, '/api/v1/auth/login', {
        method: 'POST',
        body: { email: empEmptyEmail, password },
      }),
    ]);

    assert.equal(adminLogin.status, 200);
    assert.equal(emp1Login.status, 200);
    assert.equal(emp2Login.status, 200);
    assert.equal(empEmptyLogin.status, 200);

    adminToken = (
      adminLogin.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;
    emp1Token = (
      emp1Login.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;
    emp2Token = (
      emp2Login.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;
    empEmptyToken = (
      empEmptyLogin.json.data as { tokens: { accessToken: string } }
    ).tokens.accessToken;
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

  it('supports authenticated notification listing, pagination, filtering, unread count, mark read/read-all, isolation, and real-time delivery', async () => {
    // 1. Unauthenticated access rejected
    assert.equal(
      (await requestJson(baseUrl, '/api/v1/notifications')).status,
      401
    );
    assert.equal(
      (await requestJson(baseUrl, '/api/v1/notifications/unread-count')).status,
      401
    );
    assert.equal(
      (
        await requestJson(
          baseUrl,
          `/api/v1/notifications/${crypto.randomUUID()}/read`,
          { method: 'PATCH' }
        )
      ).status,
      401
    );
    assert.equal(
      (
        await requestJson(baseUrl, '/api/v1/notifications/read-all', {
          method: 'PATCH',
        })
      ).status,
      401
    );

    // 2. Empty notifications state for empEmpty
    const emptyListRes = await requestJson(baseUrl, '/api/v1/notifications', {
      token: empEmptyToken,
    });
    assert.equal(emptyListRes.status, 200);
    const emptyListData = emptyListRes.json.data as {
      notifications: unknown[];
      pagination: { total: number; totalPages: number };
    };
    assert.deepEqual(emptyListData.notifications, []);
    assert.equal(emptyListData.pagination.total, 0);
    assert.equal(emptyListData.pagination.totalPages, 0);

    const emptyCountRes = await requestJson(
      baseUrl,
      '/api/v1/notifications/unread-count',
      { token: empEmptyToken }
    );
    assert.equal(emptyCountRes.status, 200);
    assert.equal(
      (emptyCountRes.json.data as { unreadCount: number }).unreadCount,
      0
    );

    // 3. Invalid pagination / UUID / query validation
    assert.equal(
      (
        await requestJson(baseUrl, '/api/v1/notifications?page=0', {
          token: emp1Token,
        })
      ).status,
      400
    );
    assert.equal(
      (
        await requestJson(baseUrl, '/api/v1/notifications?isRead=invalid', {
          token: emp1Token,
        })
      ).status,
      400
    );
    assert.equal(
      (
        await requestJson(baseUrl, '/api/v1/notifications/not-a-uuid/read', {
          method: 'PATCH',
          token: emp1Token,
        })
      ).status,
      400
    );

    // 4. Create real notifications for emp1 & emp2 via Lead, Task, and Review + verify user-room Socket.IO delivery
    const sockEmp1 = await connectSocketIoClient(port, emp1Token);
    const sockEmp2 = await connectSocketIoClient(port, emp2Token);

    try {
      const emp1NotifWaiter1 = sockEmp1.waitForEvent(
        SOCKET_EVENTS.NOTIFICATION_NEW
      );
      const lead1Res = await requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Notif Lead 1 ${runId}`,
          phone: '+15558100001',
          assignedToId: emp1Id,
        },
      });
      assert.equal(lead1Res.status, 201);
      const lead1Id = (lead1Res.json.data?.lead as { id: string }).id;
      createdLeadIds.push(lead1Id);
      await emp1NotifWaiter1;

      const task1Res = await requestJson(baseUrl, '/api/v1/tasks', {
        method: 'POST',
        token: adminToken,
        body: {
          title: `Notif Task ${runId}`,
          assignedToId: emp1Id,
          leadId: lead1Id,
        },
      });
      assert.equal(task1Res.status, 201);
      createdTaskIds.push((task1Res.json.data?.task as { id: string }).id);

      const review1Res = await requestJson(baseUrl, '/api/v1/reviews', {
        method: 'POST',
        token: adminToken,
        body: {
          employeeId: emp1Id,
          leadId: lead1Id,
          rating: 5,
          comment: `Great call ${runId}`,
        },
      });
      assert.equal(review1Res.status, 201);
      createdReviewIds.push(
        (review1Res.json.data?.review as { id: string }).id
      );

      // Lead & notification for emp2
      const emp2NotifWaiter = sockEmp2.waitForEvent(
        SOCKET_EVENTS.NOTIFICATION_NEW
      );
      const lead2Res = await requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Notif Lead 2 ${runId}`,
          phone: '+15558100002',
          assignedToId: emp2Id,
        },
      });
      assert.equal(lead2Res.status, 201);
      createdLeadIds.push((lead2Res.json.data?.lead as { id: string }).id);
      await emp2NotifWaiter;

      // Ensure emp2 did NOT receive emp1's private notifications over Socket.IO
      const emp2ReceivedEmp1Notif = sockEmp2.events.some(
        (ev) =>
          ev.event === SOCKET_EVENTS.NOTIFICATION_NEW &&
          (ev.payload.notification as { recipientId?: string } | undefined)
            ?.recipientId === emp1Id
      );
      assert.equal(emp2ReceivedEmp1Notif, false);
    } finally {
      await Promise.all([sockEmp1.close(), sockEmp2.close()]);
    }

    // 5. Verify emp1 listing, newest-first order, pagination, and unread count
    const emp1ListPage1 = await requestJson(
      baseUrl,
      '/api/v1/notifications?page=1&limit=2',
      { token: emp1Token }
    );
    assert.equal(emp1ListPage1.status, 200);
    const page1Data = emp1ListPage1.json.data as {
      notifications: Array<{
        id: string;
        recipientId: string;
        type: string;
        isRead: boolean;
        createdAt: string;
      }>;
      pagination: { total: number; totalPages: number; hasNextPage: boolean };
    };
    assert.equal(page1Data.notifications.length, 2);
    assert.equal(page1Data.pagination.total, 3);
    assert.equal(page1Data.pagination.totalPages, 2);
    assert.equal(page1Data.pagination.hasNextPage, true);
    assert.ok(
      page1Data.notifications.every((n) => n.recipientId === emp1Id && !n.isRead)
    );
    assert.ok(
      new Date(page1Data.notifications[0].createdAt).getTime() >=
        new Date(page1Data.notifications[1].createdAt).getTime()
    );

    const emp1UnreadRes = await requestJson(
      baseUrl,
      '/api/v1/notifications/unread-count',
      { token: emp1Token }
    );
    assert.equal(emp1UnreadRes.status, 200);
    assert.equal(
      (emp1UnreadRes.json.data as { unreadCount: number }).unreadCount,
      3
    );

    // 6. Employee isolation: emp2 cannot query emp1's recipientId or mark emp1's notification as read
    assert.equal(
      (
        await requestJson(
          baseUrl,
          `/api/v1/notifications?recipientId=${emp1Id}`,
          { token: emp2Token }
        )
      ).status,
      403
    );
    assert.equal(
      (
        await requestJson(
          baseUrl,
          `/api/v1/notifications/unread-count?recipientId=${emp1Id}`,
          { token: emp2Token }
        )
      ).status,
      403
    );

    const targetNotifId = page1Data.notifications[0].id;
    const emp2ReadAttempt = await requestJson(
      baseUrl,
      `/api/v1/notifications/${targetNotifId}/read`,
      { method: 'PATCH', token: emp2Token }
    );
    assert.equal(emp2ReadAttempt.status, 404);

    // Nonexistent UUID -> 404
    assert.equal(
      (
        await requestJson(
          baseUrl,
          `/api/v1/notifications/${crypto.randomUUID()}/read`,
          { method: 'PATCH', token: emp1Token }
        )
      ).status,
      404
    );

    // 7. Mark individual notification as read + safe idempotent re-read
    const markOneRes = await requestJson(
      baseUrl,
      `/api/v1/notifications/${targetNotifId}/read`,
      { method: 'PATCH', token: emp1Token }
    );
    assert.equal(markOneRes.status, 200);
    const markedNotif = markOneRes.json.data?.notification as {
      id: string;
      isRead: boolean;
      readAt: string | null;
    };
    assert.equal(markedNotif.id, targetNotifId);
    assert.equal(markedNotif.isRead, true);
    assert.ok(markedNotif.readAt !== null);

    const reMarkRes = await requestJson(
      baseUrl,
      `/api/v1/notifications/${targetNotifId}/read`,
      { method: 'PATCH', token: emp1Token }
    );
    assert.equal(reMarkRes.status, 200);
    assert.equal(
      (reMarkRes.json.data?.notification as { readAt: string }).readAt,
      markedNotif.readAt
    );

    // Filter read vs unread
    const readOnlyRes = await requestJson(
      baseUrl,
      '/api/v1/notifications?isRead=true',
      { token: emp1Token }
    );
    assert.equal(readOnlyRes.status, 200);
    assert.equal(
      (readOnlyRes.json.data as { notifications: unknown[] }).notifications
        .length,
      1
    );

    const unreadOnlyRes = await requestJson(
      baseUrl,
      '/api/v1/notifications?isRead=false',
      { token: emp1Token }
    );
    assert.equal(unreadOnlyRes.status, 200);
    assert.equal(
      (unreadOnlyRes.json.data as { notifications: unknown[] }).notifications
        .length,
      2
    );

    // Admin authorization: Admin can inspect emp1's notifications & unread count
    const adminInspectRes = await requestJson(
      baseUrl,
      `/api/v1/notifications?recipientId=${emp1Id}`,
      { token: adminToken }
    );
    assert.equal(adminInspectRes.status, 200);
    assert.equal(
      (adminInspectRes.json.data as { pagination: { total: number } }).pagination
        .total,
      3
    );
    const adminUnreadEmp1 = await requestJson(
      baseUrl,
      `/api/v1/notifications/unread-count?recipientId=${emp1Id}`,
      { token: adminToken }
    );
    assert.equal(adminUnreadEmp1.status, 200);
    assert.equal(
      (adminUnreadEmp1.json.data as { unreadCount: number }).unreadCount,
      2
    );

    // 8. Mark all notifications as read for emp1 -> updates remaining 2 and preserves emp2's unread count
    const markAllRes = await requestJson(
      baseUrl,
      '/api/v1/notifications/read-all',
      { method: 'PATCH', token: emp1Token }
    );
    assert.equal(markAllRes.status, 200);
    assert.equal(
      (markAllRes.json.data as { updatedCount: number }).updatedCount,
      2
    );

    const emp1FinalUnread = await requestJson(
      baseUrl,
      '/api/v1/notifications/unread-count',
      { token: emp1Token }
    );
    assert.equal(
      (emp1FinalUnread.json.data as { unreadCount: number }).unreadCount,
      0
    );

    const emp2UnreadAfter = await requestJson(
      baseUrl,
      '/api/v1/notifications/unread-count',
      { token: emp2Token }
    );
    assert.equal(
      (emp2UnreadAfter.json.data as { unreadCount: number }).unreadCount,
      1
    );
  });

  it('returns accurate PostgreSQL-backed dashboard statistics scoped per employee, handles empty state, and enforces authorization', async () => {
    // 1. Unauthenticated rejected
    assert.equal(
      (await requestJson(baseUrl, '/api/v1/dashboard')).status,
      401
    );

    // 2. Empty employee stats (all zeros)
    const emptyDashRes = await requestJson(baseUrl, '/api/v1/dashboard', {
      token: empEmptyToken,
    });
    assert.equal(emptyDashRes.status, 200);
    assert.deepEqual(emptyDashRes.json.data?.statistics, {
      myLeadsCount: 0,
      callsMadeCount: 0,
      pendingFollowUpsCount: 0,
      completedTasksCount: 0,
      unreadNotificationsCount: 0,
    });

    // 3. Employee cannot view another employee's dashboard; invalid UUID -> 400
    assert.equal(
      (
        await requestJson(
          baseUrl,
          `/api/v1/dashboard?employeeId=${emp2Id}`,
          { token: emp1Token }
        )
      ).status,
      403
    );
    assert.equal(
      (
        await requestJson(baseUrl, '/api/v1/dashboard?employeeId=bad-uuid', {
          token: adminToken,
        })
      ).status,
      400
    );
    assert.equal(
      (
        await requestJson(
          baseUrl,
          `/api/v1/dashboard?employeeId=${crypto.randomUUID()}`,
          { token: adminToken }
        )
      ).status,
      404
    );

    // 4. Create isolated domain records for emp1 (and separate ones for emp2 + unassigned lead)
    // Mark emp2's previous notifications read so counts are exact
    await requestJson(baseUrl, '/api/v1/notifications/read-all', {
      method: 'PATCH',
      token: emp2Token,
    });

    const [emp1LeadA, emp1LeadB, emp2LeadA, unassignedLead] = await Promise.all([
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Dash Emp1 Lead A ${runId}`,
          phone: '+15558200001',
          assignedToId: emp1Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Dash Emp1 Lead B ${runId}`,
          phone: '+15558200002',
          assignedToId: emp1Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Dash Emp2 Lead ${runId}`,
          phone: '+15558200003',
          assignedToId: emp2Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Dash Unassigned ${runId}`,
          phone: '+15558200004',
        },
      }),
    ]);

    const emp1LeadAId = (emp1LeadA.json.data?.lead as { id: string }).id;
    const emp1LeadBId = (emp1LeadB.json.data?.lead as { id: string }).id;
    const emp2LeadAId = (emp2LeadA.json.data?.lead as { id: string }).id;
    const unassignedLeadId = (unassignedLead.json.data?.lead as { id: string })
      .id;
    createdLeadIds.push(emp1LeadAId, emp1LeadBId, emp2LeadAId, unassignedLeadId);

    // Calls: 2 by emp1, 1 by emp2
    const [c1, c2, c3] = await Promise.all([
      requestJson(baseUrl, '/api/v1/calls', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadAId,
          outcome: CallOutcome.CONNECTED,
          durationSeconds: 45,
        },
      }),
      requestJson(baseUrl, '/api/v1/calls', {
        method: 'POST',
        token: emp1Token,
        body: {
          leadId: emp1LeadBId,
          outcome: CallOutcome.NO_ANSWER,
          durationSeconds: 10,
        },
      }),
      requestJson(baseUrl, '/api/v1/calls', {
        method: 'POST',
        token: emp2Token,
        body: {
          leadId: emp2LeadAId,
          outcome: CallOutcome.CONNECTED,
          durationSeconds: 30,
        },
      }),
    ]);
    createdCallIds.push(
      (c1.json.data?.call as { id: string }).id,
      (c2.json.data?.call as { id: string }).id,
      (c3.json.data?.call as { id: string }).id
    );

    // Follow-ups: 2 PENDING + 1 COMPLETED on emp1's leads; 1 PENDING on emp2's lead
    const futureIso = new Date(Date.now() + 7200_000).toISOString();
    const [f1, f2, f3, f4] = await Promise.all([
      requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: { leadId: emp1LeadAId, scheduledAt: futureIso },
      }),
      requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: { leadId: emp1LeadBId, scheduledAt: futureIso },
      }),
      requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp1Token,
        body: { leadId: emp1LeadAId, scheduledAt: futureIso },
      }),
      requestJson(baseUrl, '/api/v1/follow-ups', {
        method: 'POST',
        token: emp2Token,
        body: { leadId: emp2LeadAId, scheduledAt: futureIso },
      }),
    ]);
    const f1Id = (f1.json.data?.followUp as { id: string }).id;
    const f2Id = (f2.json.data?.followUp as { id: string }).id;
    const f3Id = (f3.json.data?.followUp as { id: string }).id;
    const f4Id = (f4.json.data?.followUp as { id: string }).id;
    createdFollowUpIds.push(f1Id, f2Id, f3Id, f4Id);

    // Complete f3 so only 2 follow-ups remain PENDING for emp1
    await requestJson(baseUrl, `/api/v1/follow-ups/${f3Id}/status`, {
      method: 'PATCH',
      token: emp1Token,
      body: { status: FollowUpStatus.COMPLETED },
    });

    // Tasks: 1 COMPLETED + 1 PENDING for emp1; 1 PENDING for emp2
    const [t1, t2, t3] = await Promise.all([
      requestJson(baseUrl, '/api/v1/tasks', {
        method: 'POST',
        token: adminToken,
        body: {
          title: `Dash Completed Task ${runId}`,
          assignedToId: emp1Id,
          status: TaskStatus.COMPLETED,
        },
      }),
      requestJson(baseUrl, '/api/v1/tasks', {
        method: 'POST',
        token: adminToken,
        body: {
          title: `Dash Pending Task ${runId}`,
          assignedToId: emp1Id,
          status: TaskStatus.PENDING,
        },
      }),
      requestJson(baseUrl, '/api/v1/tasks', {
        method: 'POST',
        token: adminToken,
        body: {
          title: `Dash Emp2 Task ${runId}`,
          assignedToId: emp2Id,
          status: TaskStatus.COMPLETED,
        },
      }),
    ]);
    createdTaskIds.push(
      (t1.json.data?.task as { id: string }).id,
      (t2.json.data?.task as { id: string }).id,
      (t3.json.data?.task as { id: string }).id
    );

    // Verify exact emp1 dashboard statistics:
    // - myLeadsCount: 1 (from test 1) + 2 (emp1LeadA, emp1LeadB) = 3
    // - callsMadeCount: 2
    // - pendingFollowUpsCount: 2 (f1, f2; f3 is COMPLETED)
    // - completedTasksCount: 1 (t1; t2 is PENDING)
    // - unreadNotificationsCount: 2 leads + 2 tasks = 4 (test 1 notifications were all marked read)
    const emp1Dash = await requestJson(baseUrl, '/api/v1/dashboard', {
      token: emp1Token,
    });
    assert.equal(emp1Dash.status, 200);
    assert.deepEqual(emp1Dash.json.data?.statistics, {
      myLeadsCount: 3,
      callsMadeCount: 2,
      pendingFollowUpsCount: 2,
      completedTasksCount: 1,
      unreadNotificationsCount: 4,
    });

    // Verify emp2 dashboard isolation:
    // - myLeadsCount: 1 (test 1) + 1 (emp2LeadA) = 2
    // - callsMadeCount: 1
    // - pendingFollowUpsCount: 1 (f4)
    // - completedTasksCount: 1 (t3)
    // - unreadNotificationsCount: 1 lead + 1 task = 2
    const emp2Dash = await requestJson(baseUrl, '/api/v1/dashboard', {
      token: emp2Token,
    });
    assert.equal(emp2Dash.status, 200);
    assert.deepEqual(emp2Dash.json.data?.statistics, {
      myLeadsCount: 2,
      callsMadeCount: 1,
      pendingFollowUpsCount: 1,
      completedTasksCount: 1,
      unreadNotificationsCount: 2,
    });

    // Admin calling /dashboard without employeeId gets Admin's own scoped counts (0s, NOT global counts)
    const adminOwnDash = await requestJson(baseUrl, '/api/v1/dashboard', {
      token: adminToken,
    });
    assert.equal(adminOwnDash.status, 200);
    assert.deepEqual(adminOwnDash.json.data?.statistics, {
      myLeadsCount: 0,
      callsMadeCount: 0,
      pendingFollowUpsCount: 0,
      completedTasksCount: 0,
      unreadNotificationsCount: 0,
    });

    // Admin calling /dashboard?employeeId=emp1Id returns emp1's exact counts
    const adminForEmp1Dash = await requestJson(
      baseUrl,
      `/api/v1/dashboard?employeeId=${emp1Id}`,
      { token: adminToken }
    );
    assert.equal(adminForEmp1Dash.status, 200);
    assert.deepEqual(
      adminForEmp1Dash.json.data?.statistics,
      emp1Dash.json.data?.statistics
    );
  });
});
