//! Per-endpoint request spacing with exponential backoff, ported from the
//! Dart `RateLimiter`. Time is passed in (Unix ms) so the logic is testable
//! and so the caller does the waiting: `delay_ms` says how long to wait.

use std::collections::HashMap;

pub const BASE_DELAY_MS: i64 = 200;
pub const MAX_BACKOFF_MS: i64 = 30_000;
pub const FAILURE_THRESHOLD: u32 = 3;

#[derive(Debug, Default, Clone)]
struct EndpointState {
    last_request_ms: Option<i64>,
    failures: u32,
    cooldown_until_ms: Option<i64>,
}

#[derive(Debug, Default)]
pub struct RateLimiter {
    endpoints: HashMap<String, EndpointState>,
}

impl RateLimiter {
    pub fn new() -> Self {
        Self::default()
    }

    fn backoff_ms(failures: u32) -> i64 {
        // Shift capped so a long failure streak can't overflow.
        BASE_DELAY_MS.saturating_mul(1_i64 << failures.min(32))
    }

    /// How long to wait before calling `endpoint`: any remaining cooldown,
    /// then the rest of the minimum spacing since the last request.
    pub fn delay_ms(&self, endpoint: &str, now_ms: i64) -> i64 {
        let Some(s) = self.endpoints.get(endpoint) else {
            return 0;
        };
        let mut wait = 0;
        let mut t = now_ms;
        if let Some(until) = s.cooldown_until_ms {
            if t < until {
                wait += until - t;
                t = until;
            }
        }
        if let Some(last) = s.last_request_ms {
            let elapsed = t - last;
            let min = Self::backoff_ms(s.failures);
            if elapsed < min {
                wait += min - elapsed;
            }
        }
        wait
    }

    pub fn record_success(&mut self, endpoint: &str, now_ms: i64) {
        self.endpoints.insert(
            endpoint.to_string(),
            EndpointState {
                last_request_ms: Some(now_ms),
                failures: 0,
                cooldown_until_ms: None,
            },
        );
    }

    pub fn record_failure(&mut self, endpoint: &str, now_ms: i64, is_rate_limit: bool) {
        let s = self.endpoints.entry(endpoint.to_string()).or_default();
        s.last_request_ms = Some(now_ms);
        s.failures += 1;
        if is_rate_limit || s.failures >= FAILURE_THRESHOLD {
            let backoff = (Self::backoff_ms(s.failures).saturating_mul(2)).min(MAX_BACKOFF_MS);
            s.cooldown_until_ms = Some(now_ms + backoff);
        }
    }

    pub fn clear(&mut self, endpoint: &str) {
        self.endpoints.remove(endpoint);
    }

    pub fn is_cooling_down(&self, endpoint: &str, now_ms: i64) -> bool {
        self.endpoints
            .get(endpoint)
            .and_then(|s| s.cooldown_until_ms)
            .is_some_and(|until| now_ms < until)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fresh_endpoint_needs_no_wait() {
        assert_eq!(RateLimiter::new().delay_ms("a", 0), 0);
    }

    #[test]
    fn spacing_after_success() {
        let mut r = RateLimiter::new();
        r.record_success("a", 1000);
        assert_eq!(r.delay_ms("a", 1050), 150);
        assert_eq!(r.delay_ms("a", 1300), 0);
    }

    #[test]
    fn backoff_doubles_per_failure() {
        let mut r = RateLimiter::new();
        r.record_failure("a", 0, false);
        assert_eq!(r.delay_ms("a", 0), 400);
        r.record_failure("a", 0, false);
        assert_eq!(r.delay_ms("a", 0), 800);
        assert!(!r.is_cooling_down("a", 0));
    }

    #[test]
    fn rate_limit_starts_cooldown() {
        let mut r = RateLimiter::new();
        r.record_failure("a", 0, true);
        // backoff 400 * 2 = 800 cooldown; spacing already covered by then.
        assert!(r.is_cooling_down("a", 799));
        assert!(!r.is_cooling_down("a", 800));
        assert_eq!(r.delay_ms("a", 0), 800);
    }

    #[test]
    fn third_failure_cools_down_and_caps() {
        let mut r = RateLimiter::new();
        for _ in 0..3 {
            r.record_failure("a", 0, false);
        }
        assert!(r.is_cooling_down("a", 1));
        for _ in 0..20 {
            r.record_failure("b", 0, false);
        }
        assert!(r.is_cooling_down("b", MAX_BACKOFF_MS - 1));
        assert!(!r.is_cooling_down("b", MAX_BACKOFF_MS));
        r.record_success("b", 0);
        assert!(!r.is_cooling_down("b", 1));
        r.clear("b");
        assert_eq!(r.delay_ms("b", 0), 0);
    }
}
