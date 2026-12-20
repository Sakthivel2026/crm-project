import fs from 'fs';
import { NextFunction, Request, Response } from 'express';
import {
  getStreamContentType,
  parseHttpRangeHeader,
  safeUnlinkFile,
  sanitizeOriginalFileName,
} from '../../config/storage';
import { AppError } from '../../middleware/errorHandler';
import { AuthenticatedUser } from '../../types/express';
import {
  ListRecordingsQuery,
  uploadRecordingBodySchema,
} from './recordings.schema';
import { RecordingsService } from './recordings.service';
import { extractUploadedRecordingFile } from './recordings.upload';

function requireActor(req: Request): AuthenticatedUser {
  if (!req.user) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  return req.user;
}

export class RecordingsController {
  constructor(
    private readonly service: RecordingsService = new RecordingsService()
  ) {}

  verifyUploadAccess = async (
    req: Request,
    _res: Response,
    next: NextFunction
  ): Promise<void> => {
    await this.service.assertCanUploadForCall(
      req.params.id,
      requireActor(req)
    );
    next();
  };

  uploadRecording = async (req: Request, res: Response): Promise<void> => {
    const file = extractUploadedRecordingFile(req);
    if (!file) {
      throw new AppError(
        'Audio recording file is required (field name: recording or file)',
        400,
        'RECORDING_FILE_REQUIRED'
      );
    }

    let persisted = false;
    res.on('close', () => {
      if (!persisted && !res.writableEnded) {
        void safeUnlinkFile(file.path);
      }
    });

    const parsedBody = uploadRecordingBodySchema.safeParse(req.body ?? {});
    if (!parsedBody.success) {
      await safeUnlinkFile(file.path);
      throw parsedBody.error;
    }

    const recording = await this.service.attachRecordingToCall(
      req.params.id,
      file,
      parsedBody.data,
      requireActor(req)
    );
    persisted = true;

    res.status(201).json({
      success: true,
      data: { recording },
    });
  };

  listRecordings = async (req: Request, res: Response): Promise<void> => {
    const query = req.query as unknown as ListRecordingsQuery;
    const result = await this.service.listRecordings(query, requireActor(req));

    res.status(200).json({
      success: true,
      data: result,
    });
  };

  streamRecording = async (
    req: Request,
    res: Response,
    next: NextFunction
  ): Promise<void> => {
    const { recording, filePath, totalBytes } =
      await this.service.prepareStream(req.params.id, requireActor(req));

    const contentType = getStreamContentType(recording.mimeType);
    const safeName = sanitizeOriginalFileName(recording.originalName);

    res.setHeader('Accept-Ranges', 'bytes');
    res.setHeader('Content-Type', contentType);
    res.setHeader('Cache-Control', 'private, max-age=0, must-revalidate');
    res.setHeader('Content-Disposition', `inline; filename="${safeName}"`);

    const rangeHeader = req.headers.range;
    let streamStart: number | undefined;
    let streamEnd: number | undefined;

    if (rangeHeader) {
      const parsed = parseHttpRangeHeader(rangeHeader, totalBytes);
      if (parsed.status === 'INVALID') {
        res.status(416);
        res.setHeader('Content-Range', `bytes */${totalBytes}`);
        res.json({
          success: false,
          error: {
            code: 'RANGE_NOT_SATISFIABLE',
            message: 'Requested byte range is invalid or out of bounds',
          },
        });
        return;
      }

      streamStart = parsed.start;
      streamEnd = parsed.end;
      const chunkLength = parsed.end - parsed.start + 1;

      res.status(206);
      res.setHeader(
        'Content-Range',
        `bytes ${parsed.start}-${parsed.end}/${totalBytes}`
      );
      res.setHeader('Content-Length', String(chunkLength));
    } else {
      res.status(200);
      res.setHeader('Content-Length', String(totalBytes));
    }

    const readStream =
      streamStart !== undefined && streamEnd !== undefined
        ? fs.createReadStream(filePath, { start: streamStart, end: streamEnd })
        : fs.createReadStream(filePath);

    res.on('close', () => {
      if (!readStream.destroyed) {
        readStream.destroy();
      }
    });

    readStream.on('error', (error) => {
      if (!res.headersSent) {
        next(error);
      } else {
        res.destroy(error);
      }
    });

    readStream.pipe(res);
  };

  deleteRecording = async (req: Request, res: Response): Promise<void> => {
    const result = await this.service.deleteRecording(req.params.id);

    res.status(200).json({
      success: true,
      data: result,
    });
  };
}
