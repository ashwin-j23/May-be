//! May~be backend: the Rust (Axum + SQLx) port of the old Fastify/Prisma API.

pub mod config;
pub mod error;
pub mod extract;
pub mod group;
pub mod ids;
pub mod jwt;
pub mod passkey;
pub mod readiness;
pub mod routes;
pub mod tiers;

use std::sync::Arc;

use axum::{
    Json, Router,
    extract::{Request, State},
    http::{Method, StatusCode, Uri, header::RETRY_AFTER},
    middleware::{self, Next},
    response::{IntoResponse, Response},
    routing::get,
};
use serde_json::json;
use sqlx::PgPool;
use tower_http::{cors::CorsLayer, trace::TraceLayer};

pub use config::Config;
pub use readiness::{DbReadiness, DbStatus};

#[derive(Clone)]
pub struct AppState {
    pub db: PgPool,
    pub config: Arc<Config>,
    pub http: reqwest::Client,
    pub group: group::routes::SharedHub,
    /// Whether migrations have been applied. `new` starts it at `Ready`, for
    /// callers that migrate before serving; `main` sets `Starting` and lets
    /// the background migration task move it on.
    pub db_status: Arc<DbReadiness>,
}

impl AppState {
    /// Must be called inside a Tokio runtime (starts the Group Speaker timer task).
    pub fn new(db: PgPool, config: Config) -> Self {
        Self {
            db,
            config: Arc::new(config),
            http: reqwest::Client::new(),
            group: group::routes::SharedHub::start(),
            db_status: Arc::new(DbReadiness::new(DbStatus::Ready)),
        }
    }
}

pub static MIGRATOR: sqlx::migrate::Migrator = sqlx::migrate!("./migrations");

/// Answers while migrations are still running, so a slow or unreachable
/// database doesn't fail the deploy, but reports 503 once migrations have
/// failed for good, so the host sees the service as unhealthy.
async fn health(State(state): State<AppState>) -> impl IntoResponse {
    let db = state.db_status.get();
    let (code, status) = match db {
        DbStatus::Failed => (StatusCode::SERVICE_UNAVAILABLE, "error"),
        _ => (StatusCode::OK, "ok"),
    };
    (
        code,
        Json(json!({
            "status": status,
            "database": db.as_str(),
            "timestamp": chrono::Utc::now().timestamp_millis(),
            "version": env!("CARGO_PKG_VERSION"),
        })),
    )
}

/// Holds back database-backed requests until migrations are applied, with a
/// 503 the client can retry, instead of letting them hit an unmigrated schema.
async fn require_db_ready(State(state): State<AppState>, req: Request, next: Next) -> Response {
    match state.db_status.get() {
        DbStatus::Ready => next.run(req).await,
        DbStatus::Starting => (
            StatusCode::SERVICE_UNAVAILABLE,
            [(RETRY_AFTER, "5")],
            Json(json!({
                "error": "Service Unavailable",
                "message": "The database is starting up. Try again in a few seconds.",
            })),
        )
            .into_response(),
        DbStatus::Failed => (
            StatusCode::SERVICE_UNAVAILABLE,
            Json(json!({
                "error": "Service Unavailable",
                "message": "The database is unavailable.",
            })),
        )
            .into_response(),
    }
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
    // Group Speaker keeps its state in memory, so it works before the
    // database is ready; every other route needs the migrated schema.
    let db_routes = Router::new()
        .merge(routes::auth::router())
        .merge(routes::oauth::router())
        .merge(routes::supporter::router())
        .merge(routes::analytics::router())
        .merge(routes::webhooks::router())
        .route_layer(middleware::from_fn_with_state(
            state.clone(),
            require_db_ready,
        ));
    Router::new()
        .route("/health", get(health))
        .merge(db_routes)
        .merge(group::routes::router())
        .fallback(not_found)
        .layer(CorsLayer::very_permissive())
        .layer(TraceLayer::new_for_http())
        .with_state(state)
}
