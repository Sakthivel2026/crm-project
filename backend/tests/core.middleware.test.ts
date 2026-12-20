import express from 'express';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import http from 'node:http';
import { AddressInfo } from 'node:net';
import { after, before, describe, it } from 'node:test';
import { prisma } from '../src/config/prisma';
import { AppError, errorHandler } from '../src/middleware/errorHandler';
import { validateParams, validateQuery } from '../src/middleware/validate.middleware';
import { asyncHandler } from '../src/utils/asyncHandler';
import { buildPaginationMeta, getPaginationOffset } from '../src/utils/pagination';
import {
  createIdParamSchema,
  paginationQuerySchema,
  uuidParamSchema,
} from '../src/utils/validation';

interface ErrorJson {
  success: boolean;
  data?: Record<string, unknown>;
  error?: {
    code: string;
    message: string;
    details?: Array<{ field: string; message: string }>;
  };
}

describe('Stage A Core Middleware, Validation & Prisma Error Handling', () => {
  let server: http.Server;
  let baseUrl = '';

  before(async () => {
    const app = express();
    app.use(express.json());

    app.get(
      '/test/items',
      validateQuery(paginationQuerySchema),
      (req, res) => {
        res.status(200).json({
          success: true,
          data: { query: req.query },
        });
      }
    );

    app.get(
      '/test/items/:id',
      validateParams(uuidParamSchema),
      (req, res) => {
        res.status(200).json({
          success: true,
          data: { id: req.params.id },
        });
      }
    );

    app.get(
      '/test/leads/:leadId',
      validateParams(createIdParamSchema('leadId')),
      (req, res) => {
        res.status(200).json({
          success: true,
          data: { leadId: req.params.leadId },
        });
      }
    );

    app.get(
      '/test/prisma-p2025',
      asyncHandler(async (_req, _res) => {
        await prisma.lead.update({
          where: { id: crypto.randomUUID() },
          data: { notes: 'nonexistent' },
        });
      })
    );

    app.get(
      '/test/prisma-p2003',
      asyncHandler(async (_req, _res) => {
        await prisma.lead.create({
          data: {
            fullName: 'Invalid FK Lead',
            phone: '+15550000000',
            assignedToId: crypto.randomUUID(),
          },
        });
      })
    );

    app.get('/test/multer-size', (_req, _res, next) => {
      const err = new Error('File too large') as Error & { code?: string };
      err.name = 'MulterError';
      err.code = 'LIMIT_FILE_SIZE';
      next(err);
    });

    app.get('/test/multer-unexpected', (_req, _res, next) => {
      const err = new Error('Unexpected field') as Error & { code?: string };
      err.name = 'MulterError';
      err.code = 'LIMIT_UNEXPECTED_FILE';
      next(err);
    });

    app.get('/test/app-error', (_req, _res, next) => {
      next(new AppError('Custom business failure', 422, 'BUSINESS_ERROR'));
    });

    app.use(errorHandler);

    server = http.createServer(app);
    await new Promise<void>((resolve) => {
      server.listen(0, '127.0.0.1', () => {
        const addr = server.address() as AddressInfo;
        baseUrl = `http://127.0.0.1:${addr.port}`;
        resolve();
      });
    });
  });

  after(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));
    await prisma.$disconnect();
  });

  it('validates pagination query defaults, bounds, and errors', async () => {
    const defaultRes = await fetch(`${baseUrl}/test/items`);
    assert.equal(defaultRes.status, 200);
    const defaultJson = (await defaultRes.json()) as ErrorJson;
    assert.deepEqual(defaultJson.data?.query, { page: 1, limit: 20 });

    const customRes = await fetch(`${baseUrl}/test/items?page=3&limit=50`);
    assert.equal(customRes.status, 200);
    const customJson = (await customRes.json()) as ErrorJson;
    assert.deepEqual(customJson.data?.query, { page: 3, limit: 50 });

    const invalidRes = await fetch(`${baseUrl}/test/items?page=0&limit=500`);
    assert.equal(invalidRes.status, 400);
    const invalidJson = (await invalidRes.json()) as ErrorJson;
    assert.equal(invalidJson.error?.code, 'VALIDATION_ERROR');
    assert.ok((invalidJson.error?.details?.length ?? 0) >= 2);
  });

  it('validates UUID path parameters with uuidParamSchema and createIdParamSchema', async () => {
    const validId = crypto.randomUUID();
    const okRes = await fetch(`${baseUrl}/test/items/${validId}`);
    assert.equal(okRes.status, 200);
    const okJson = (await okRes.json()) as ErrorJson;
    assert.equal(okJson.data?.id, validId);

    const okLeadRes = await fetch(`${baseUrl}/test/leads/${validId}`);
    assert.equal(okLeadRes.status, 200);
    const okLeadJson = (await okLeadRes.json()) as ErrorJson;
    assert.equal(okLeadJson.data?.leadId, validId);

    const badRes = await fetch(`${baseUrl}/test/items/not-a-uuid`);
    assert.equal(badRes.status, 400);
    const badJson = (await badRes.json()) as ErrorJson;
    assert.equal(badJson.error?.code, 'VALIDATION_ERROR');
    assert.equal(badJson.error?.details?.[0]?.field, 'id');
  });

  it('computes pagination offset and metadata accurately', () => {
    assert.equal(getPaginationOffset(1, 20), 0);
    assert.equal(getPaginationOffset(3, 25), 50);

    assert.deepEqual(buildPaginationMeta(1, 20, 0), {
      page: 1,
      limit: 20,
      total: 0,
      totalPages: 0,
      hasNextPage: false,
      hasPreviousPage: false,
    });

    assert.deepEqual(buildPaginationMeta(2, 10, 25), {
      page: 2,
      limit: 10,
      total: 25,
      totalPages: 3,
      hasNextPage: true,
      hasPreviousPage: true,
    });
  });

  it('maps Prisma P2025 (404), Prisma P2003 (400), upload errors, and AppError cleanly', async () => {
    const p2025Res = await fetch(`${baseUrl}/test/prisma-p2025`);
    assert.equal(p2025Res.status, 404);
    const p2025Json = (await p2025Res.json()) as ErrorJson;
    assert.equal(p2025Json.error?.code, 'NOT_FOUND');

    const p2003Res = await fetch(`${baseUrl}/test/prisma-p2003`);
    assert.equal(p2003Res.status, 400);
    const p2003Json = (await p2003Res.json()) as ErrorJson;
    assert.equal(p2003Json.error?.code, 'FOREIGN_KEY_CONSTRAINT');

    const sizeRes = await fetch(`${baseUrl}/test/multer-size`);
    assert.equal(sizeRes.status, 413);
    const sizeJson = (await sizeRes.json()) as ErrorJson;
    assert.equal(sizeJson.error?.code, 'PAYLOAD_TOO_LARGE');

    const fieldRes = await fetch(`${baseUrl}/test/multer-unexpected`);
    assert.equal(fieldRes.status, 400);
    const fieldJson = (await fieldRes.json()) as ErrorJson;
    assert.equal(fieldJson.error?.code, 'UPLOAD_ERROR');

    const appErrRes = await fetch(`${baseUrl}/test/app-error`);
    assert.equal(appErrRes.status, 422);
    const appErrJson = (await appErrRes.json()) as ErrorJson;
    assert.equal(appErrJson.error?.code, 'BUSINESS_ERROR');
  });
});
