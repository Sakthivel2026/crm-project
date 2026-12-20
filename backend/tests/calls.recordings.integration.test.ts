import { CallOutcome, LeadStatus, UserRole } from '@prisma/client';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { createApp } from '../src/app';
import { prisma } from '../src/config/prisma';
import {
  MAX_RECORDING_SIZE_BYTES,
  RECORDINGS_DIR,
  resolveRecordingFilePath,
  safeUnlinkFile,
} from '../src/config/storage';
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

async function uploadMultipart(
  baseUrl: string,
  path: string,
  options: {
    token?: string;
    fieldName?: string;
    fileBytes?: Buffer;
    mimeType?: string;
    fileName?: string;
    extraFields?: Record<string, string>;
  }
): Promise<{ status: number; json: ApiJson }> {
  const form = new FormData();
  if (options.fileBytes && options.mimeType && options.fileName) {
    form.append(
      options.fieldName ?? 'recording',
      new Blob([new Uint8Array(options.fileBytes)], { type: options.mimeType }),
      options.fileName
    );
  }
  if (options.extraFields) {
    for (const [key, value] of Object.entries(options.extraFields)) {
      form.append(key, value);
    }
  }

  const headers: Record<string, string> = {};
  if (options.token) {
    headers['Authorization'] = `Bearer ${options.token}`;
  }

  const res = await fetch(`${baseUrl}${path}`, {
    method: 'POST',
    headers,
    body: form,
  });

  const json = (await res.json()) as ApiJson;
  return { status: res.status, json };
}

