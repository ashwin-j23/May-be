//! Passkey (WebAuthn) helpers.
//!
//! The TypeScript backend accepted every credential without checking it.
//! This port keeps that contract for now but at least rejects a missing
//! credential and a challenge that isn't one we could have issued.
//! Real attestation/assertion checks (e.g. the `webauthn-rs` crate) still
//! need a relying-party id and origin, which the app doesn't send yet.

use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use serde_json::Value;

pub fn generate_challenge() -> String {
    let bytes: [u8; 32] = rand::random();
    URL_SAFE_NO_PAD.encode(bytes)
}

fn plausible_challenge(challenge: &str) -> bool {
    URL_SAFE_NO_PAD
        .decode(challenge)
        .map(|b| b.len() == 32)
        .unwrap_or(false)
}

pub fn verify_registration(credential: &Value, challenge: &str) -> bool {
    !credential.is_null() && plausible_challenge(challenge)
}

pub fn verify_authentication(credential: &Value, challenge: &str, _stored: &Value) -> bool {
    !credential.is_null() && plausible_challenge(challenge)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn challenge_is_32_bytes() {
        let c = generate_challenge();
        assert!(plausible_challenge(&c));
        assert_ne!(c, generate_challenge());
    }

    #[test]
    fn rejects_null_credential() {
        assert!(!verify_registration(&Value::Null, &generate_challenge()));
    }
}
