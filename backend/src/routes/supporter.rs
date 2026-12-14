//! Supporter tiers and the signed-in user's supporter status.

use axum::{
    Json, Router,
    extract::State,
    routing::{get, post},
};
use serde::Deserialize;
use serde_json::{Value, json};

use super::users;
use crate::{
    AppState,
    error::ApiResult,
    extract::{AuthUser, ValidJson, Validate},
    tiers::benefits_for_tier,
};

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/supporter/status", get(status))
        .route("/supporter/tiers", get(tiers))
        .route("/supporter/checkout", post(checkout))
}

/// The old TypeScript route forgot to `await` token verification, so any
/// Bearer string was accepted. `AuthUser` really checks the token now.
async fn status(
    State(state): State<AppState>,
    AuthUser(claims): AuthUser,
) -> ApiResult<Json<Value>> {
    let s = users::supporter(&state.db, &claims.user_id).await?;
    let tier = s
        .as_ref()
        .map(|s| s.tier.clone())
        .unwrap_or_else(|| "free".into());
    let active = s.as_ref().map(|s| s.active).unwrap_or(false);
    Ok(Json(json!({
        "tier": tier,
        "active": active,
        "expiresAt": s.and_then(|s| s.expires_at).map(|d| d.and_utc().to_rfc3339()),
        "benefits": benefits_for_tier(&tier, active),
    })))
}

async fn tiers() -> Json<Value> {
    Json(json!({
        "tiers": [
            { "id": "free", "name": "Free", "price": 0, "benefits": benefits_for_tier("free", true) },
            { "id": "supporter", "name": "Supporter", "price": 300, "interval": "month",
              "benefits": benefits_for_tier("supporter", true) },
            { "id": "patron", "name": "Patron", "price": 1000, "interval": "month",
              "benefits": benefits_for_tier("patron", true) },
        ]
    }))
}

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
enum PaidTier {
    Supporter,
    Patron,
}

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
enum Provider {
    Stripe,
    Paddle,
    Patreon,
}

#[derive(Deserialize)]
struct CheckoutBody {
    tier: PaidTier,
    #[allow(dead_code)]
    provider: Provider,
}
impl Validate for CheckoutBody {}

/// Placeholder until a payment provider is wired in, same as before.
async fn checkout(
    AuthUser(claims): AuthUser,
    ValidJson(body): ValidJson<CheckoutBody>,
) -> Json<Value> {
    let tier = match body.tier {
        PaidTier::Supporter => "supporter",
        PaidTier::Patron => "patron",
    };
    Json(json!({
        "checkoutUrl": format!("https://payment-provider.com/checkout?user={}&tier={tier}", claims.user_id),
        "sessionId": format!("session_{}", chrono::Utc::now().timestamp_millis()),
    }))
}
