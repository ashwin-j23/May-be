//! May~be backend: the Rust (Axum + SQLx) port of the old Fastify/Prisma API.

pub mod config;
pub mod error;
pub mod extract;
pub mod group;
pub mod ids;
pub mod jwt;
pub mod passkey;
pub mod routes;
pub mod tiers;

use std::sync::Arc;

use axum::{
    Json, Router,
    http::{Method, StatusCode, Uri},
    response::IntoResponse,
    routing::get,
};
use serde_json::json;
use sqlx::PgPool;
use tower_http::{cors::CorsLayer, trace::TraceLayer};

pub use config::Config;

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: Arc<Config>,
    pub http: reqwest::Client,
    pub group: group::routes::SharedHub,
}

impl AppState {
    /// Must be called inside a Tokio runtime (starts the Group Speaker timer task).
    pub fn new(db: PgPool, config: Config) -> Self {
        Self {
            db,
            config: Arc::new(config),
            http: reqwest::Client::new(),
            group: group::routes::SharedHub::start(),
        }
    }
}

pub static MIGRATOR: sqlx::migrate::Migrator = sqlx::migrate!("./migrations");

async fn health() -> impl IntoResponse {
    Json(json!({
        "status": "ok",
        "timestamp": chrono::Utc::now().timestamp_millis(),
        "version": env!("CARGO_PKG_VERSION"),
    }))
}

async fn not_found(method: Method, uri: Uri) -> impl IntoResponse {
    (
        StatusCode::NOT_FOUND,
        Json(json!({ "error": "Not Found", "message": format!("Route {method} {uri} not found") })),
    )
}

/// Builds the full router. Rate limiting is added in `main` because it needs
/// the peer address, which in-process tests don't have.
pub fn app(state: AppState) -> Router {
    Router::new()
        .route("/health", get(health))
        .merge(routes::auth::router())
        .merge(routes::oauth::router())
        .merge(routes::supporter::router())
        .merge(routes::analytics::router())
        .merge(routes::webhooks::router())
        .merge(group::routes::router())
        .fallback(not_found)
        .layer(CorsLayer::very_permissive())
        .layer(TraceLayer::new_for_http())
        .with_state(state)
}
