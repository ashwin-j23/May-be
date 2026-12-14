use chrono::Utc;
use jsonwebtoken::{Algorithm, DecodingKey, EncodingKey, Header, Validation, decode, encode};
use serde::{Deserialize, Serialize};

pub const ISSUER: &str = "soundbridge";
pub const AUDIENCE: &str = "soundbridge-app";
const TTL_SECONDS: i64 = 7 * 24 * 60 * 60;

/// Claims of the app's own session token. Field names match the old
/// TypeScript backend so tokens issued before the rewrite still verify.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct AppClaims {
    pub user_id: String,
    pub username: String,
    pub iat: i64,
    pub exp: i64,
    pub iss: String,
    pub aud: String,
}

pub fn generate_app_token(secret: &str, user_id: &str, username: &str) -> String {
    let now = Utc::now().timestamp();
    let claims = AppClaims {
        user_id: user_id.to_string(),
        username: username.to_string(),
        iat: now,
        exp: now + TTL_SECONDS,
        iss: ISSUER.into(),
        aud: AUDIENCE.into(),
    };
    encode(
        &Header::new(Algorithm::HS256),
        &claims,
        &EncodingKey::from_secret(secret.as_bytes()).expect("HMAC key"),
    )
    .expect("HS256 signing cannot fail")
}

pub fn verify_app_token(secret: &str, token: &str) -> Option<AppClaims> {
    let mut validation = Validation::new(Algorithm::HS256);
    validation.set_issuer(&[ISSUER]);
    validation.set_audience(&[AUDIENCE]);
    decode::<AppClaims>(
        token,
        &DecodingKey::from_secret(secret.as_bytes()).ok()?,
        &validation,
    )
    .ok()
    .map(|d| d.claims)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn round_trip() {
        let t = generate_app_token("s", "u1", "aj");
        let c = verify_app_token("s", &t).unwrap();
        assert_eq!(c.user_id, "u1");
        assert_eq!(c.username, "aj");
        assert_eq!(c.exp - c.iat, TTL_SECONDS);
    }

    #[test]
    fn wrong_secret_rejected() {
        let t = generate_app_token("s", "u1", "aj");
        assert!(verify_app_token("other", &t).is_none());
    }

    #[test]
    fn garbage_rejected() {
        assert!(verify_app_token("s", "not.a.jwt").is_none());
    }

    #[test]
    fn expired_rejected() {
        let past = Utc::now().timestamp() - 10 * TTL_SECONDS;
        let claims = AppClaims {
            user_id: "u".into(),
            username: "n".into(),
            iat: past,
            exp: past + 60,
            iss: ISSUER.into(),
            aud: AUDIENCE.into(),
        };
        let t = encode(
            &Header::default(),
            &claims,
            &EncodingKey::from_secret(b"s").unwrap(),
        )
        .unwrap();
        assert!(verify_app_token("s", &t).is_none());
    }
}
