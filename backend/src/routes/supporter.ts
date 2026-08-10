import { FastifyInstance } from 'fastify';
import { PrismaClient } from '@prisma/client';
import { z } from 'zod';

export function registerSupporterRoutes(fastify: FastifyInstance, prisma: PrismaClient) {
  // Get supporter status
  fastify.get('/supporter/status', {
    preHandler: async (request, reply) => {
      const authHeader = request.headers.authorization;
      if (!authHeader?.startsWith('Bearer ')) {
        return reply.status(401).send({ error: 'Missing or invalid token' });
      }

      const token = authHeader.slice(7);
      const payload = verifyAppToken(token);
      
      if (!payload) {
        return reply.status(401).send({ error: 'Invalid or expired token' });
      }

      (request as any).user = payload;
    },
  }, async (request, reply) => {
    const userId = (request as any).user.userId;

    const status = await prisma.supporterStatus.findUnique({
      where: { userId },
    });

    const benefits = getBenefitsForTier(status?.tier || 'free', status?.active || false);

    return {
      tier: status?.tier || 'free',
      active: status?.active || false,
      expiresAt: status?.expiresAt,
      benefits,
    };
  });

  // Get available tiers
  fastify.get('/supporter/tiers', async () => {
    return {
      tiers: [
        {
          id: 'free',
          name: 'Free',
          price: 0,
          benefits: getBenefitsForTier('free', true),
        },
        {
          id: 'supporter',
          name: 'Supporter',
          price: 300, // $3.00 in cents
          interval: 'month',
          benefits: getBenefitsForTier('supporter', true),
        },
        {
          id: 'patron',
          name: 'Patron',
          price: 1000, // $10.00 in cents
          interval: 'month',
          benefits: getBenefitsForTier('patron', true),
        },
      ],
    };
  });

  // Create checkout session (for Stripe/Paddle/etc integration)
  fastify.post('/supporter/checkout', {
    preHandler: async (request, reply) => {
      const authHeader = request.headers.authorization;
      if (!authHeader?.startsWith('Bearer ')) {
        return reply.status(401).send({ error: 'Missing or invalid token' });
      }

      const token = authHeader.slice(7);
      const payload = verifyAppToken(token);
      
      if (!payload) {
        return reply.status(401).send({ error: 'Invalid or expired token' });
      }

      (request as any).user = payload;
    },
  }, async (request, reply) => {
    const schema = z.object({
      tier: z.enum(['supporter', 'patron']),
      provider: z.enum(['stripe', 'paddle', 'patreon']),
    });

    const { tier, provider } = schema.parse(request.body);
    const userId = (request as any).user.userId;

    // In a real implementation, this would create a checkout session
    // with the payment provider and return a session URL
    return {
      checkoutUrl: `https://payment-provider.com/checkout?user=${userId}&tier=${tier}`,
      sessionId: 'session_' + Date.now(),
    };
  });
}

function getBenefitsForTier(tier: string, active: boolean): string[] {
  if (!active && tier !== 'free') return getBenefitsForTier('free', true);

  switch (tier) {
    case 'patron':
      return [
        'unlimited_storage',
        'custom_themes',
        'early_access',
        'developer_chat',
        'credits_name',
        'priority_support',
        'exclusive_visualizers',
      ];
    case 'supporter':
      return [
        'fifty_gb_storage',
        'exclusive_themes',
        'beta_access',
        'supporter_badge',
        'priority_support',
      ];
    default:
      return [
        'basic_streaming',
        'offline_downloads_10gb',
        'adaptive_theming',
      ];
  }
}

// Need to import verifyAppToken
import { verifyAppToken } from '../utils/jwt.js';