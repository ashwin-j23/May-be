//! Music-service sign-in hand-off (YouTube Music, Apple Music) and status.

use axum::{
    Json, Router,
    extract::State,
    routing::{get, post},
};
use base64::Engine;
use base64::engine::general_purpose::{STANDARD, URL_SAFE_NO_PAD};
use chrono::{Duration, Utc};
use serde::Deserialize;
use serde_json::{Value, json};

use super::users::{self, now};
use crate::{
    AppState,
    error::{ApiError, ApiResult},
    extract::{AuthUser, ValidJson, Validate, check_len},
    ids::new_id,
    jwt::generate_app_token,
};

pub const PLATFORMS: [&str; 4] = ["SPOTIFY", "YOUTUBE_MUSIC", "APPLE_MUSIC", "JIO_SAAVN"];
const APPLE_TOKEN_SECONDS: i64 = 15_552_000; // 180 days

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/oauth/youtube/token", post(youtube_token))
        .route("/oauth/youtube/refresh", post(youtube_refresh))
        .route("/oauth/youtube/disconnect", post(youtube_disconnect))
        .route("/oauth/apple/token", post(apple_token))
        .route("/oauth/apple/disconnect", post(apple_disconnect))
        .route("/platforms/status", get(platforms_status))
}

#[derive(Deserialize)]
struct YoutubeToken {
    google_id_token: String,
    google_access_token: String,
}
impl Validate for YoutubeToken {
    fn validate(&self) -> Result<(), String> {
        check_len("google_id_token", &self.google_id_token, 1, 8192)?;
        check_len("google_access_token", &self.google_access_token, 1, 8192)
    }
}

#[derive(Deserialize)]
struct Refresh {
    refresh_token: String,
}
impl Validate for Refresh {
    fn validate(&self) -> Result<(), String> {
        check_len("refresh_token", &self.refresh_token, 1, 8192)
    }
}

#[derive(Deserialize)]
struct Disconnect {
    user_id: String,
}
impl Validate for Disconnect {}

#[derive(Deserialize)]
struct AppleToken {
    user_token: String,
    developer_token: String,
}
impl Validate for AppleToken {
    fn validate(&self) -> Result<(), String> {
        check_len("user_token", &self.user_token, 1, 8192)?;
        check_len("developer_token", &self.developer_token, 1, 8192)
    }
}

/// Session tokens for YouTube Music. Still mock values, as in the
/// TypeScript backend: there is no official YouTube Music API to call.
struct YtTokens {
    access_token: String,
    refresh_token: String,
    expires_in: i64,
}

fn youtube_session(refresh: Option<&str>) -> YtTokens {
    let ms = Utc::now().timestamp_millis();
    YtTokens {
        access_token: format!("ytm_{ms}"),
        refresh_token: refresh
            .map(str::to_string)
            .unwrap_or_else(|| format!("ytm_refresh_{ms}")),
        expires_in: 3600,
    }
}

async fn verify_google_id_token(state: &AppState, id_token: &str) -> Option<Value> {
    let res = state
        .http
        .get("https://oauth2.googleapis.com/tokeninfo")
        .query(&[("id_token", id_token)])
        .send()
        .await
        .ok()?;
    let data: Value = res.json().await.ok()?;
    if data.get("error").is_some() {
        None
    } else {
        Some(data)
    }
}

/// Reads the payload of an Apple developer token and checks it hasn't expired.
/// The signature is not checked (Apple's key is the app's own private key).
pub fn decode_apple_developer_token(token: &str) -> Option<Value> {
    let parts: Vec<&str> = token.split('.').collect();
    if parts.len() != 3 {
        return None;
    }
    let raw = URL_SAFE_NO_PAD
        .decode(parts[1].trim_end_matches('='))
        .or_else(|_| STANDARD.decode(parts[1]))
        .ok()?;
    let payload: Value = serde_json::from_slice(&raw).ok()?;
    let exp = payload.get("exp")?.as_i64()?;
    (exp > Utc::now().timestamp()).then_some(payload)
}

async fn upsert_connection(
    state: &AppState,
    user_id: &str,
    platform: &str,
    access: &str,
    refresh: Option<&str>,
    expires_in: i64,
) -> ApiResult<()> {
    let ts = now();
    sqlx::query(
        r#"INSERT INTO platform_connections (id, "userId", platform, "accessToken", "refreshToken", "expiresAt", "connectedAt")
           VALUES ($1, $2, $3::"PlatformType", $4, $5, $6, $7)
           ON CONFLICT ("userId", platform) DO UPDATE SET
             "accessToken" = EXCLUDED."accessToken",
             "refreshToken" = COALESCE(EXCLUDED."refreshToken", platform_connections."refreshToken"),
             "expiresAt" = EXCLUDED."expiresAt""#,
    )
    .bind(new_id())
    .bind(user_id)
    .bind(platform)
    .bind(access)
    .bind(refresh)
    .bind(ts + Duration::seconds(expires_in))
    .bind(ts)
    .execute(&state.db)
    .await?;
    Ok(())
}

