import { FastifyInstance } from 'fastify';
import { PrismaClient } from '@prisma/client';
import { z } from 'zod';
import { generateAppToken } from '../utils/jwt.js';

export function registerOAuthRoutes(fastify: FastifyInstance, prisma: PrismaClient) {
  // Exchange Google ID token for YouTube Music session
  fastify.post('/oauth/youtube/token', async (request, reply) => {
    const schema = z.object({
      google_id_token: z.string().min(1),
      google_access_token: z.string().min(1),
    });

    const { google_id_token, google_access_token } = schema.parse(request.body);

    // Verify Google ID token
    const googlePayload = await verifyGoogleIdToken(google_id_token);
    if (!googlePayload) {
      return reply.status(400).send({ error: 'Invalid Google ID token' });
    }

    const googleId = googlePayload.sub;
    const email = googlePayload.email;

    if (!googleId) {
      return reply.status(400).send({ error: 'Invalid Google token payload' });
    }

    // Find or create user
    let user = await prisma.appUser.findFirst({
      where: { email: email ?? undefined },
    });

    if (!user) {
      user = await prisma.appUser.create({
        data: {
          username: email?.split('@')[0] ?? googleId,
          email: email,
          passkeyCredential: null,
        },
      });
    }

    // Create YouTube Music session
    const ytmusicTokens = await createYoutubeMusicSession(google_access_token);

    // Upsert platform connection
    await prisma.platformConnection.upsert({
      where: {
        userId_platform: {
          userId: user.id,
          platform: 'YOUTUBE_MUSIC',
        },
      },
      create: {
        userId: user.id,
        platform: 'YOUTUBE_MUSIC',
        accessToken: ytmusicTokens.access_token,
        refreshToken: ytmusicTokens.refresh_token,
        expiresAt: new Date(Date.now() + ytmusicTokens.expires_in * 1000),
      },
      update: {
        accessToken: ytmusicTokens.access_token,
        refreshToken: ytmusicTokens.refresh_token,
        expiresAt: new Date(Date.now() + ytmusicTokens.expires_in * 1000),
      },
    });

    const appToken = await generateAppToken(user.id, user.username);

    return {
      access_token: appToken,
      refresh_token: ytmusicTokens.refresh_token,
      expires_in: ytmusicTokens.expires_in,
    };
  });

  // Refresh YouTube Music tokens
  fastify.post('/oauth/youtube/refresh', async (request, reply) => {
    const schema = z.object({
      refresh_token: z.string().min(1),
    });

    const { refresh_token } = schema.parse(request.body);

    const ytmusicTokens = await refreshYoutubeMusicToken(refresh_token);

    return {
      access_token: ytmusicTokens.access_token,
      refresh_token: ytmusicTokens.refresh_token,
      expires_in: ytmusicTokens.expires_in,
    };
  });

  // Disconnect YouTube Music
  fastify.post('/oauth/youtube/disconnect', async (request, reply) => {
    const schema = z.object({
      user_id: z.string(),
    });

    const { user_id } = schema.parse(request.body);

    await prisma.platformConnection.deleteMany({
      where: {
        userId: user_id,
        platform: 'YOUTUBE_MUSIC',
      },
    });

    return { success: true };
  });

  // Exchange Apple Music user token
  fastify.post('/oauth/apple/token', async (request, reply) => {
    const schema = z.object({
      user_token: z.string().min(1),
      developer_token: z.string().min(1),
    });

    const { user_token, developer_token } = schema.parse(request.body);

    // Verify developer token
    const developerPayload = await verifyAppleDeveloperToken(developer_token);
    if (!developerPayload) {
      return reply.status(400).send({ error: 'Invalid Apple developer token' });
    }

    // For demo, create a temporary user or find by email from MusicKit
    // In production, MusicKit JS provides user email
    let user = await prisma.appUser.findFirst({
      where: { email: developerPayload.email ?? undefined },
    });

    if (!user) {
      user = await prisma.appUser.create({
        data: {
          username: `apple_${Date.now()}`,
          email: developerPayload.email,
          passkeyCredential: null,
        },
      });
    }

    // Store Apple Music connection
    await prisma.platformConnection.upsert({
      where: {
        userId_platform: {
          userId: user.id,
          platform: 'APPLE_MUSIC',
        },
      },
      create: {
        userId: user.id,
        platform: 'APPLE_MUSIC',
        accessToken: user_token,
        refreshToken: null,
        expiresAt: new Date(Date.now() + 15552000 * 1000), // 180 days
      },
      update: {
        accessToken: user_token,
        expiresAt: new Date(Date.now() + 15552000 * 1000),
      },
    });

    const appToken = await generateAppToken(user.id, user.username);

    return {
      access_token: appToken,
      refresh_token: null,
      expires_in: 15552000,
    };
  });

  // Disconnect Apple Music
  fastify.post('/oauth/apple/disconnect', async (request, reply) => {
    const schema = z.object({
      user_id: z.string(),
    });

    const { user_id } = schema.parse(request.body);

    await prisma.platformConnection.deleteMany({
      where: {
        userId: user_id,
        platform: 'APPLE_MUSIC',
      },
    });

    return { success: true };
  });

  // Get all platform connection statuses
  fastify.get('/platforms/status', async (request, reply) => {
    const authHeader = request.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) {
      return reply.status(401).send({ error: 'Missing or invalid token' });
    }

    // `token` isn't decoded yet — this handler returns a hardcoded mock
    // regardless of who's asking, same as the comment below already says.
    // A previous version of this line called generateAppToken(user.id, ...)
    // with a `user` that was never defined anywhere in this function — dead,
    // non-compiling code, not a real per-user lookup that got removed.
    const token = authHeader.slice(7);

    // For demo, return mock status
    // In production, decode JWT and query PlatformConnection
    return {
      platforms: [
        { platform: 'SPOTIFY', connected: false },
        { platform: 'YOUTUBE_MUSIC', connected: false },
        { platform: 'APPLE_MUSIC', connected: false },
        { platform: 'JIO_SAAVN', connected: false },
      ],
    };
  });
}

// Helper: Verify Google ID token
async function verifyGoogleIdToken(idToken: string): Promise<any> {
  try {
    const response = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${idToken}`
    );
    // @types/node types Response.json() as Promise<unknown>, not any — this
    // function's own return type is already the same loose Promise<any> the
    // rest of this file uses for third-party API responses, so match that
    // rather than build out a real response interface here.
    const data = (await response.json()) as any;
    if (data.error) return null;
    return data;
  } catch {
    return null;
  }
}

// Helper: Verify Apple developer token
async function verifyAppleDeveloperToken(developerToken: string): Promise<any> {
  try {
    const parts = developerToken.split('.');
    if (parts.length !== 3) return null;
    const payload = JSON.parse(Buffer.from(parts[1], 'base64').toString());
    if (payload.exp * 1000 < Date.now()) return null;
    return payload;
  } catch {
    return null;
  }
}

// Helper: Create YouTube Music session
async function createYoutubeMusicSession(googleAccessToken: string) {
  // In production, use ytmusicapi or headless browser
  // For demo, return mock tokens
  return {
    access_token: `ytm_${Date.now()}`,
    refresh_token: `ytm_refresh_${Date.now()}`,
    expires_in: 3600,
  };
}

// Helper: Refresh YouTube Music token
async function refreshYoutubeMusicToken(refreshToken: string) {
  // In production, call YouTube Music refresh endpoint
  return {
    access_token: `ytm_${Date.now()}`,
    refresh_token: refreshToken,
    expires_in: 3600,
  };
}
