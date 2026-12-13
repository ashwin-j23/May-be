//! Donation webhooks: Patreon, GitHub Sponsors, Open Collective.

use axum::{Json, Router, body::Bytes, extract::State, http::HeaderMap, routing::post};
use chrono::{DateTime, Duration, NaiveDateTime};
use hmac::{Hmac, KeyInit, Mac};
use serde_json::{Value, json};
use subtle::ConstantTimeEq;

use super::users::{self, now};
use crate::{
    AppState,
    error::{ApiError, ApiResult},
    ids::new_id,
    tiers::{map_github_tier, map_patreon_tier, tier_for_amount_cents},
};

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/webhooks/patreon", post(patreon))
        .route("/webhooks/github", post(github))
        .route("/webhooks/opencollective", post(opencollective))
}

pub fn patreon_signature(secret: &str, body: &[u8]) -> String {
    let mut mac = Hmac::<md5::Md5>::new_from_slice(secret.as_bytes()).expect("any key length");
    mac.update(body);
    hex::encode(mac.finalize().into_bytes())
}

pub fn github_signature(secret: &str, body: &[u8]) -> String {
    let mut mac = Hmac::<sha2::Sha256>::new_from_slice(secret.as_bytes()).expect("any key length");
    mac.update(body);
    format!("sha256={}", hex::encode(mac.finalize().into_bytes()))
}

fn same(a: &str, b: &str) -> bool {
    a.len() == b.len() && bool::from(a.as_bytes().ct_eq(b.as_bytes()))
}

/// Checks the signature over the raw request bytes. (The TypeScript version
/// re-serialised the parsed JSON, which breaks as soon as the sender's
/// formatting differs from JSON.stringify's.)
fn verify(
    secret: Option<&String>,
    headers: &HeaderMap,
    header: &str,
    body: &Bytes,
    sign: fn(&str, &[u8]) -> String,
) -> ApiResult<Value> {
    // Fail closed: an unset secret must never verify.
    let secret = secret.ok_or_else(|| ApiError::Unavailable("Webhook not configured".into()))?;
    let given = headers
        .get(header)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    if given.is_empty() || !same(given, &sign(secret, body)) {
        return Err(ApiError::Unauthorized("Invalid signature".into()));
    }
    serde_json::from_slice(body).map_err(|e| ApiError::Validation(e.to_string()))
}

fn s<'a>(v: &'a Value, path: &[&str]) -> Option<&'a str> {
    path.iter()
        .try_fold(v, |v, k| v.get(k))
        .and_then(Value::as_str)
}

fn n(v: &Value, path: &[&str]) -> Option<i64> {
    path.iter()
        .try_fold(v, |v, k| v.get(k))
        .and_then(Value::as_i64)
}

/// A pledge stays active for 35 days after the last charge.
fn expiry_after(date: Option<&str>) -> Option<NaiveDateTime> {
    date.and_then(|d| DateTime::parse_from_rfc3339(d).ok())
        .map(|d| d.naive_utc() + Duration::days(35))
}

async fn record_donation(
    state: &AppState,
    user_id: &str,
    amount: i64,
    currency: &str,
    provider: &str,
    event_type: &str,
    data: &Value,
) -> ApiResult<()> {
    sqlx::query(
        r#"INSERT INTO donation_events (id, "userId", "amountCents", currency, provider, "eventType", metadata, "createdAt")
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8)"#,
    )
    .bind(new_id())
    .bind(user_id)
    .bind(amount as i32)
    .bind(currency)
    .bind(provider)
    .bind(event_type)
    .bind(data.to_string())
    .bind(now())
    .execute(&state.db)
    .await?;
    Ok(())
}

async fn find_or_create_by_email(
    state: &AppState,
    email: &str,
    username: &str,
) -> ApiResult<users::User> {
    Ok(match users::by_email(&state.db, email).await? {
        Some(u) => u,
        None => users::create(&state.db, username, Some(email), None).await?,
    })
}

async fn cancel(state: &AppState, user_id: &str) -> ApiResult<()> {
    users::upsert_supporter(&state.db, user_id, "free", false, None).await?;
    Ok(())
}

