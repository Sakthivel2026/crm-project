import { Server as HttpServer } from 'http';
import { Server as SocketIOServer, Socket } from 'socket.io';
import { env } from '../config/env';
import { authenticateAccessToken } from '../middleware/auth.middleware';
import { AuthenticatedUser } from '../types/express';

export const SOCKET_EVENTS = {
  LEAD_ASSIGNED: 'lead:assigned',
  LEADS_ASSIGNED: 'leads:assigned',
  TASK_ASSIGNED: 'task:assigned',
  FOLLOW_UP_UPDATED: 'follow_up:updated',
  REVIEW_ADDED: 'review:added',
  NOTIFICATION_NEW: 'notification:new',
} as const;

let io: SocketIOServer | null = null;

function extractSocketToken(socket: Socket): string | null {
  const authToken = socket.handshake.auth?.token;
  if (typeof authToken === 'string' && authToken.trim().length > 0) {
    return authToken.trim();
  }

  const headerAuth = socket.handshake.headers.authorization;
  if (typeof headerAuth === 'string' && headerAuth.startsWith('Bearer ')) {
    const token = headerAuth.slice('Bearer '.length).trim();
    return token.length > 0 ? token : null;
  }

  return null;
}

export function initializeSocketServer(httpServer: HttpServer): SocketIOServer {
  io = new SocketIOServer(httpServer, {
    cors: {
      origin: env.corsOrigin,
      methods: ['GET', 'POST'],
      credentials: env.corsOrigin !== '*',
    },
  });

  io.use(async (socket, next) => {
    try {
      const token = extractSocketToken(socket);
      if (!token) {
        next(new Error('UNAUTHORIZED'));
        return;
      }

      const user = await authenticateAccessToken(token);
      socket.data.user = user;
      next();
    } catch {
      next(new Error('UNAUTHORIZED'));
    }
  });

  io.on('connection', (socket) => {
    const user = socket.data.user as AuthenticatedUser | undefined;
    if (user) {
      void socket.join(`user:${user.id}`);
      void socket.join(`role:${user.role}`);
      console.log(
        `[Socket.IO] Authenticated client connected: ${socket.id} (user=${user.id}, role=${user.role})`
      );
    }

    socket.on('disconnect', (reason) => {
      console.log(`[Socket.IO] Client disconnected: ${socket.id} (${reason})`);
    });
  });

  return io;
}

export function getSocketServer(): SocketIOServer {
  if (!io) {
    throw new Error('Socket.IO server has not been initialized');
  }
  return io;
}

export function emitSocketEventToUser(
  userId: string,
  event: string,
  payload: unknown
): boolean {
  if (!io) {
    return false;
  }
  io.to(`user:${userId}`).emit(event, payload);
  return true;
}

export function emitSocketEventToRole(
  role: string,
  event: string,
  payload: unknown
): boolean {
  if (!io) {
    return false;
  }
  io.to(`role:${role}`).emit(event, payload);
  return true;
}

export function closeSocketServer(): void {
  if (io) {
    io.close();
    io = null;
  }
}
