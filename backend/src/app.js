import express from 'express';
import compression from 'compression';
import morgan from 'morgan';
import path from 'node:path';
import { env } from './config/env.js';
import logger from './config/logger.js';
import v1Routes from './routes/v1/index.js';
import { securityHeaders, corsMiddleware, sanitize, apiLimiter } from './middleware/security.js';
import { notFoundHandler, errorHandler } from './middleware/errorHandler.js';

export const createApp = () => {
  const app = express();

  app.set('trust proxy', 1);
  app.disable('x-powered-by');

  // Security & platform middleware
  app.use(securityHeaders);
  app.use(corsMiddleware);
  app.use(compression());
  app.use(express.json({ limit: '1mb' }));
  app.use(express.urlencoded({ extended: true, limit: '1mb' }));
  app.use(sanitize);

  // Request logging (skipped in tests)
  if (!env.isTest) {
    app.use(morgan(env.isProduction ? 'combined' : 'dev', {
      stream: { write: (msg) => logger.http?.(msg.trim()) ?? logger.info(msg.trim()) },
      skip: (req) => req.path === '/health',
    }));
  }

  // Static serving for uploaded images
  app.use('/uploads', express.static(path.resolve(env.uploads.dir), { maxAge: '7d', immutable: true }));

  // Health & readiness
  app.get('/health', (_req, res) => res.json({ status: 'ok', service: 'electromart-api', time: new Date().toISOString() }));

  // Versioned API
  app.use(env.apiPrefix, apiLimiter, v1Routes);

  // 404 + centralized error handling
  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
};

export default createApp;