async fn patreon(
    State(state): State<AppState>,
    headers: HeaderMap,
    body: Bytes,
) -> ApiResult<Json<Value>> {
    let event = verify(
        state.config.patreon_webhook_secret.as_ref(),
        &headers,
        "x-patreon-signature",
        &body,
        patreon_signature,
    )?;
    let data = event.get("data").cloned().unwrap_or(Value::Null);
    let patron = s(&data, &["relationships", "patron", "data", "id"]);
    let email = s(&data, &["attributes", "email"]);
    if let (Some(patron), Some(email)) = (patron, email) {
        match s(&event, &["type"]) {
            Some("pledge_created" | "pledge_updated") => {
                let tier = map_patreon_tier(s(&data, &["relationships", "reward", "data", "id"]));
                let user =
                    find_or_create_by_email(&state, email, &format!("patreon_{patron}")).await?;
                let expires = expiry_after(s(&data, &["attributes", "last_charge_date"]));
                users::upsert_supporter(&state.db, &user.id, tier, true, expires).await?;
                let amount = n(&data, &["attributes", "amount_cents"]).unwrap_or(0);
                let currency = s(&data, &["attributes", "currency"]).unwrap_or("USD");
                record_donation(
                    &state,
                    &user.id,
                    amount,
                    currency,
                    "patreon",
                    "subscription_created",
                    &data,
                )
                .await?;
            }
            Some("pledge_deleted") => {
                if let Some(user) = users::by_email(&state.db, email).await? {
                    cancel(&state, &user.id).await?;
                    record_donation(
                        &state,
                        &user.id,
                        0,
                        "USD",
                        "patreon",
                        "subscription_cancelled",
                        &data,
                    )
                    .await?;
                }
            }
            _ => {}
        }
    }
    Ok(Json(json!({ "received": true })))
}

async fn github(
    State(state): State<AppState>,
    headers: HeaderMap,
    body: Bytes,
) -> ApiResult<Json<Value>> {
    let event = verify(
        state.config.github_webhook_secret.as_ref(),
        &headers,
        "x-hub-signature-256",
        &body,
        github_signature,
    )?;
    let sp = event.get("sponsorship").cloned().unwrap_or(Value::Null);
    if let Some(login) = s(&sp, &["sponsor", "login"]) {
        match s(&event, &["action"]) {
            Some("created" | "changed") => {
                let tier = map_github_tier(s(&sp, &["tier", "name"]));
                let user = match users::by_username(&state.db, login).await? {
                    Some(u) => u,
                    None => {
                        users::create(
                            &state.db,
                            login,
                            Some(&format!("{login}@github.local")),
                            None,
                        )
                        .await?
                    }
                };
                let expires = expiry_after(
                    s(&sp, &["tier", "created_at"]).or(s(&sp, &["tier", "createdAt"])),
                );
                users::upsert_supporter(&state.db, &user.id, tier, true, expires).await?;
                let amount = n(&sp, &["tier", "monthly_price_in_cents"])
                    .or(n(&sp, &["tier", "monthlyPriceInCents"]))
                    .unwrap_or(0);
                record_donation(
                    &state,
                    &user.id,
                    amount,
                    "USD",
                    "github",
                    "subscription_created",
                    &sp,
                )
                .await?;
            }
            Some("cancelled") => {
                if let Some(user) = users::by_username(&state.db, login).await? {
                    cancel(&state, &user.id).await?;
                    record_donation(
                        &state,
                        &user.id,
                        0,
                        "USD",
                        "github",
                        "subscription_cancelled",
                        &sp,
                    )
                    .await?;
                }
            }
            _ => {}
        }
    }
    Ok(Json(json!({ "received": true })))
}

/// UNVERIFIED, as before: Open Collective's signing scheme still needs to be
/// confirmed from their docs before this can check anything. Anyone who
/// finds the URL can post a fake order.
async fn opencollective(
    State(state): State<AppState>,
    Json(event): Json<Value>,
) -> ApiResult<Json<Value>> {
    if matches!(
        s(&event, &["type"]),
        Some("ORDER_CREATED" | "ORDER_UPDATED")
    ) {
        let data = event.get("data").cloned().unwrap_or(Value::Null);
        let slug = s(&data, &["fromAccount", "slug"]);
        if let Some(email) = s(&data, &["fromAccount", "email"]).or(slug) {
            let amount = n(&data, &["totalAmount", "valueInCents"]).unwrap_or(0);
            let tier = tier_for_amount_cents(amount);
            let username = format!(
                "oc_{}",
                slug.map(str::to_string)
                    .unwrap_or_else(|| chrono::Utc::now().timestamp_millis().to_string())
            );
            let user = find_or_create_by_email(&state, email, &username).await?;
            if tier != "free" {
                let expires = Some(now() + Duration::days(30));
                users::upsert_supporter(&state.db, &user.id, tier, true, expires).await?;
            }
            let currency = s(&data, &["totalAmount", "currency"]).unwrap_or("USD");
            record_donation(
                &state,
                &user.id,
                amount,
                currency,
                "opencollective",
                "donation",
                &data,
            )
            .await?;
        }
    }
    Ok(Json(json!({ "received": true })))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn github_signature_matches_known_vector() {
        // From GitHub's "Validating webhook deliveries" docs.
        assert_eq!(
            github_signature("It's a Secret to Everybody", b"Hello, World!"),
            "sha256=757107ea0eb2509fc211221cce984b8a37570b6d7586c22c46f4379c8b043e17"
        );
    }

    #[test]
    fn constant_time_compare() {
        assert!(same("abc", "abc"));
        assert!(!same("abc", "abd"));
        assert!(!same("abc", "abcd"));
    }
}
