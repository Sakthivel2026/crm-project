import cors from 'cors';
import express, { Express } from 'express';
import { env } from './config/env';
import { errorHandler } from './middleware/errorHandler';
import { notFoundHandler } from './middleware/notFoundHandler';
import { ApiRouterOptions, createApiV1Router } from './routes';

export function createApp(options: ApiRouterOptions = {}): Express {
  const app = express();

  app.use(
    cors({
      origin: env.corsOrigin,
      credentials: env.corsOrigin !== '*',
    })
  );
  app.use(express.json({ limit: '10mb' }));
  app.use(express.urlencoded({ extended: true }));

  app.use('/api/v1', createApiV1Router(options));

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}
