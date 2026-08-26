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

export async function generateAppToken(userId: string, username: string): Promise<string> {
  return new SignJWT({ userId, username })
    .setProtectedHeader({ alg: 'HS256' })
    .setIssuedAt()
    .setIssuer(ISSUER)
    .setAudience(AUDIENCE)
    .setExpirationTime('7d')
    .sign(JWT_SECRET);
}

export async function verifyAppToken(token: string): Promise<AppTokenPayload | null> {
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