use std::env;

/// Runtime configuration, read once from the environment at startup.
#[derive(Clone, Debug)]
pub struct Config {
    pub database_url: String,
    pub jwt_secret: String,
    pub host: String,
    pub port: u16,
    pub production: bool,
    pub patreon_webhook_secret: Option<String>,
    pub github_webhook_secret: Option<String>,
}

fn non_empty(key: &str) -> Option<String> {
    env::var(key).ok().filter(|v| !v.trim().is_empty())
}

impl Config {
    pub fn from_env() -> Self {
        let production = matches!(
            env::var("APP_ENV")
                .or_else(|_| env::var("NODE_ENV"))
                .as_deref(),
            Ok("production")
        );
        let jwt_secret = non_empty("JWT_SECRET").unwrap_or_else(|| {
            if production {
                // Never fall back to a guessable key in production. A random
                // per-boot key keeps the service up (so deploys don't fail on
                // a missing setting) at the cost of signing everyone out on
                // each restart, until JWT_SECRET is set.
                tracing::error!(
                    "JWT_SECRET is not set; using a random key for this run. \
                     Every restart will sign all users out. Set JWT_SECRET."
                );
                return hex::encode(rand::random::<[u8; 32]>());
            }
            "maybe-dev-secret-change-in-production".to_string()
        });
        Self {
            database_url: strip_prisma_params(
                &non_empty("DATABASE_URL").unwrap_or_else(|| {
                    "postgres://maybe:maybe_password@localhost:5432/maybe".into()
                }),
            ),
            jwt_secret,
            host: non_empty("HOST").unwrap_or_else(|| "0.0.0.0".into()),
            port: non_empty("PORT")
                .and_then(|p| p.parse().ok())
                .unwrap_or(3000),
            production,
            patreon_webhook_secret: non_empty("PATREON_WEBHOOK_SECRET"),
            github_webhook_secret: non_empty("GITHUB_WEBHOOK_SECRET"),
        }
    }

    /// A config for tests: no webhook secrets, fixed JWT secret.
    pub fn for_tests(database_url: &str) -> Self {
        Self {
            database_url: database_url.to_string(),
            jwt_secret: "test-secret".into(),
            host: "127.0.0.1".into(),
            port: 0,
            production: false,
            patreon_webhook_secret: None,
            github_webhook_secret: None,
        }
    }
}

/// Drops Prisma-only query parameters (`?schema=public`) that libpq-style
/// drivers reject, so existing DATABASE_URL values keep working.
pub fn strip_prisma_params(url: &str) -> String {
    let Some((base, query)) = url.split_once('?') else {
        return url.to_string();
    };
    let kept: Vec<&str> = query
        .split('&')
        .filter(|kv| !kv.is_empty() && !kv.starts_with("schema="))
        .collect();
    if kept.is_empty() {
        base.to_string()
    } else {
        format!("{base}?{}", kept.join("&"))
    }
}

#[cfg(test)]
mod tests {
    use super::strip_prisma_params;

    #[test]
    fn strips_schema_param() {
        assert_eq!(
            strip_prisma_params("postgres://a@h/db?schema=public"),
            "postgres://a@h/db"
        );
        assert_eq!(
            strip_prisma_params("postgres://a@h/db?sslmode=require&schema=public"),
            "postgres://a@h/db?sslmode=require"
        );
        assert_eq!(
            strip_prisma_params("postgres://a@h/db"),
            "postgres://a@h/db"
        );
    }
}