async fn delete_connection(
    state: &AppState,
    user_id: &str,
    platform: &str,
) -> ApiResult<Json<Value>> {
    sqlx::query(
        r#"DELETE FROM platform_connections WHERE "userId" = $1 AND platform = $2::"PlatformType""#,
    )
    .bind(user_id)
    .bind(platform)
    .execute(&state.db)
    .await?;
    Ok(Json(json!({ "success": true })))
}

async fn youtube_token(
    State(state): State<AppState>,
    ValidJson(b): ValidJson<YoutubeToken>,
) -> ApiResult<Json<Value>> {
    let google = verify_google_id_token(&state, &b.google_id_token)
        .await
        .ok_or_else(|| ApiError::BadRequest("Invalid Google ID token".into()))?;
    let google_id = google
        .get("sub")
        .and_then(Value::as_str)
        .ok_or_else(|| ApiError::BadRequest("Invalid Google token payload".into()))?;
    let email = google.get("email").and_then(Value::as_str);

    let user = match email {
        Some(e) => match users::by_email(&state.db, e).await? {
            Some(u) => u,
            None => {
                users::create(
                    &state.db,
                    e.split('@').next().unwrap_or(google_id),
                    Some(e),
                    None,
                )
                .await?
            }
        },
        None => match users::by_username(&state.db, google_id).await? {
            Some(u) => u,
            None => users::create(&state.db, google_id, None, None).await?,
        },
    };
    let _ = &b.google_access_token; // would be exchanged for a YouTube Music session
    let yt = youtube_session(None);
    upsert_connection(
        &state,
        &user.id,
        "YOUTUBE_MUSIC",
        &yt.access_token,
        Some(&yt.refresh_token),
        yt.expires_in,
    )
    .await?;
    Ok(Json(json!({
        "access_token": generate_app_token(&state.config.jwt_secret, &user.id, &user.username),
        "refresh_token": yt.refresh_token,
        "expires_in": yt.expires_in,
    })))
}

async fn youtube_refresh(ValidJson(b): ValidJson<Refresh>) -> Json<Value> {
    let yt = youtube_session(Some(&b.refresh_token));
    Json(json!({
        "access_token": yt.access_token,
        "refresh_token": yt.refresh_token,
        "expires_in": yt.expires_in,
    }))
}

async fn youtube_disconnect(
    State(state): State<AppState>,
    ValidJson(b): ValidJson<Disconnect>,
) -> ApiResult<Json<Value>> {
    delete_connection(&state, &b.user_id, "YOUTUBE_MUSIC").await
}

async fn apple_token(
    State(state): State<AppState>,
    ValidJson(b): ValidJson<AppleToken>,
) -> ApiResult<Json<Value>> {
    let dev = decode_apple_developer_token(&b.developer_token)
        .ok_or_else(|| ApiError::BadRequest("Invalid Apple developer token".into()))?;
    let email = dev.get("email").and_then(Value::as_str);
    let user = match email {
        Some(e) => match users::by_email(&state.db, e).await? {
            Some(u) => u,
            None => {
                users::create(
                    &state.db,
                    &format!("apple_{}", Utc::now().timestamp_millis()),
                    Some(e),
                    None,
                )
                .await?
            }
        },
        None => {
            users::create(
                &state.db,
                &format!("apple_{}", Utc::now().timestamp_millis()),
                None,
                None,
            )
            .await?
        }
    };
    upsert_connection(
        &state,
        &user.id,
        "APPLE_MUSIC",
        &b.user_token,
        None,
        APPLE_TOKEN_SECONDS,
    )
    .await?;
    Ok(Json(json!({
        "access_token": generate_app_token(&state.config.jwt_secret, &user.id, &user.username),
        "refresh_token": null,
        "expires_in": APPLE_TOKEN_SECONDS,
    })))
}

async fn apple_disconnect(
    State(state): State<AppState>,
    ValidJson(b): ValidJson<Disconnect>,
) -> ApiResult<Json<Value>> {
    delete_connection(&state, &b.user_id, "APPLE_MUSIC").await
}

/// Real per-user status now (the TypeScript route returned a fixed mock).
async fn platforms_status(
    State(state): State<AppState>,
    AuthUser(claims): AuthUser,
) -> ApiResult<Json<Value>> {
    let connected: Vec<(String,)> =
        sqlx::query_as(r#"SELECT platform::text FROM platform_connections WHERE "userId" = $1"#)
            .bind(&claims.user_id)
            .fetch_all(&state.db)
            .await?;
    let platforms: Vec<Value> = PLATFORMS
        .iter()
        .map(|p| json!({ "platform": p, "connected": connected.iter().any(|(c,)| c == p) }))
        .collect();
    Ok(Json(json!({ "platforms": platforms })))
}
