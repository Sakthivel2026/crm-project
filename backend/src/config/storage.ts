import fs from 'fs';
import path from 'path';
import { AppError } from '../middleware/errorHandler';

export const RECORDINGS_DIR = path.resolve(__dirname, '../../uploads/recordings');
export const MAX_RECORDING_SIZE_BYTES = 25 * 1024 * 1024; // 25 MB

export interface AllowedAudioFormat {
  extension: string;
  streamContentType: string;
}

export const ALLOWED_AUDIO_MIME_TYPES: Record<string, AllowedAudioFormat> = {
  'audio/mpeg': { extension: '.mp3', streamContentType: 'audio/mpeg' },
  'audio/mp3': { extension: '.mp3', streamContentType: 'audio/mpeg' },
  'audio/mp4': { extension: '.m4a', streamContentType: 'audio/mp4' },
  'audio/m4a': { extension: '.m4a', streamContentType: 'audio/mp4' },
  'audio/x-m4a': { extension: '.m4a', streamContentType: 'audio/mp4' },
  'audio/aac': { extension: '.aac', streamContentType: 'audio/aac' },
  'audio/wav': { extension: '.wav', streamContentType: 'audio/wav' },
  'audio/x-wav': { extension: '.wav', streamContentType: 'audio/wav' },
  'audio/wave': { extension: '.wav', streamContentType: 'audio/wav' },
  'audio/vnd.wave': { extension: '.wav', streamContentType: 'audio/wav' },
  'audio/ogg': { extension: '.ogg', streamContentType: 'audio/ogg' },
  'audio/webm': { extension: '.webm', streamContentType: 'audio/webm' },
};

export function normalizeMimeType(mimeType: string): string {
  return mimeType.split(';')[0].trim().toLowerCase();
}

export function getAllowedAudioFormat(
  mimeType: string
): AllowedAudioFormat | null {
  const normalized = normalizeMimeType(mimeType);
  return ALLOWED_AUDIO_MIME_TYPES[normalized] ?? null;
}

export function getStreamContentType(mimeType: string): string {
  const format = getAllowedAudioFormat(mimeType);
  if (format) {
    return format.streamContentType;
  }
  return 'application/octet-stream';
}

export function ensureRecordingsDirectorySync(): string {
  fs.mkdirSync(RECORDINGS_DIR, { recursive: true });
  return RECORDINGS_DIR;
}

export function sanitizeOriginalFileName(originalName: string): string {
  const base = path.basename(originalName || 'recording').trim();
  const cleaned = base.replace(/[^\w.\-() ]+/g, '_');
  return cleaned.length > 0 ? cleaned.slice(0, 180) : 'recording';
}

export function resolveRecordingFilePath(fileName: string): string {
  if (
    !fileName ||
    fileName.includes('..') ||
    fileName.includes('/') ||
    fileName.includes('\\') ||
    fileName !== path.basename(fileName)
  ) {
    throw new AppError(
      'Invalid recording file reference',
      400,
      'INVALID_FILE_PATH'
    );
  }

  const resolved = path.resolve(RECORDINGS_DIR, fileName);
  if (!resolved.startsWith(`${RECORDINGS_DIR}${path.sep}`)) {
    throw new AppError(
      'Invalid recording file reference',
      400,
      'INVALID_FILE_PATH'
    );
  }

  return resolved;
}

export async function safeUnlinkFile(filePath: string): Promise<void> {
  try {
    await fs.promises.unlink(filePath);
  } catch (error) {
    const err = error as NodeJS.ErrnoException;
    if (err.code !== 'ENOENT') {
      throw error;
    }
  }
}

export type ParsedRangeResult =
  | { status: 'VALID'; start: number; end: number }
  | { status: 'INVALID' };

export function parseHttpRangeHeader(
  rangeHeader: string,
  totalBytes: number
): ParsedRangeResult {
  if (!Number.isInteger(totalBytes) || totalBytes <= 0) {
    return { status: 'INVALID' };
  }

  const match = /^bytes=([^,]*)$/i.exec(rangeHeader.trim());
  if (!match) {
    return { status: 'INVALID' };
  }

  const spec = match[1].trim();
  const dashMatch = /^(\d*)-(\d*)$/.exec(spec);
  if (!dashMatch) {
    return { status: 'INVALID' };
  }

  const [, startStr, endStr] = dashMatch;
  if (startStr === '' && endStr === '') {
    return { status: 'INVALID' };
  }

  if (startStr === '') {
    const suffixLength = Number(endStr);
    if (!Number.isInteger(suffixLength) || suffixLength <= 0) {
      return { status: 'INVALID' };
    }
    const start = Math.max(0, totalBytes - suffixLength);
    return { status: 'VALID', start, end: totalBytes - 1 };
  }

  const start = Number(startStr);
  if (!Number.isInteger(start) || start < 0 || start >= totalBytes) {
    return { status: 'INVALID' };
  }

  if (endStr === '') {
    return { status: 'VALID', start, end: totalBytes - 1 };
  }

  const requestedEnd = Number(endStr);
  if (!Number.isInteger(requestedEnd) || requestedEnd < start) {
    return { status: 'INVALID' };
  }

  return {
    status: 'VALID',
    start,
    end: Math.min(requestedEnd, totalBytes - 1),
  };
}