describe('Stage D Calls & Call Recordings Integration', () => {
  const runId = crypto.randomUUID().slice(0, 8);
  const password = 'StageDPassword123!';

  const createdUserIds: string[] = [];
  const createdCustomerIds: string[] = [];
  const createdLeadIds: string[] = [];
  const createdCallIds: string[] = [];
  const trackedDiskFiles: string[] = [];

  const adminEmail = `staged.admin.${runId}@crm-test.local`;
  const emp1Email = `staged.emp1.${runId}@crm-test.local`;
  const emp2Email = `staged.emp2.${runId}@crm-test.local`;

  let emp1Id = '';
  let emp2Id = '';

  let adminToken = '';
  let emp1Token = '';
  let emp2Token = '';

  let customerId = '';
  let emp1LeadId = '';
  let emp2LeadId = '';
  let unassignedLeadId = '';

  let emp1CallId = '';
  let adminCallId = '';
  let emp2CallId = '';

  let server: http.Server;
  let baseUrl = '';

  before(async () => {
    const passwordHash = await hashPassword(password);

    const [admin, emp1, emp2] = await Promise.all([
      prisma.user.create({
        data: {
          email: adminEmail,
          passwordHash,
          fullName: 'Stage D Admin',
          role: UserRole.ADMIN,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: emp1Email,
          passwordHash,
          fullName: `Stage D Emp1 ${runId}`,
          phone: '+15556000001',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
      prisma.user.create({
        data: {
          email: emp2Email,
          passwordHash,
          fullName: `Stage D Emp2 ${runId}`,
          phone: '+15556000002',
          role: UserRole.EMPLOYEE,
          isActive: true,
        },
        select: { id: true },
      }),
    ]);

    createdUserIds.push(admin.id, emp1.id, emp2.id);
    emp1Id = emp1.id;
    emp2Id = emp2.id;

    const app = createApp({ disableRateLimit: true });
    server = http.createServer(app);

    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address() as AddressInfo;
        baseUrl = `http://127.0.0.1:${addr.port}`;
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

    const custRes = await requestJson(baseUrl, '/api/v1/customers', {
      method: 'POST',
      token: adminToken,
      body: {
        fullName: `Stage D Customer ${runId}`,
        phone: '+15556100001',
      },
    });
    assert.equal(custRes.status, 201);
    customerId = (custRes.json.data?.customer as { id: string }).id;
    createdCustomerIds.push(customerId);

    const [lead1Res, lead2Res, lead3Res] = await Promise.all([
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage D Lead 1 ${runId}`,
          phone: '+15556200001',
          customerId,
          assignedToId: emp1Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage D Lead 2 ${runId}`,
          phone: '+15556200002',
          assignedToId: emp2Id,
        },
      }),
      requestJson(baseUrl, '/api/v1/leads', {
        method: 'POST',
        token: adminToken,
        body: {
          fullName: `Stage D Unassigned ${runId}`,
          phone: '+15556200003',
        },
      }),
    ]);

    assert.equal(lead1Res.status, 201);
    assert.equal(lead2Res.status, 201);
    assert.equal(lead3Res.status, 201);

    emp1LeadId = (lead1Res.json.data?.lead as { id: string }).id;
    emp2LeadId = (lead2Res.json.data?.lead as { id: string }).id;
    unassignedLeadId = (lead3Res.json.data?.lead as { id: string }).id;
    createdLeadIds.push(emp1LeadId, emp2LeadId, unassignedLeadId);
  });

  after(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));

    for (const fileName of trackedDiskFiles) {
      try {
        await safeUnlinkFile(resolveRecordingFilePath(fileName));
      } catch {
        // Ignore cleanup errors for test-only filenames
      }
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

  it('logs calls with lead/customer ownership validation, updates lead state, and enforces Admin vs Employee call filtering', async () => {
    const unauth = await requestJson(baseUrl, '/api/v1/calls');
    assert.equal(unauth.status, 401);

    // Employee 1 cannot log call for Employee 2's lead or unassigned lead
    const forbiddenOtherLead = await requestJson(baseUrl, '/api/v1/calls', {
      method: 'POST',
      token: emp1Token,
      body: {
        leadId: emp2LeadId,
        outcome: CallOutcome.CONNECTED,
        durationSeconds: 30,
      },
    });
    assert.equal(forbiddenOtherLead.status, 403);

    const forbiddenUnassignedLead = await requestJson(baseUrl, '/api/v1/calls', {
      method: 'POST',
      token: emp1Token,
      body: {
        leadId: unassignedLeadId,
        outcome: CallOutcome.NO_ANSWER,
      },
    });
    assert.equal(forbiddenUnassignedLead.status, 403);

    // Employee 1 cannot impersonate another employeeId
    const forbiddenImpersonation = await requestJson(baseUrl, '/api/v1/calls', {
      method: 'POST',
      token: emp1Token,
      body: {
        leadId: emp1LeadId,
        employeeId: emp2Id,
        outcome: CallOutcome.CONNECTED,
      },
    });
    assert.equal(forbiddenImpersonation.status, 403);

    // Employee 1 logs call against assigned lead -> inherits customerId & phone, updates lead status & lastContactedAt
    const calledAtIso = new Date().toISOString();
    const createEmp1Call = await requestJson(baseUrl, '/api/v1/calls', {
      method: 'POST',
      token: emp1Token,
      body: {
        leadId: emp1LeadId,
        outcome: CallOutcome.INTERESTED,
        durationSeconds: 185,
        notes: `Demo requested ${runId}`,
        calledAt: calledAtIso,
      },
    });
    assert.equal(createEmp1Call.status, 201);
    const call1 = createEmp1Call.json.data?.call as {
      id: string;
      employeeId: string;
      leadId: string;
      customerId: string;
      phoneNumber: string;
      outcome: CallOutcome;
      durationSeconds: number;
    };
    emp1CallId = call1.id;
    createdCallIds.push(emp1CallId);
    assert.equal(call1.employeeId, emp1Id);
    assert.equal(call1.leadId, emp1LeadId);
    assert.equal(call1.customerId, customerId);
    assert.equal(call1.phoneNumber, '+15556200001');
    assert.equal(call1.outcome, CallOutcome.INTERESTED);
    assert.equal(call1.durationSeconds, 185);

    const leadAfterCall = await prisma.lead.findUniqueOrThrow({
      where: { id: emp1LeadId },
      select: { status: true, lastContactedAt: true },
    });
    assert.equal(leadAfterCall.status, LeadStatus.CALLED);
    assert.ok(leadAfterCall.lastContactedAt !== null);

    // Admin logs a call on behalf of Employee 2
    const createAdminForEmp2 = await requestJson(baseUrl, '/api/v1/calls', {
      method: 'POST',
      token: adminToken,
      body: {
        employeeId: emp2Id,
        leadId: emp2LeadId,
        phoneNumber: '+15556200002',
        outcome: CallOutcome.CALLBACK_REQUESTED,
        durationSeconds: 90,
        notes: `Admin logged for emp2 ${runId}`,
      },
    });
    assert.equal(createAdminForEmp2.status, 201);
    emp2CallId = (createAdminForEmp2.json.data?.call as { id: string }).id;
    createdCallIds.push(emp2CallId);

    const lead2AfterCall = await prisma.lead.findUniqueOrThrow({
      where: { id: emp2LeadId },
      select: { status: true },
    });
    assert.equal(lead2AfterCall.status, LeadStatus.FOLLOW_UP);

    // Admin logs standalone call
    const createAdminOwn = await requestJson(baseUrl, '/api/v1/calls', {
      method: 'POST',
      token: adminToken,
      body: {
        phoneNumber: '+15556999999',
        outcome: CallOutcome.NO_ANSWER,
        durationSeconds: 15,
        notes: `Admin own call ${runId}`,
      },
    });
    assert.equal(createAdminOwn.status, 201);
    adminCallId = (createAdminOwn.json.data?.call as { id: string }).id;
    createdCallIds.push(adminCallId);

    // Employee 1 listing only sees own call and cannot filter to emp2Id or get emp2CallId
    const emp1List = await requestJson(
      baseUrl,
      `/api/v1/calls?search=${encodeURIComponent(runId)}`,
      { token: emp1Token }
    );
    assert.equal(emp1List.status, 200);
    const emp1Calls = (emp1List.json.data as { calls: Array<{ id: string }> })
      .calls;
    assert.deepEqual(
      emp1Calls.map((c) => c.id),
      [emp1CallId]
    );

    const emp1FilterOther = await requestJson(
      baseUrl,
      `/api/v1/calls?employeeId=${emp2Id}`,
      { token: emp1Token }
    );
    assert.equal(emp1FilterOther.status, 403);

    const emp1GetOtherCall = await requestJson(
      baseUrl,
      `/api/v1/calls/${emp2CallId}`,
      { token: emp1Token }
    );
    assert.equal(emp1GetOtherCall.status, 403);

    // Admin filters across employees & outcomes
    const adminFiltered = await requestJson(
      baseUrl,
      `/api/v1/calls?search=${encodeURIComponent(runId)}&outcome=CALLBACK_REQUESTED`,
      { token: adminToken }
    );
    assert.equal(adminFiltered.status, 200);
    const adminFilteredCalls = (
      adminFiltered.json.data as { calls: Array<{ id: string }> }
    ).calls;
    assert.deepEqual(
      adminFilteredCalls.map((c) => c.id),
      [emp2CallId]
    );
  });

  it('validates recording MIME/size/ownership, stores safely without leaking disk paths, streams with HTTP Range (200/206/416), and deletes cleanly', async () => {
    // Path traversal guard check
    assert.throws(() => resolveRecordingFilePath('../secret.mp3'));
    assert.throws(() => resolveRecordingFilePath('sub/dir.mp3'));

    const filesBeforeInvalid = fs.existsSync(RECORDINGS_DIR)
      ? fs.readdirSync(RECORDINGS_DIR).length
      : 0;

    // 1. Missing file fails with 400
    const missingFileRes = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      { token: emp1Token }
    );
    assert.equal(missingFileRes.status, 400);
    assert.equal(missingFileRes.json.error?.code, 'RECORDING_FILE_REQUIRED');

    // 2. Employee 2 cannot upload to Employee 1's call
    const otherEmpUpload = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      {
        token: emp2Token,
        fileBytes: Buffer.from('FAKE_MP3_DATA'),
        mimeType: 'audio/mpeg',
        fileName: 'forbidden.mp3',
      }
    );
    assert.equal(otherEmpUpload.status, 403);

    // 3. Unsupported MIME type rejected and no file left on disk
    const badMimeRes = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      {
        token: emp1Token,
        fileBytes: Buffer.from('plain text payload'),
        mimeType: 'text/plain',
        fileName: 'notes.txt',
      }
    );
    assert.equal(badMimeRes.status, 400);
    assert.equal(badMimeRes.json.error?.code, 'UNSUPPORTED_AUDIO_TYPE');

    // 4. Oversized file (> 25 MB) rejected with 413 PAYLOAD_TOO_LARGE
    const oversizedBuffer = Buffer.alloc(MAX_RECORDING_SIZE_BYTES + 1024, 1);
    const oversizedRes = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      {
        token: emp1Token,
        fileBytes: oversizedBuffer,
        mimeType: 'audio/mpeg',
        fileName: 'too-big.mp3',
      }
    );
    assert.equal(oversizedRes.status, 413);
    assert.equal(oversizedRes.json.error?.code, 'PAYLOAD_TOO_LARGE');

    // 5. Invalid extra body field alongside valid audio cleans up uploaded file
    const badBodyRes = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      {
        token: emp1Token,
        fileBytes: Buffer.from('0123456789ABCDEF'),
        mimeType: 'audio/mpeg',
        fileName: 'bad-body.mp3',
        extraFields: { durationSeconds: '-5' },
      }
    );
    assert.equal(badBodyRes.status, 400);

    const filesAfterInvalid = fs.existsSync(RECORDINGS_DIR)
      ? fs.readdirSync(RECORDINGS_DIR).length
      : 0;
    assert.equal(filesAfterInvalid, filesBeforeInvalid);

    // 6. Valid MP3 upload for emp1CallId, M4A for emp2CallId, WAV for adminCallId
    const mp3Payload = Buffer.from('ID3-STAGE-D-MP3-0123456789');
    const mp3Upload = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      {
        token: emp1Token,
        fieldName: 'recording',
        fileBytes: mp3Payload,
        mimeType: 'audio/mpeg',
        fileName: '../evil-path/call-one.mp3',
        extraFields: { durationSeconds: '42' },
      }
    );
    assert.equal(mp3Upload.status, 201);

    const mp3Meta = mp3Upload.json.data?.recording as Record<string, unknown>;
    assert.equal(mp3Meta.callLogId, emp1CallId);
    assert.equal(mp3Meta.mimeType, 'audio/mpeg');
    assert.equal(mp3Meta.sizeBytes, mp3Payload.length);
    assert.equal(mp3Meta.durationSeconds, 42);
    assert.equal(mp3Meta.originalName, 'call-one.mp3');
    assert.equal(
      mp3Meta.streamUrl,
      `/api/v1/recordings/${String(mp3Meta.id)}/stream`
    );
    assert.equal(mp3Meta.storagePath, undefined);
    trackedDiskFiles.push(String(mp3Meta.fileName));
    const mp3Id = String(mp3Meta.id);

    // Duplicate upload for same call fails with 409 and cleans up temp disk file
    const dupUpload = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp1CallId}/recording`,
      {
        token: emp1Token,
        fileBytes: mp3Payload,
        mimeType: 'audio/mpeg',
        fileName: 'dup.mp3',
      }
    );
    assert.equal(dupUpload.status, 409);

    const m4aPayload = Buffer.from('FTYP-M4A-AUDIO-STREAM-DATA');
    const m4aUpload = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${emp2CallId}/recording`,
      {
        token: adminToken,
        fieldName: 'file',
        fileBytes: m4aPayload,
        mimeType: 'audio/m4a',
        fileName: 'call-two.m4a',
      }
    );
    assert.equal(m4aUpload.status, 201);
    const m4aMeta = m4aUpload.json.data?.recording as Record<string, unknown>;
    assert.equal(m4aMeta.mimeType, 'audio/m4a');
    trackedDiskFiles.push(String(m4aMeta.fileName));
    const m4aId = String(m4aMeta.id);

    const wavPayload = Buffer.from('RIFF-WAV-AUDIO-DATA');
    const wavUpload = await uploadMultipart(
      baseUrl,
      `/api/v1/calls/${adminCallId}/recording`,
      {
        token: adminToken,
        fileBytes: wavPayload,
        mimeType: 'audio/wav',
        fileName: 'call-three.wav',
      }
    );
    assert.equal(wavUpload.status, 201);
    const wavMeta = wavUpload.json.data?.recording as Record<string, unknown>;
    assert.equal(wavMeta.mimeType, 'audio/wav');
    trackedDiskFiles.push(String(wavMeta.fileName));
    const wavId = String(wavMeta.id);

    // 7. Recordings listing & ownership scoping
    const emp1Recordings = await requestJson(baseUrl, '/api/v1/recordings', {
      token: emp1Token,
    });
    assert.equal(emp1Recordings.status, 200);
    const emp1RecList = (
      emp1Recordings.json.data as { recordings: Array<{ id: string }> }
    ).recordings;
    assert.deepEqual(
      emp1RecList.map((r) => r.id),
      [mp3Id]
    );

    const adminRecordings = await requestJson(baseUrl, '/api/v1/recordings', {
      token: adminToken,
    });
    assert.equal(adminRecordings.status, 200);
    assert.ok(
      (adminRecordings.json.data as { recordings: unknown[] }).recordings
        .length >= 3
    );

    // 8. Stream authentication & ownership checks
    const unauthStream = await fetch(
      `${baseUrl}/api/v1/recordings/${mp3Id}/stream`
    );
    assert.equal(unauthStream.status, 401);

    const forbiddenStream = await fetch(
      `${baseUrl}/api/v1/recordings/${mp3Id}/stream`,
      { headers: { Authorization: `Bearer ${emp2Token}` } }
    );
    assert.equal(forbiddenStream.status, 403);

    // 9. Normal full stream (200) for MP3, M4A (normalized audio/mp4), WAV
    const fullStreamRes = await fetch(
      `${baseUrl}/api/v1/recordings/${mp3Id}/stream`,
      { headers: { Authorization: `Bearer ${emp1Token}` } }
    );
    assert.equal(fullStreamRes.status, 200);
    assert.equal(fullStreamRes.headers.get('accept-ranges'), 'bytes');
    assert.equal(fullStreamRes.headers.get('content-type'), 'audio/mpeg');
    assert.equal(
      fullStreamRes.headers.get('content-length'),
      String(mp3Payload.length)
    );
    const streamedBuffer = Buffer.from(await fullStreamRes.arrayBuffer());
    assert.deepEqual(streamedBuffer, mp3Payload);

    const m4aStreamRes = await fetch(
      `${baseUrl}/api/v1/recordings/${m4aId}/stream`,
      { headers: { Authorization: `Bearer ${emp2Token}` } }
    );
    assert.equal(m4aStreamRes.status, 200);
    assert.equal(m4aStreamRes.headers.get('content-type'), 'audio/mp4');
    assert.deepEqual(Buffer.from(await m4aStreamRes.arrayBuffer()), m4aPayload);

    const wavStreamRes = await fetch(
      `${baseUrl}/api/v1/recordings/${wavId}/stream`,
      { headers: { Authorization: `Bearer ${adminToken}` } }
    );
    assert.equal(wavStreamRes.status, 200);
    assert.equal(wavStreamRes.headers.get('content-type'), 'audio/wav');
    assert.deepEqual(Buffer.from(await wavStreamRes.arrayBuffer()), wavPayload);

    // 10. HTTP Range partial-content requests (206)
    const rangeRes = await fetch(
      `${baseUrl}/api/v1/recordings/${mp3Id}/stream`,
      {
        headers: {
          Authorization: `Bearer ${emp1Token}`,
          Range: 'bytes=4-10',
        },
      }
    );
    assert.equal(rangeRes.status, 206);
    assert.equal(rangeRes.headers.get('accept-ranges'), 'bytes');
    assert.equal(rangeRes.headers.get('content-type'), 'audio/mpeg');
    assert.equal(
      rangeRes.headers.get('content-range'),
      `bytes 4-10/${mp3Payload.length}`
    );
    assert.equal(rangeRes.headers.get('content-length'), '7');
    assert.deepEqual(
      Buffer.from(await rangeRes.arrayBuffer()),
      mp3Payload.subarray(4, 11)
    );

    // Open-ended range bytes=16-
    const openRangeRes = await fetch(
      `${baseUrl}/api/v1/recordings/${mp3Id}/stream`,
      {
        headers: {
          Authorization: `Bearer ${adminToken}`,
          Range: 'bytes=16-',
        },
      }
    );
    assert.equal(openRangeRes.status, 206);
    assert.equal(
      openRangeRes.headers.get('content-range'),
      `bytes 16-${mp3Payload.length - 1}/${mp3Payload.length}`
    );
    assert.deepEqual(
      Buffer.from(await openRangeRes.arrayBuffer()),
      mp3Payload.subarray(16)
    );

    // 11. Invalid HTTP Range requests -> 416 Range Not Satisfiable
    for (const badRange of [
      'bytes=99999-',
      'bytes=10-5',
      'bytes=abc-def',
      'items=0-5',
    ]) {
      const invalidRangeRes = await fetch(
        `${baseUrl}/api/v1/recordings/${mp3Id}/stream`,
        {
          headers: {
            Authorization: `Bearer ${emp1Token}`,
            Range: badRange,
          },
        }
      );
      assert.equal(invalidRangeRes.status, 416);
      assert.equal(
        invalidRangeRes.headers.get('content-range'),
        `bytes */${mp3Payload.length}`
      );
    }

    // 12. Employee cannot delete recordings (403); Admin deletes DB + disk file cleanly
    const empDelete = await requestJson(
      baseUrl,
      `/api/v1/admin/recordings/${mp3Id}`,
      { method: 'DELETE', token: emp1Token }
    );
    assert.equal(empDelete.status, 403);

    const mp3DiskPath = resolveRecordingFilePath(String(mp3Meta.fileName));
    assert.equal(fs.existsSync(mp3DiskPath), true);

    const adminDelete = await requestJson(
      baseUrl,
      `/api/v1/admin/recordings/${mp3Id}`,
      { method: 'DELETE', token: adminToken }
    );
    assert.equal(adminDelete.status, 200);
    assert.equal(fs.existsSync(mp3DiskPath), false);

    const streamDeleted = await fetch(
      `${baseUrl}/api/v1/recordings/${mp3Id}/stream`,
      { headers: { Authorization: `Bearer ${adminToken}` } }
    );
    assert.equal(streamDeleted.status, 404);

    // Also delete m4a & wav via admin endpoint to verify cleanup
    const delM4a = await requestJson(
      baseUrl,
      `/api/v1/admin/recordings/${m4aId}`,
      { method: 'DELETE', token: adminToken }
    );
    const delWav = await requestJson(
      baseUrl,
      `/api/v1/admin/recordings/${wavId}`,
      { method: 'DELETE', token: adminToken }
    );
    assert.equal(delM4a.status, 200);
    assert.equal(delWav.status, 200);
    assert.equal(
      fs.existsSync(resolveRecordingFilePath(String(m4aMeta.fileName))),
      false
    );
    assert.equal(
      fs.existsSync(resolveRecordingFilePath(String(wavMeta.fileName))),
      false
    );
  });
});
