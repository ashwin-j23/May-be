use std::{net::SocketAddr, sync::Arc, time::Duration};

use maybe_backend::{AppState, Config, DbReadiness, DbStatus, MIGRATOR, app, readiness};
use sqlx::postgres::PgPoolOptions;
use tower_governor::{
    GovernorLayer, governor::GovernorConfigBuilder, key_extractor::SmartIpKeyExtractor,
};
use tracing_subscriber::EnvFilter;

#[tokio::main]
async fn main() -> anyhow_free::Result {
    dotenvy::dotenv().ok();
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_env("LOG_LEVEL")
                .or_else(|_| EnvFilter::try_from_default_env())
                .unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let config = Config::from_env();
    // Connect lazily and migrate in the background, so the server binds its
    // port and answers /health even while the database is slow or
    // unreachable. Blocking on the database here made every Render deploy
    // fail its health check whenever DATABASE_URL was missing or unreachable.
    let db = PgPoolOptions::new()
        .max_connections(10)
        .acquire_timeout(Duration::from_secs(10))
        .connect_lazy(&config.database_url)?;
    let state = AppState::new(db.clone(), config.clone());
    // Database-backed routes answer 503 until the migrations are applied.
    state.db_status.set(DbStatus::Starting);
    tokio::spawn(migrate_with_retry(db, state.db_status.clone()));

    // 100 requests per minute per client IP, like @fastify/rate-limit before.
    let governor = Arc::new(
        GovernorConfigBuilder::default()
            .key_extractor(SmartIpKeyExtractor)
            .per_millisecond(600)
            .burst_size(100)
            .finish()
            .expect("valid rate-limit config"),
    );

    let addr: SocketAddr = format!("{}:{}", config.host, config.port).parse()?;
    let router = app(state).layer(GovernorLayer::new(governor));
    let listener = tokio::net::TcpListener::bind(addr).await?;
    tracing::info!("Server listening on {addr}");
    axum::serve(
        listener,
        router.into_make_service_with_connect_info::<SocketAddr>(),
    )
    .await?;
    Ok(())
}

/// Runs the embedded migrations, retrying with backoff while the database is
/// unreachable. A migration error that retrying can't fix marks the database
/// as failed (so /health answers 503) and stops retrying.
async fn migrate_with_retry(db: sqlx::PgPool, status: Arc<DbReadiness>) {
    let mut delay = Duration::from_secs(2);
    loop {
        match MIGRATOR.run(&db).await {
            Ok(()) => {
                status.set(DbStatus::Ready);
                tracing::info!("Database migrations applied");
                return;
            }
            Err(err) if !readiness::is_transient(&err) => {
                status.set(DbStatus::Failed);
                tracing::error!(
                    "Database migrations failed and will not be retried: {err}. \
                     /health now reports 503; fix the migration or schema and redeploy."
                );
                return;
            }
            Err(err) => {
                tracing::error!(
                    "Database not ready ({err}); retrying in {}s. Check DATABASE_URL \
                     (on Render, use Supabase's session pooler address, not the \
                     IPv6-only direct db.<ref>.supabase.co host).",
                    delay.as_secs()
                );
                tokio::time::sleep(delay).await;
                delay = (delay * 2).min(Duration::from_secs(60));
            }
        }
    }
}

mod anyhow_free {
    pub type Result = std::result::Result<(), Box<dyn std::error::Error + Send + Sync>>;
}
