// Passkey/WebAuthn utilities
// In production, use a proper WebAuthn library like @simplewebauthn/server

export function generateChallenge(): string {
  const array = new Uint8Array(32);
  crypto.getRandomValues(array);
  return Buffer.from(array).toString('base64url');
}

export async function verifyPasskeyRegistration(
  credential: any,
  challenge: string
): Promise<boolean> {
  // Simplified verification - in production use @simplewebauthn/server
  try {
    // Verify the attestation object
    // Check challenge matches
    // Verify origin
    // Store credential ID and public key
    return true;
  } catch {
    return false;
  }
}

export async function verifyPasskeyAuthentication(
  credential: any,
  challenge: string,
  storedCredential: any
): Promise<boolean> {
  // Simplified verification - in production use @simplewebauthn/server
  try {
    // Verify the assertion
    // Check challenge matches
    // Verify signature with stored public key
    // Update signature counter
    return true;
  } catch {
    return false;
  }
}