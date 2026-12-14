use std::{net::SocketAddr, sync::Arc, time::Duration};

use maybe_backend::{AppState, Config, MIGRATOR, app};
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
    let db = PgPoolOptions::new()
        .max_connections(10)
        .acquire_timeout(Duration::from_secs(10))
        .connect(&config.database_url)
        .await?;
    MIGRATOR.run(&db).await?;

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
    let router = app(AppState::new(db, config)).layer(GovernorLayer::new(governor));
    let listener = tokio::net::TcpListener::bind(addr).await?;
    tracing::info!("Server listening on {addr}");
    axum::serve(
        listener,
        router.into_make_service_with_connect_info::<SocketAddr>(),
    )
    .await?;
    Ok(())
}

mod anyhow_free {
    pub type Result = std::result::Result<(), Box<dyn std::error::Error + Send + Sync>>;
}
