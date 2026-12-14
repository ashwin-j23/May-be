//! Passkey (WebAuthn) helpers.
//!
//! Real WebAuthn verification (attestation/assertion signatures, origin,
//! relying-party id and a server-stored challenge) is not implemented yet;
//! it needs a library such as `webauthn-rs` plus an RP id and origin the app
//! doesn't send. Until then every passkey is rejected, so the passkey
//! endpoints fail closed instead of issuing a token for any credential.
//! No screen in the app calls these endpoints today.

use base64::Engine;
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use serde_json::Value;

pub fn generate_challenge() -> String {
    let bytes: [u8; 32] = rand::random();
    URL_SAFE_NO_PAD.encode(bytes)
}

pub fn verify_registration(_credential: &Value, _challenge: &str) -> bool {
    false
}

pub fn verify_authentication(_credential: &Value, _challenge: &str, _stored: &Value) -> bool {
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    use serde_json::json;

    #[test]
    fn challenge_is_32_random_bytes() {
        let c = generate_challenge();
        assert_eq!(URL_SAFE_NO_PAD.decode(&c).unwrap().len(), 32);
        assert_ne!(c, generate_challenge());
    }

    #[test]
    fn every_passkey_is_rejected_until_webauthn_exists() {
        let cred = json!({ "id": "cred" });
        let c = generate_challenge();
        assert!(!verify_registration(&cred, &c));
        assert!(!verify_authentication(&cred, &c, &cred));
    }
}
