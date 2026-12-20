import http from 'http';
import { createApp } from './app';
import { env } from './config/env';
import { prisma } from './config/prisma';
import { initializeSocketServer } from './sockets';

async function bootstrap(): Promise<void> {
  const app = createApp();
  const httpServer = http.createServer(app);

  const io = initializeSocketServer(httpServer);

  httpServer.listen(env.port, env.host, () => {
    console.log(
      `[CRM Backend] Listening on http://${env.host}:${env.port} (${env.nodeEnv})`
    );
  });

  const shutdown = async (signal: string): Promise<void> => {
    console.log(`[CRM Backend] ${signal} received. Shutting down...`);
    io.close();
    httpServer.close(async () => {
      await prisma.$disconnect();
      process.exit(0);
    });
  };

  process.on('SIGINT', () => {
    void shutdown('SIGINT');
  });
  process.on('SIGTERM', () => {
    void shutdown('SIGTERM');
  });
}

bootstrap().catch((error) => {
  console.error('[CRM Backend] Failed to start server:', error);
  process.exit(1);
});
