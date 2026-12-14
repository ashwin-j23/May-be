use axum::{
    extract::{FromRequest, FromRequestParts, Request},
    http::{header::AUTHORIZATION, request::Parts},
};
use serde::de::DeserializeOwned;

use crate::{
    AppState,
    error::ApiError,
    jwt::{AppClaims, verify_app_token},
};

/// Body validation, the Rust stand-in for the zod schemas.
pub trait Validate {
    fn validate(&self) -> Result<(), String> {
        Ok(())
    }
}

/// JSON body that must parse *and* pass `Validate`; both failures become a 400.
pub struct ValidJson<T>(pub T);

impl<T> FromRequest<AppState> for ValidJson<T>
where
    T: DeserializeOwned + Validate,
{
    type Rejection = ApiError;

    async fn from_request(req: Request, state: &AppState) -> Result<Self, Self::Rejection> {
        let axum::Json(value) = axum::Json::<T>::from_request(req, state)
            .await
            .map_err(|e| ApiError::Validation(e.body_text()))?;
        value.validate().map_err(ApiError::Validation)?;
        Ok(Self(value))
    }
}

/// A request carrying a valid `Authorization: Bearer <app token>`.
pub struct AuthUser(pub AppClaims);

impl FromRequestParts<AppState> for AuthUser {
    type Rejection = ApiError;

    async fn from_request_parts(
        parts: &mut Parts,
        state: &AppState,
    ) -> Result<Self, Self::Rejection> {
        let header = parts
            .headers
            .get(AUTHORIZATION)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.strip_prefix("Bearer "))
            .ok_or_else(|| ApiError::Unauthorized("Missing or invalid token".into()))?;
        verify_app_token(&state.config.jwt_secret, header)
            .map(AuthUser)
            .ok_or_else(|| ApiError::Unauthorized("Invalid or expired token".into()))
    }
}

pub fn check_len(field: &str, value: &str, min: usize, max: usize) -> Result<(), String> {
    let n = value.chars().count();
    if n < min || n > max {
        Err(format!(
            "{field} must be between {min} and {max} characters"
        ))
    } else {
        Ok(())
    }
}
