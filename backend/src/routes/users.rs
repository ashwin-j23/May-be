//! Shared queries on `app_users` and `supporter_statuses`.

use chrono::{NaiveDateTime, Utc};
use sqlx::{FromRow, PgExecutor};

use crate::{ids::new_id, tiers::benefits_for_tier};

#[derive(Debug, Clone, FromRow)]
pub struct User {
    pub id: String,
    pub username: String,
    #[allow(dead_code)]
    pub email: Option<String>,
    #[sqlx(rename = "passkeyCredential")]
    pub passkey_credential: Option<String>,
}

#[derive(Debug, Clone, FromRow)]
pub struct Supporter {
    pub tier: String,
    pub active: bool,
    #[sqlx(rename = "expiresAt")]
    pub expires_at: Option<NaiveDateTime>,
    pub benefits: Option<Vec<String>>,
}

macro_rules! user_select {
    ($rest:literal) => {
        concat!(
            r#"SELECT id, username, email, "passkeyCredential" FROM app_users "#,
            $rest
        )
    };
}

pub fn now() -> NaiveDateTime {
    Utc::now().naive_utc()
}

pub async fn by_username(db: impl PgExecutor<'_>, username: &str) -> sqlx::Result<Option<User>> {
    sqlx::query_as(user_select!("WHERE username = $1"))
        .bind(username)
        .fetch_optional(db)
        .await
}

pub async fn by_email(db: impl PgExecutor<'_>, email: &str) -> sqlx::Result<Option<User>> {
    sqlx::query_as(user_select!("WHERE email = $1"))
        .bind(email)
        .fetch_optional(db)
        .await
}

pub async fn by_id(db: impl PgExecutor<'_>, id: &str) -> sqlx::Result<Option<User>> {
    sqlx::query_as(user_select!("WHERE id = $1"))
        .bind(id)
        .fetch_optional(db)
        .await
}

pub async fn create(
    db: impl PgExecutor<'_>,
    username: &str,
    email: Option<&str>,
    passkey: Option<&str>,
) -> sqlx::Result<User> {
    let ts = now();
    sqlx::query_as(
        r#"INSERT INTO app_users (id, username, email, "passkeyCredential", "createdAt", "updatedAt")
           VALUES ($1, $2, $3, $4, $5, $5) RETURNING id, username, email, "passkeyCredential""#,
    )
    .bind(new_id())
    .bind(username)
    .bind(email)
    .bind(passkey)
    .bind(ts)
    .fetch_one(db)
    .await
}

pub async fn supporter(db: impl PgExecutor<'_>, user_id: &str) -> sqlx::Result<Option<Supporter>> {
    sqlx::query_as(
        r#"SELECT tier, active, "expiresAt", benefits FROM supporter_statuses WHERE "userId" = $1"#,
    )
    .bind(user_id)
    .fetch_optional(db)
    .await
}

/// Insert or update a user's supporter row, recomputing benefits from the tier.
pub async fn upsert_supporter(
    db: impl PgExecutor<'_>,
    user_id: &str,
    tier: &str,
    active: bool,
    expires_at: Option<NaiveDateTime>,
) -> sqlx::Result<()> {
    let ts = now();
    sqlx::query(
        r#"INSERT INTO supporter_statuses (id, "userId", tier, active, "expiresAt", benefits, "createdAt", "updatedAt")
           VALUES ($1, $2, $3, $4, $5, $6, $7, $7)
           ON CONFLICT ("userId") DO UPDATE SET
             tier = EXCLUDED.tier, active = EXCLUDED.active, "expiresAt" = EXCLUDED."expiresAt",
             benefits = EXCLUDED.benefits, "updatedAt" = EXCLUDED."updatedAt""#,
    )
    .bind(new_id())
    .bind(user_id)
    .bind(tier)
    .bind(active)
    .bind(expires_at)
    .bind(benefits_for_tier(tier, active))
    .bind(ts)
    .execute(db)
    .await?;
    Ok(())
}
