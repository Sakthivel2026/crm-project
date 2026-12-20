import { Request, Response, Router } from 'express';
import { checkDatabaseConnection } from '../config/prisma';

const healthRouter = Router();

healthRouter.get('/health', async (_req: Request, res: Response) => {
  const dbConnected = await checkDatabaseConnection();

  res.status(dbConnected ? 200 : 503).json({
    success: dbConnected,
    service: 'crm-backend',
    status: dbConnected ? 'healthy' : 'degraded',
    database: dbConnected ? 'connected' : 'disconnected',
    timestamp: new Date().toISOString(),
  });
});

export { healthRouter };
