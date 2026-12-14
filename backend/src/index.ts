import Fastify from 'fastify';
import cors from '@fastify/cors';
import rateLimit from '@fastify/rate-limit';
import websocket from '@fastify/websocket';
import { PrismaClient } from '@prisma/client';
import { registerAuthRoutes } from './routes/auth.js';
import { registerSupporterRoutes } from './routes/supporter.js';
import { registerWebhookRoutes } from './routes/webhooks.js';
import { registerAnalyticsRoutes } from './routes/analytics.js';
import { registerOAuthRoutes } from './routes/oauth.js';
import { registerGroupRoutes } from './routes/group.js';
import { MAX_MESSAGE_BYTES } from './group/protocol.js';

const fastify = Fastify({
  logger: {
    level: process.env.LOG_LEVEL || 'info',
  },
});

const prisma = new PrismaClient();

async function main(): Promise<void> {
  // Register plugins
  await fastify.register(cors, {
    origin: true,
    credentials: true,
  });

  await fastify.register(rateLimit, {
    max: 100,
    timeWindow: '1 minute',
  });

  await fastify.register(websocket, {
    options: { maxPayload: MAX_MESSAGE_BYTES },
  });

  // Health check
  fastify.get('/health', () => ({
    status: 'ok',
    timestamp: Date.now(),
    version: '1.0.0',
  }));

  // Register routes
  registerAuthRoutes(fastify, prisma);
  registerSupporterRoutes(fastify, prisma);
  registerWebhookRoutes(fastify, prisma);
  registerAnalyticsRoutes(fastify, prisma);
  registerOAuthRoutes(fastify, prisma);
  registerGroupRoutes(fastify);

  // Global error handler
  fastify.setErrorHandler((error, request, reply) => {
    fastify.log.error(error);
    
    if (error.validation) {
      return reply.status(400).send({
        error: 'Validation Error',
        message: error.message,
        details: error.validation,
      });
    }

    return reply.status(500).send({
      error: 'Internal Server Error',
      message: process.env.NODE_ENV === 'production' 
        ? 'An unexpected error occurred' 
        : error.message,
    });
  });

  // 404 handler
  fastify.setNotFoundHandler((request, reply) => {
    return reply.status(404).send({
      error: 'Not Found',
      message: `Route ${request.method} ${request.url} not found`,
    });
  });

  const start = async () => {
    try {
      await fastify.listen({
        port: Number.parseInt(process.env.PORT || '3000', 10),
        host: process.env.HOST || '0.0.0.0',
      });
      console.log(`Server listening on port ${process.env.PORT || 3000}`);
    } catch (err) {
      fastify.log.error(err);
      process.exit(1);
    }
  };

  await start();
}

main().catch((err) => {
  fastify.log.error(err);
  process.exit(1);
});