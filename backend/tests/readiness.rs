//! Startup readiness: no database needed. The pool points at a closed port
//! and is never used, because requests are held back before they reach it.

use axum::{
    body::Body,
    http::{Request, StatusCode, header::RETRY_AFTER},
};
use http_body_util::BodyExt;
use maybe_backend::{AppState, Config, DbStatus, app};
use serde_json::Value;
use sqlx::postgres::PgPoolOptions;
use tower::ServiceExt;

fn state() -> AppState {
    let url = "postgres://maybe:maybe@127.0.0.1:1/maybe";
    let db = PgPoolOptions::new().connect_lazy(url).unwrap();
    AppState::new(db, Config::for_tests(url))
}

async fn call(state: &AppState, method: &str, path: &str) -> (StatusCode, Option<String>, Value) {
    let req = Request::builder()
        .method(method)
        .uri(path)
        .header("content-type", "application/json")
        .body(Body::from("{}"))
        .unwrap();
    let res = app(state.clone()).oneshot(req).await.unwrap();
    let status = res.status();
    let retry = res
        .headers()
        .get(RETRY_AFTER)
        .map(|v| v.to_str().unwrap().to_string());
    let bytes = res.into_body().collect().await.unwrap().to_bytes();
    (
        status,
        retry,
        serde_json::from_slice(&bytes).unwrap_or(Value::Null),
    )
}

#[tokio::test]
async fn health_answers_while_migrations_run() {
    let s = state();
    s.db_status.set(DbStatus::Starting);
    let (code, _, body) = call(&s, "GET", "/health").await;
    assert_eq!(code, StatusCode::OK);
    assert_eq!(body["status"], "ok");
    assert_eq!(body["database"], "starting");
}

#[tokio::test]
async fn database_routes_wait_for_migrations() {
    let s = state();
    s.db_status.set(DbStatus::Starting);
    let (code, retry, _) = call(&s, "POST", "/auth/verify").await;
    assert_eq!(code, StatusCode::SERVICE_UNAVAILABLE);
    assert_eq!(retry.as_deref(), Some("5"));
}

#[tokio::test]
async fn unknown_routes_still_404_while_starting() {
    let s = state();
    s.db_status.set(DbStatus::Starting);
    let (code, _, _) = call(&s, "GET", "/no-such-route").await;
    assert_eq!(code, StatusCode::NOT_FOUND);
}

#[tokio::test]
async fn failed_migrations_make_health_unhealthy() {
    let s = state();
    s.db_status.set(DbStatus::Failed);
    let (code, _, body) = call(&s, "GET", "/health").await;
    assert_eq!(code, StatusCode::SERVICE_UNAVAILABLE);
    assert_eq!(body["database"], "failed");
    let (code, retry, _) = call(&s, "POST", "/auth/verify").await;
    assert_eq!(code, StatusCode::SERVICE_UNAVAILABLE);
    assert_eq!(retry, None);
}

#[tokio::test]
async fn ready_database_reaches_handlers() {
    let s = state();
    // Ready by default; the handler runs and rejects the empty body itself
    // (not with the readiness 503).
    let (code, _, _) = call(&s, "POST", "/auth/verify").await;
    assert_ne!(code, StatusCode::SERVICE_UNAVAILABLE);
}
