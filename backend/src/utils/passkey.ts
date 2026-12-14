// Passkey/WebAuthn utilities
import { randomBytes } from 'node:crypto';

export function generateChallenge(): string {
  return randomBytes(32).toString('base64url');
}

// Real WebAuthn verification (attestation/assertion signatures, origin, RP ID
// and a server-stored challenge) is not implemented yet; it needs a library
// such as @simplewebauthn/server. Until then every passkey is rejected, so the
// passkey endpoints fail closed instead of issuing a token for any credential.
// No screen in the app calls these endpoints today.
function passkeyVerificationNotImplemented(): boolean {
  return false;
}

export function verifyPasskeyRegistration(
  _credential: unknown,
  _challenge: string
): boolean {
  return passkeyVerificationNotImplemented();
}

export function verifyPasskeyAuthentication(
  _credential: unknown,
  _challenge: string,
  _storedCredential: unknown
): boolean {
  return passkeyVerificationNotImplemented();
}
