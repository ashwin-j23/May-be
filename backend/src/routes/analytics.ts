import { FastifyInstance } from 'fastify';
import { PrismaClient } from '@prisma/client';
import { z } from 'zod';

export function registerAnalyticsRoutes(fastify: FastifyInstance, prisma: PrismaClient) {
  // Track event (public, no auth required for anonymous analytics)
  fastify.post('/analytics/track', async (request, reply) => {
    const schema = z.object({
      eventName: z.string().min(1).max(100),
      properties: z.record(z.any()).optional(),
      userId: z.string().optional(),
      sessionId: z.string().optional(),
    });

    const { eventName, properties, userId, sessionId } = schema.parse(request.body);

    // In production, this would be queued for batch processing
    await prisma.analyticsEvent.create({
      data: {
        eventName,
        properties: properties ? JSON.stringify(properties) : null,
        userId,
        sessionId,
      },
    });

    return { success: true };
  });

  // Batch track events
  fastify.post('/analytics/track/batch', async (request, reply) => {
    const schema = z.object({
      events: z.array(z.object({
        eventName: z.string().min(1).max(100),
        properties: z.record(z.any()).optional(),
        userId: z.string().optional(),
        sessionId: z.string().optional(),
        timestamp: z.number().optional(),
      })).max(100),
    });

    const { events } = schema.parse(request.body);

    await prisma.analyticsEvent.createMany({
      data: events.map(e => ({
        eventName: e.eventName,
        properties: e.properties ? JSON.stringify(e.properties) : null,
        userId: e.userId,
        sessionId: e.sessionId,
        timestamp: e.timestamp ? new Date(e.timestamp) : new Date(),
      })),
    });

    return { success: true, count: events.length };
  });

  // Get analytics summary (admin only - would need auth in production)
  fastify.get('/analytics/summary', async (request, reply) => {
    const now = new Date();
    const dayAgo = new Date(now.getTime() - 24 * 60 * 60 * 1000);
    const weekAgo = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
    const monthAgo = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);

    const [totalEvents, dailyEvents, weeklyEvents, monthlyEvents, topEvents, activeUsers] = await Promise.all([
      prisma.analyticsEvent.count(),
      prisma.analyticsEvent.count({ where: { timestamp: { gte: dayAgo } } }),
      prisma.analyticsEvent.count({ where: { timestamp: { gte: weekAgo } } }),
      prisma.analyticsEvent.count({ where: { timestamp: { gte: monthAgo } } }),
      prisma.analyticsEvent.groupBy({
        by: ['eventName'],
        _count: { eventName: true },
        orderBy: { _count: { eventName: 'desc' } },
        take: 10,
      }),
      prisma.analyticsEvent.groupBy({
        by: ['userId'],
        where: { userId: { not: null }, timestamp: { gte: dayAgo } },
        _count: { userId: true },
      }),
    ]);

    return {
      totalEvents,
      dailyEvents,
      weeklyEvents,
      monthlyEvents,
      topEvents: topEvents.map(e => ({ event: e.eventName, count: e._count.eventName })),
      dailyActiveUsers: activeUsers.length,
    };
  });
}