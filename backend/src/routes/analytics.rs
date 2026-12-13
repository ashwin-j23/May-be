//! Anonymous product analytics.

use axum::{
    Json, Router,
    extract::State,
    routing::{get, post},
};
use chrono::{DateTime, NaiveDateTime};
use serde::Deserialize;
use serde_json::{Map, Value, json};

use super::users::now;
use crate::{
    AppState,
    error::ApiResult,
    extract::{AuthUser, ValidJson, Validate, check_len},
    ids::new_id,
};

pub fn router() -> Router<AppState> {
    Router::new()
        .route("/analytics/track", post(track))
        .route("/analytics/track/batch", post(track_batch))
        .route("/analytics/summary", get(summary))
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Event {
    event_name: String,
    properties: Option<Map<String, Value>>,
    user_id: Option<String>,
    session_id: Option<String>,
    /// Milliseconds since the epoch; batch only.
    timestamp: Option<f64>,
}
impl Validate for Event {
    fn validate(&self) -> Result<(), String> {
        check_len("eventName", &self.event_name, 1, 100)
    }
}

#[derive(Deserialize)]
struct Batch {
    events: Vec<Event>,
}
impl Validate for Batch {
    fn validate(&self) -> Result<(), String> {
        if self.events.len() > 100 {
            return Err("events must contain at most 100 items".into());
        }
        self.events.iter().try_for_each(Validate::validate)
    }
}

fn event_time(e: &Event) -> NaiveDateTime {
    e.timestamp
        .and_then(|ms| DateTime::from_timestamp_millis(ms as i64))
        .map(|d| d.naive_utc())
        .unwrap_or_else(now)
}

async fn insert(state: &AppState, events: &[Event]) -> ApiResult<()> {
    let mut tx = state.db.begin().await?;
    for e in events {
        sqlx::query(
            r#"INSERT INTO analytics_events (id, "eventName", properties, "userId", "sessionId", "timestamp")
               VALUES ($1, $2, $3, $4, $5, $6)"#,
        )
        .bind(new_id())
        .bind(&e.event_name)
        .bind(e.properties.as_ref().map(|p| Value::Object(p.clone()).to_string()))
        .bind(&e.user_id)
        .bind(&e.session_id)
        .bind(event_time(e))
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    Ok(())
}

async fn track(
    State(state): State<AppState>,
    ValidJson(mut e): ValidJson<Event>,
) -> ApiResult<Json<Value>> {
    e.timestamp = None; // single events are stamped by the server
    insert(&state, std::slice::from_ref(&e)).await?;
    Ok(Json(json!({ "success": true })))
}

async fn track_batch(
    State(state): State<AppState>,
    ValidJson(b): ValidJson<Batch>,
) -> ApiResult<Json<Value>> {
    insert(&state, &b.events).await?;
    Ok(Json(json!({ "success": true, "count": b.events.len() })))
}

/// Was open to anyone before ("admin only - would need auth"); it now needs
/// a signed-in user at least.
async fn summary(State(state): State<AppState>, _user: AuthUser) -> ApiResult<Json<Value>> {
    let (total, daily, weekly, monthly, dau): (i64, i64, i64, i64, i64) = sqlx::query_as(
        r#"SELECT
             COUNT(*),
             COUNT(*) FILTER (WHERE "timestamp" >= NOW() AT TIME ZONE 'UTC' - INTERVAL '1 day'),
             COUNT(*) FILTER (WHERE "timestamp" >= NOW() AT TIME ZONE 'UTC' - INTERVAL '7 days'),
             COUNT(*) FILTER (WHERE "timestamp" >= NOW() AT TIME ZONE 'UTC' - INTERVAL '30 days'),
             COUNT(DISTINCT "userId") FILTER (WHERE "timestamp" >= NOW() AT TIME ZONE 'UTC' - INTERVAL '1 day')
           FROM analytics_events"#,
    )
    .fetch_one(&state.db)
    .await?;
    let top: Vec<(String, i64)> = sqlx::query_as(
        r#"SELECT "eventName", COUNT(*) AS c FROM analytics_events
           GROUP BY "eventName" ORDER BY c DESC LIMIT 10"#,
    )
    .fetch_all(&state.db)
    .await?;
    Ok(Json(json!({
        "totalEvents": total,
        "dailyEvents": daily,
        "weeklyEvents": weekly,
        "monthlyEvents": monthly,
        "topEvents": top.into_iter().map(|(event, count)| json!({ "event": event, "count": count })).collect::<Vec<_>>(),
        "dailyActiveUsers": dau,
    })))
}
