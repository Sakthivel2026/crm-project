import crypto from 'crypto';
import { Request } from 'express';
import multer from 'multer';
import {
  ensureRecordingsDirectorySync,
  getAllowedAudioFormat,
  MAX_RECORDING_SIZE_BYTES,
} from '../../config/storage';
import { AppError } from '../../middleware/errorHandler';

const storage = multer.diskStorage({
  destination: (_req, _file, cb) => {
    try {
      const dir = ensureRecordingsDirectorySync();
      cb(null, dir);
    } catch (error) {
      cb(error as Error, '');
    }
  },
  filename: (_req, file, cb) => {
    const format = getAllowedAudioFormat(file.mimetype);
    if (!format) {
      cb(
        new AppError(
          'Unsupported audio MIME type. Allowed types: MP3, M4A/AAC/MP4, WAV, OGG, WebM',
          400,
          'UNSUPPORTED_AUDIO_TYPE'
        ),
        ''
      );
      return;
    }

    const uniqueName = `${crypto.randomUUID()}${format.extension}`;
    cb(null, uniqueName);
  },
});

const upload = multer({
  storage,
  limits: {
    fileSize: MAX_RECORDING_SIZE_BYTES,
    files: 1,
  },
  fileFilter: (_req, file, cb) => {
    const format = getAllowedAudioFormat(file.mimetype);
    if (!format) {
      cb(
        new AppError(
          'Unsupported audio MIME type. Allowed types: MP3, M4A/AAC/MP4, WAV, OGG, WebM',
          400,
          'UNSUPPORTED_AUDIO_TYPE'
        )
      );
      return;
    }
    cb(null, true);
  },
});

export const uploadRecordingMiddleware = upload.fields([
  { name: 'recording', maxCount: 1 },
  { name: 'file', maxCount: 1 },
]);

export function extractUploadedRecordingFile(
  req: Request
): Express.Multer.File | null {
  if (req.file) {
    return req.file;
  }

  const files = req.files as
    | Record<string, Express.Multer.File[]>
    | Express.Multer.File[]
    | undefined;

  if (!files) {
    return null;
  }

  if (Array.isArray(files)) {
    return files[0] ?? null;
  }

  return files.recording?.[0] ?? files.file?.[0] ?? null;
}
