//! Passkey sign-up/sign-in and token verification.

use axum::{Json, Router, extract::State, routing::post};
use serde::Deserialize;
use serde_json::{Value, json};

use super::users;
use crate::{
    AppState,
    error::{ApiError, ApiResult},
    extract::{AuthUser, ValidJson, Validate, check_len},
    jwt::generate_app_token,
    passkey,
};

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/auth/register/start", post(register_start))
        .route("/auth/register/complete", post(register_complete))
        .route("/auth/login/start", post(login_start))
        .route("/auth/login/complete", post(login_complete))
        .route("/auth/verify", post(verify))
}

/// Sign-up bodies require a 3 to 32 character username; sign-in bodies don't.
#[derive(Deserialize)]
struct RegisterStart {
    username: String,
}
impl Validate for RegisterStart {
    fn validate(&self) -> Result<(), String> {
        check_len("username", &self.username, 3, 32)
    }
}

#[derive(Deserialize)]
struct RegisterComplete {
    username: String,
    #[serde(default)]
    credential: Value,
    challenge: String,
}
impl Validate for RegisterComplete {
    fn validate(&self) -> Result<(), String> {
        check_len("username", &self.username, 3, 32)
    }
}

#[derive(Deserialize)]
struct LoginStart {
    username: String,
}
impl Validate for LoginStart {}

#[derive(Deserialize)]
struct LoginComplete {
    username: String,
    #[serde(default)]
    credential: Value,
    challenge: String,
}
impl Validate for LoginComplete {}

fn session(state: &AppState, user: &users::User) -> Value {
    json!({
        "token": generate_app_token(&state.config.jwt_secret, &user.id, &user.username),
        "user": { "id": user.id, "username": user.username },
    })
}

async fn register_start(
    State(state): State<AppState>,
    ValidJson(body): ValidJson<RegisterStart>,
) -> ApiResult<Json<Value>> {
    if users::by_username(&state.db, &body.username)
        .await?
        .is_some()
    {
        return Err(ApiError::BadRequest("Username already taken".into()));
    }
    Ok(Json(
        json!({ "challenge": passkey::generate_challenge(), "userId": null }),
    ))
}

async fn register_complete(
    State(state): State<AppState>,
    ValidJson(body): ValidJson<RegisterComplete>,
) -> ApiResult<Json<Value>> {
    if !passkey::verify_registration(&body.credential, &body.challenge) {
        return Err(ApiError::BadRequest("Invalid passkey registration".into()));
    }
    if users::by_username(&state.db, &body.username)
        .await?
        .is_some()
    {
        return Err(ApiError::BadRequest("Username already taken".into()));
    }
    let user = users::create(
        &state.db,
        &body.username,
        None,
        Some(&body.credential.to_string()),
    )
    .await?;
    Ok(Json(session(&state, &user)))
}

async fn login_start(
    State(state): State<AppState>,
    ValidJson(body): ValidJson<LoginStart>,
) -> ApiResult<Json<Value>> {
    match users::by_username(&state.db, &body.username).await? {
        Some(u) if u.passkey_credential.is_some() => {
            Ok(Json(json!({ "challenge": passkey::generate_challenge() })))
        }
        _ => Err(ApiError::BadRequest(
            "User not found or no passkey registered".into(),
        )),
    }
}

async fn login_complete(
    State(state): State<AppState>,
    ValidJson(body): ValidJson<LoginComplete>,
) -> ApiResult<Json<Value>> {
    let user = users::by_username(&state.db, &body.username)
        .await?
        .filter(|u| u.passkey_credential.is_some())
        .ok_or_else(|| ApiError::BadRequest("User not found".into()))?;
    let stored: Value = serde_json::from_str(user.passkey_credential.as_deref().unwrap_or("null"))
        .unwrap_or(Value::Null);
    if !passkey::verify_authentication(&body.credential, &body.challenge, &stored) {
        return Err(ApiError::Unauthorized(
            "Invalid passkey authentication".into(),
        ));
    }
    Ok(Json(session(&state, &user)))
}

async fn verify(
    State(state): State<AppState>,
    AuthUser(claims): AuthUser,
) -> ApiResult<Json<Value>> {
    let user = users::by_id(&state.db, &claims.user_id)
        .await?
        .ok_or_else(|| ApiError::NotFound("User not found".into()))?;
    let supporter = users::supporter(&state.db, &user.id).await?.map(|s| {
        json!({ "tier": s.tier, "active": s.active, "benefits": s.benefits.unwrap_or_default() })
    });
    Ok(Json(json!({
        "user": { "id": user.id, "username": user.username, "supporter": supporter }
    })))
}
