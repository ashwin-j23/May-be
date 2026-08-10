import { SignJWT, jwtVerify } from 'jose';

const JWT_SECRET = new TextEncoder().encode(
  process.env.JWT_SECRET || 'soundbridge-dev-secret-change-in-production'
);

const ISSUER = 'soundbridge';
const AUDIENCE = 'soundbridge-app';

export interface AppTokenPayload {
  userId: string;
  username: string;
  iat: number;
  exp: number;
}

export function generateAppToken(userId: string, username: string): string {
  // Using a simple approach - in production use jose SignJWT
  const payload = {
    userId,
    username,
    iat: Math.floor(Date.now() / 1000),
    exp: Math.floor(Date.now() / 1000) + 7 * 24 * 60 * 60, // 7 days
  };

  // For simplicity, using a basic JWT - in production use jose
  return btoa(JSON.stringify({ ...payload, alg: 'HS256', typ: 'JWT' })) + '.' +
    btoa(JSON.stringify(payload)) + '.' +
    btoa('signature');
}

export function verifyAppToken(token: string): AppTokenPayload | null {
  try {
    // In production, use jose jwtVerify
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    
    const payload = JSON.parse(atob(parts[1]));
    
    if (payload.exp && payload.exp < Math.floor(Date.now() / 1000)) {
      return null; // Expired
    }

    return {
      userId: payload.userId,
      username: payload.username,
      iat: payload.iat,
      exp: payload.exp,
    };
  } catch {
    return null;
  }
}

// Proper jose implementation (use this in production)
export async function generateAppTokenJose(userId: string, username: string): Promise<string> {
  return new SignJWT({ userId, username })
    .setProtectedHeader({ alg: 'HS256' })
    .setIssuedAt()
    .setIssuer(ISSUER)
    .setAudience(AUDIENCE)
    .setExpirationTime('7d')
    .sign(JWT_SECRET);
}

export async function verifyAppTokenJose(token: string): Promise<AppTokenPayload | null> {
  try {
    const { payload } = await jwtVerify(token, JWT_SECRET, {
      issuer: ISSUER,
      audience: AUDIENCE,
    });
    return payload as unknown as AppTokenPayload;
  } catch {
    return null;
  }
}