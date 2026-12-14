use std::sync::{LazyLock, Mutex};
use std::time::Duration;

use reqwest::{Method, RequestBuilder, StatusCode};
use serde_json::Value;

use crate::core::rate_limit::RateLimiter;

#[derive(Debug, Clone, PartialEq, thiserror::Error)]
pub enum CoreError {
    #[error("not authenticated")]
    NotAuthenticated,
    #[error("rate limited by {endpoint}")]
    RateLimited { endpoint: String },
    #[error("HTTP {status} from {endpoint}")]
    Http { status: u16, endpoint: String },
    #[error("network error: {message}")]
    Network { message: String },
    #[error("unexpected response: {message}")]
    Decode { message: String },
    #[error("{message}")]
    Other { message: String },
}

impl From<reqwest::Error> for CoreError {
    fn from(e: reqwest::Error) -> Self {
        CoreError::Network {
            message: e.to_string(),
        }
    }
}

pub type CoreResult<T> = Result<T, CoreError>;

static LIMITER: LazyLock<Mutex<RateLimiter>> = LazyLock::new(|| Mutex::new(RateLimiter::new()));

static CLIENT: LazyLock<reqwest::Client> = LazyLock::new(|| {
    reqwest::Client::builder()
        .timeout(Duration::from_secs(30))
        .user_agent("Mozilla/5.0 (compatible; May~be/1.0)")
        .build()
        .expect("http client")
});

pub fn now_ms() -> i64 {
    chrono::Utc::now().timestamp_millis()
}

/// A JSON client for one service, rate limited per endpoint key.
#[derive(Clone)]
pub struct Http {
    pub base: String,
    /// Rate-limit key prefix, e.g. "spotify".
    pub service: &'static str,
}

impl Http {
    pub fn new(base: impl Into<String>, service: &'static str) -> Self {
        Self {
            base: base.into().trim_end_matches('/').to_string(),
            service,
        }
    }

    pub fn request(&self, method: Method, path_or_url: &str) -> RequestBuilder {
        let url = if path_or_url.starts_with("http") {
            path_or_url.to_string()
        } else {
            format!("{}{}", self.base, path_or_url)
        };
        CLIENT.request(method, url)
    }

    /// Sends with per-endpoint spacing and backoff, and decodes JSON.
    pub async fn send(&self, endpoint: &str, req: RequestBuilder) -> CoreResult<Value> {
        let key = format!("{}:{endpoint}", self.service);
        let wait = LIMITER.lock().unwrap().delay_ms(&key, now_ms());
        if wait > 0 {
            tokio::time::sleep(Duration::from_millis(wait as u64)).await;
        }
        let result = req.send().await;
        let limiter = || LIMITER.lock().unwrap();
        let resp = match result {
            Ok(r) => r,
            Err(e) => {
                limiter().record_failure(&key, now_ms(), false);
                return Err(e.into());
            }
        };
        let status = resp.status();
        if status == StatusCode::TOO_MANY_REQUESTS {
            limiter().record_failure(&key, now_ms(), true);
            return Err(CoreError::RateLimited { endpoint: key });
        }
        if status == StatusCode::UNAUTHORIZED {
            limiter().record_success(&key, now_ms());
            return Err(CoreError::NotAuthenticated);
        }
        if !status.is_success() {
            limiter().record_failure(&key, now_ms(), false);
            return Err(CoreError::Http {
                status: status.as_u16(),
                endpoint: key,
            });
        }
        limiter().record_success(&key, now_ms());
        let bytes = resp.bytes().await?;
        if bytes.is_empty() {
            return Ok(Value::Null);
        }
        serde_json::from_slice(&bytes).map_err(|e| CoreError::Decode {
            message: e.to_string(),
        })
    }
}
