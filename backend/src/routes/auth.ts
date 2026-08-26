import { FastifyInstance } from 'fastify';
import { PrismaClient } from '@prisma/client';
import { z } from 'zod';
import { generateChallenge, verifyPasskeyRegistration, verifyPasskeyAuthentication } from '../utils/passkey.js';
import { generateAppToken, verifyAppToken } from '../utils/jwt.js';

export function registerAuthRoutes(fastify: FastifyInstance, prisma: PrismaClient) {
  // Passkey registration - start
  fastify.post('/auth/register/start', async (request, reply) => {
    const schema = z.object({
      username: z.string().min(3).max(32),
    });

    const { username } = schema.parse(request.body);

    // Check if user exists
    const existing = await prisma.appUser.findUnique({
      where: { username },
    });

    if (existing) {
      return reply.status(400).send({ error: 'Username already taken' });
    }

    const challenge = generateChallenge();
    
    // Store challenge temporarily (in production, use Redis with TTL)
    // For now, we'll return it and expect client to send it back
    return {
      challenge,
      userId: null, // Will be created on completion
    };
  });

  // Passkey registration - complete
  fastify.post('/auth/register/complete', async (request, reply) => {
    const schema = z.object({
      username: z.string().min(3).max(32),
      credential: z.any(), // Passkey credential
      challenge: z.string(),
    });

    const { username, credential, challenge } = schema.parse(request.body);

    // Verify the passkey registration
    const verified = await verifyPasskeyRegistration(credential, challenge);
    
    if (!verified) {
      return reply.status(400).send({ error: 'Invalid passkey registration' });
    }

    // Create user with passkey credential
    const user = await prisma.appUser.create({
      data: {
        username,
        passkeyCredential: JSON.stringify(credential),
      },
    });

    // Generate app token
    const token = await generateAppToken(user.id, user.username);

    return {
      token,
      user: {
        id: user.id,
        username: user.username,
      },
    };
  });

  // Passkey authentication - start
  fastify.post('/auth/login/start', async (request, reply) => {
    const schema = z.object({
      username: z.string(),
    });

    const { username } = schema.parse(request.body);

    const user = await prisma.appUser.findUnique({
      where: { username },
    });

    if (!user || !user.passkeyCredential) {
      return reply.status(400).send({ error: 'User not found or no passkey registered' });
    }

    const challenge = generateChallenge();
    return { challenge };
  });

  // Passkey authentication - complete
  fastify.post('/auth/login/complete', async (request, reply) => {
    const schema = z.object({
      username: z.string(),
      credential: z.any(),
      challenge: z.string(),
    });

    const { username, credential, challenge } = schema.parse(request.body);

    const user = await prisma.appUser.findUnique({
      where: { username },
    });

    if (!user || !user.passkeyCredential) {
      return reply.status(400).send({ error: 'User not found' });
    }

    const verified = await verifyPasskeyAuthentication(
      credential,
      challenge,
      JSON.parse(user.passkeyCredential)
    );

    if (!verified) {
      return reply.status(401).send({ error: 'Invalid passkey authentication' });
    }

    const token = await generateAppToken(user.id, user.username);

    return {
      token,
      user: {
        id: user.id,
        username: user.username,
      },
    };
  });

  // Token refresh / verification
  fastify.post('/auth/verify', {
    preHandler: async (request, reply) => {
      const authHeader = request.headers.authorization;
      if (!authHeader?.startsWith('Bearer ')) {
        return reply.status(401).send({ error: 'Missing or invalid token' });
      }

      const token = authHeader.slice(7);
      const payload = await verifyAppToken(token);
      
      if (!payload) {
        return reply.status(401).send({ error: 'Invalid or expired token' });
      }

      (request as any).user = payload;
    },
  }, async (request, reply) => {
    const user = await prisma.appUser.findUnique({
      where: { id: (request as any).user.userId },
      include: { supporter: true },
    });

    if (!user) {
      return reply.status(404).send({ error: 'User not found' });
    }

    return {
      user: {
        id: user.id,
        username: user.username,
        supporter: user.supporter ? {
          tier: user.supporter.tier,
          active: user.supporter.active,
          benefits: user.supporter.benefits,
        } : null,
      },
    };
  });
}